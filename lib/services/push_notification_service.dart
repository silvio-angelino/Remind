import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'notification_service.dart';
import 'phone_service.dart';

class PushPreferences {
  final bool sevenDaysBefore;
  final bool oneDayBefore;
  final bool sameDay;

  /// Un incarico nuovo, cambiato o annullato.
  final bool changes;

  const PushPreferences({
    required this.sevenDaysBefore,
    required this.oneDayBefore,
    required this.sameDay,
    required this.changes,
  });

  const PushPreferences.disabled()
    : sevenDaysBefore = false,
      oneDayBefore = false,
      sameDay = false,
      changes = false;

  /// Almeno un promemoria prima degli incarichi.
  bool get anyReminder => sevenDaysBefore || oneDayBefore || sameDay;

  bool get anyEnabled => anyReminder || changes;

  /// Le stesse scelte, con quelle di [values] al posto di prima.
  PushPreferences withChoices(Map<String, bool> values) => PushPreferences(
    sevenDaysBefore: values['7_days'] ?? sevenDaysBefore,
    oneDayBefore: values['1_day'] ?? oneDayBefore,
    sameDay: values['same_day'] ?? sameDay,
    changes: values['changes'] ?? changes,
  );
}

/// Il prossimo promemoria che arriverà su questo telefono.
class NextReminder {
  final DateTime when;
  final String title;

  const NextReminder({required this.when, required this.title});
}

/// Esito di una modifica agli avvisi, per spiegare all'utente cosa
/// è successo quando non si possono attivare.
enum PushUpdateResult {
  updated,

  /// Su questo dispositivo (per esempio dal browser) gli avvisi non
  /// arrivano: servono l'app installata sul telefono.
  unsupported,

  /// L'utente non ha consentito le notifiche a Remind.
  permissionDenied,

  failed,
}

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  static const String _storedTokenKey = 'remind_push_registered_token';

  /// Uscita dall'account senza connessione: il token va cancellato alla
  /// prima occasione, altrimenti gli avvisi continuerebbero ad arrivare.
  static const String _pendingDeletionKey = 'remind_push_delete_token';

  static const String _notify7DaysKey = 'remind_push_notify_7_days';

  static const String _notify1DayKey = 'remind_push_notify_1_day';

  static const String _notifySameDayKey = 'remind_push_notify_same_day';

  static const String _notifyChangesKey = 'remind_push_notify_changes';

  /// L'etichetta con cui il server manda l'avviso di prova.
  static const String _testTag = 'remind-test';

  /// Si chiede a Firebase solo quando serve: se sul telefono non è
  /// disponibile, il resto di Remind funziona lo stesso.
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;

  final Map<String, DateTime> _recentMessageIds = {};

  bool _initialized = false;

  /// Chi gestisce gli incarichi viene avvisato quando qualcuno tocca
  /// «Non posso», anche se per sé tiene spenti tutti i promemoria.
  bool receivesUnavailabilityAlerts = false;

  /// L'avviso appena toccato, con i suoi dati: la schermata principale
  /// apre quello di cui parla.
  final ValueNotifier<Map<String, String>?> openedPush =
      ValueNotifier<Map<String, String>?>(null);

  /// Cresce a ogni avviso arrivato con Remind aperta: i dati sullo schermo
  /// vanno aggiornati.
  final ValueNotifier<int> received = ValueNotifier<int>(0);

  /// L'avviso di prova è arrivato: con Remind aperta, o toccandolo.
  VoidCallback? onTestArrived;

  SupabaseClient get _supabase => Supabase.instance.client;

  /// Vero sull'app installata (Android e iPhone), falso nel browser.
  static bool get supportedPlatform {
    if (kIsWeb) return false;

    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  String? get _platformName {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'android';
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return 'ios';
    }

    return null;
  }

  String? get _currentUserId => _supabase.auth.currentUser?.id;

  String _preferenceKey(String baseKey, String userId) {
    return '$baseKey.$userId';
  }

  bool _shouldRegister(PushPreferences preferences) =>
      preferences.anyEnabled || receivesUnavailabilityAlerts;

  /// Le registrazioni si fanno una alla volta: con due insieme il server
  /// potrebbe tenere quella più vecchia, con gli avvisi ancora spenti.
  Future<void> _registrations = Future<void>.value();

  /// Chi sta uscendo dall'account non va registrato di nuovo.
  bool _leaving = false;

  Future<T> _oneAtATime<T>(Future<T> Function() work) {
    final result = _registrations.then((_) {
      if (_leaving) throw StateError('Uscita in corso.');
      return work();
    });
    _registrations = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  // ========================================================
  // AVVIO
  // ========================================================

  Future<void> initialize() async {
    if (_initialized) return;

    _initialized = true;

    if (!supportedPlatform) return;

    try {
      await NotificationService.instance.initialize();
      NotificationService.instance.onNotificationTap = _open;

      // Su iOS la notifica in primo piano viene mostrata
      // dal plugin locale, non automaticamente da Firebase.
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await _messaging.setForegroundNotificationPresentationOptions(
          alert: false,
          badge: false,
          sound: false,
        );
      }

      _foregroundSubscription ??= FirebaseMessaging.onMessage.listen((message) {
        unawaited(_handleForegroundMessage(message));
      });

      _openedSubscription ??= FirebaseMessaging.onMessageOpenedApp.listen(
        (message) => _open(NotificationService.dataOf(message)),
      );

      _tokenRefreshSubscription ??= _messaging.onTokenRefresh.listen((token) {
        unawaited(_handleTokenRefresh(token));
      });

      // L'app era chiusa ed è stata aperta toccando un avviso.
      final launchMessage = await _messaging.getInitialMessage();
      if (launchMessage != null) {
        _open(NotificationService.dataOf(launchMessage));
      } else {
        _open(await NotificationService.instance.launchNotificationData());
      }

      await _oneAtATime(_deletePendingToken);
    } catch (error) {
      _initialized = false;
      debugPrint('Remind: inizializzazione push non riuscita: $error');
    }
  }

  // ========================================================
  // AVVISO TOCCATO
  // ========================================================

  void _open(Map<String, String> data) {
    if (data.isEmpty) return;
    if (data['reminder_type'] == 'test') onTestArrived?.call();
    openedPush.value = data;
  }

  // ========================================================
  // AVVISO RICEVUTO CON REMIND APERTA
  // ========================================================

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    if (!supportedPlatform) return;

    if (_supabase.auth.currentSession == null) return;

    final isTest = message.data['reminder_type'] == 'test';
    if (!isTest) received.value++;

    try {
      final preferences = await loadPreferences();

      // Nessuna notifica quando tutte le opzioni sono spente (tranne i
      // «Non posso» per chi gestisce gli incarichi).
      if (!_shouldRegister(preferences)) return;

      final messageId = message.messageId?.trim();

      if (messageId != null && messageId.isNotEmpty) {
        final now = DateTime.now();

        _recentMessageIds.removeWhere(
          (_, receivedAt) =>
              now.difference(receivedAt) > const Duration(minutes: 10),
        );

        if (_recentMessageIds.containsKey(messageId)) {
          return;
        }

        _recentMessageIds[messageId] = now;
      }

      await NotificationService.instance.showForegroundPush(message);
      if (isTest) onTestArrived?.call();
    } catch (error) {
      debugPrint(
        'Remind: impossibile mostrare la notifica in primo piano: $error',
      );
    }
  }

  // ========================================================
  // SCELTE DELL'UTENTE (su questo telefono)
  // ========================================================

  Future<PushPreferences> loadPreferences() async {
    final userId = _currentUserId;

    if (userId == null || userId.isEmpty) {
      return const PushPreferences.disabled();
    }

    final prefs = await SharedPreferences.getInstance();
    bool? choice(String key) => prefs.getBool(_preferenceKey(key, userId));

    final reminders = const PushPreferences.disabled().withChoices({
      '7_days': choice(_notify7DaysKey) ?? false,
      '1_day': choice(_notify1DayKey) ?? false,
      'same_day': choice(_notifySameDayKey) ?? false,
    });

    // Chi aveva già acceso i promemoria, prima che ci fosse questa scelta,
    // riceve anche i nuovi incarichi.
    return reminders.withChoices({
      'changes': choice(_notifyChangesKey) ?? reminders.anyReminder,
    });
  }

  Future<void> _savePreferences(PushPreferences preferences) async {
    final userId = _currentUserId;

    if (userId == null || userId.isEmpty) {
      throw StateError('Utente non autenticato.');
    }

    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool(
      _preferenceKey(_notify7DaysKey, userId),
      preferences.sevenDaysBefore,
    );

    await prefs.setBool(
      _preferenceKey(_notify1DayKey, userId),
      preferences.oneDayBefore,
    );

    await prefs.setBool(
      _preferenceKey(_notifySameDayKey, userId),
      preferences.sameDay,
    );

    await prefs.setBool(
      _preferenceKey(_notifyChangesKey, userId),
      preferences.changes,
    );
  }

  /// Cambia le scelte di [values] ('7_days', '1_day', 'same_day',
  /// 'changes'); le altre restano come sono salvate.
  Future<PushUpdateResult> updatePreferences(Map<String, bool> values) async {
    await initialize();

    if (_supabase.auth.currentSession == null) {
      return PushUpdateResult.failed;
    }

    if (!supportedPlatform) return PushUpdateResult.unsupported;

    if (values.containsValue(true) && !await _ensureNotificationPermission()) {
      return PushUpdateResult.permissionDenied;
    }

    final userId = _currentUserId;
    return _oneAtATime(() async {
      // Aspettando il proprio turno la persona può essere uscita.
      if (_currentUserId != userId) return PushUpdateResult.failed;
      return _applyPreferences(values);
    });
  }

  Future<PushUpdateResult> _applyPreferences(Map<String, bool> values) async {
    final preferences = (await loadPreferences()).withChoices(values);

    // Spento l'ultimo avviso, il server non deve più scrivere a questo
    // telefono: se non risponde, l'errore arriva all'utente e la scelta
    // resta com'era.
    if (!_shouldRegister(preferences)) {
      final token = await _storedToken();
      if (token != null) {
        await _disableToken(token);
      }
      await _savePreferences(preferences);
      await _forgetStoredToken();
      return PushUpdateResult.updated;
    }

    final token = await _getCurrentToken();

    if (token == null || token.trim().isEmpty) {
      return PushUpdateResult.failed;
    }

    await _replaceRegisteredToken(token, preferences);

    await _savePreferences(preferences);

    return PushUpdateResult.updated;
  }

  // ========================================================
  // PERMESSO DEL TELEFONO
  // ========================================================

  /// Chiede il permesso anche dopo un primo "Non consentire": Android
  /// mostra la domanda una seconda volta, poi decide da solo.
  Future<bool> _ensureNotificationPermission() async {
    if (await _isAuthorized()) return true;

    final settings = await _messaging.requestPermission();

    return _allows(settings.authorizationStatus);
  }

  Future<bool> _isAuthorized() async {
    final settings = await _messaging.getNotificationSettings();

    return _allows(settings.authorizationStatus);
  }

  static bool _allows(AuthorizationStatus status) =>
      status == AuthorizationStatus.authorized ||
      status == AuthorizationStatus.provisional;

  /// Falso quando il telefono blocca le notifiche di Remind (spente tutte,
  /// o solo i promemoria, dalle impostazioni): gli avvisi accesi non si
  /// vedrebbero.
  Future<bool> notificationsAllowed() async {
    if (!supportedPlatform) return true;

    try {
      return await _isAuthorized() &&
          !await NotificationService.instance.channelBlocked();
    } catch (_) {
      // Nel dubbio non si segnala un problema che forse non c'è.
      return true;
    }
  }

  // ========================================================
  // REGISTRAZIONE DEL TELEFONO
  // ========================================================

  Future<void> refreshCurrentDeviceRegistration() async {
    await initialize();

    if (!supportedPlatform) return;

    await _oneAtATime(_refreshRegistration);
  }

  Future<void> _refreshRegistration() async {
    if (_supabase.auth.currentSession == null) return;

    final preferences = await loadPreferences();

    if (!_shouldRegister(preferences)) return _removeLeftover();

    // Tutti i promemoria spenti (solo «Non posso»): serve il permesso, che
    // qui non si chiede.
    if (!preferences.anyEnabled && !await _isAuthorized()) return;

    final token = await _getCurrentToken();

    if (token == null || token.trim().isEmpty) return;

    await _replaceRegisteredToken(token, preferences);
  }

  Future<void> _handleTokenRefresh(String newToken) async {
    if (!supportedPlatform) return;

    if (newToken.trim().isEmpty) return;

    if (_supabase.auth.currentSession == null) return;

    try {
      await _oneAtATime(() async {
        final preferences = await loadPreferences();

        if (!_shouldRegister(preferences)) return;

        // Firebase annuncia anche il codice appena registrato.
        if (newToken == await _storedToken()) return;

        await _replaceRegisteredToken(newToken, preferences);
      });
    } catch (error) {
      debugPrint('Remind: aggiornamento token FCM non riuscito: $error');
    }
  }

  Future<void> _replaceRegisteredToken(
    String token,
    PushPreferences preferences,
  ) async {
    final previousToken = await _storedToken();

    // Il primo si segna subito: anche se la risposta del server si perde,
    // all'uscita il telefono si toglie.
    if (previousToken == null) await _rememberToken(token);

    await _registerToken(token: token, preferences: preferences);

    if (previousToken != null && previousToken != token) {
      try {
        await _disableToken(previousToken);
      } catch (_) {
        // La nuova registrazione rimane valida.
      }
    }

    await _rememberToken(token);
  }

  /// Chi è entrato tiene tutto spento, ma questo telefono è rimasto
  /// registrato: per chi c'era prima, se la sua sessione è finita da sola,
  /// o per un'attivazione rimasta a metà. Senza il codice non arriva più
  /// niente.
  Future<void> _removeLeftover() async {
    if (await _storedToken() != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_pendingDeletionKey, true);
      await _forgetStoredToken();
    }

    await _deletePendingToken();
  }

  /// All'uscita dall'account questo telefono smette di ricevere avvisi.
  Future<void> disableCurrentDevice() async {
    _leaving = true;
    try {
      await _disableCurrentDevice();
    } finally {
      _leaving = false;
    }
  }

  Future<void> _disableCurrentDevice() async {
    final token = await _storedToken();
    var stopped = false;

    if (token != null && _supabase.auth.currentSession != null) {
      // Con la rete lenta non si resta bloccati all'uscita: dopo
      // qualche secondo si va avanti.
      try {
        await _disableToken(token).timeout(const Duration(seconds: 6));
        stopped = true;
      } catch (error) {
        debugPrint(
          'Remind: impossibile disattivare il token sul server: $error',
        );
      }
    }

    if (supportedPlatform && token != null) {
      // Cancellando il token, questo telefono non riceve più notifiche
      // anche se il server non è stato raggiunto.
      try {
        await _messaging.deleteToken().timeout(const Duration(seconds: 6));
        stopped = true;
      } catch (_) {
        // Non blocca l'uscita: si riprova al prossimo avvio.
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_pendingDeletionKey, !stopped);
    }

    await _forgetStoredToken();

    receivesUnavailabilityAlerts = false;
    openedPush.value = null;
    _recentMessageIds.clear();
  }

  /// Il token da cancellare, se la prima volta non è stato possibile.
  Future<void> _deletePendingToken() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_pendingDeletionKey) != true) return;

    try {
      await _messaging.deleteToken().timeout(const Duration(seconds: 6));
      await prefs.remove(_pendingDeletionKey);
    } catch (_) {
      // Ancora senza connessione: si riprova la prossima volta.
    }
  }

  Future<void> _registerToken({
    required String token,
    required PushPreferences preferences,
  }) async {
    final platform = _platformName;
    final userId = _currentUserId;

    if (platform == null) {
      throw StateError('Piattaforma push non supportata.');
    }

    final timezoneInfo = await FlutterTimezone.getLocalTimezone();

    final timezone = timezoneInfo.identifier.trim();

    if (timezone.isEmpty) {
      throw StateError('Impossibile rilevare il fuso orario del dispositivo.');
    }

    final params = {
      'p_token': token,
      'p_platform': platform,
      'p_timezone': timezone,
      'p_notify_7_days': preferences.sevenDaysBefore,
      'p_notify_1_day': preferences.oneDayBefore,
      'p_notify_same_day': preferences.sameDay,
    };
    try {
      await _supabase.rpc(
        'remind_register_device_token_v2',
        params: {...params, 'p_notify_changes': preferences.changes},
      );
    } on PostgrestException catch (error) {
      // Il server non conosce ancora la scelta dei nuovi incarichi: i
      // promemoria devono funzionare lo stesso.
      if (error.code != 'PGRST202') rethrow;
      await _supabase.rpc('remind_register_device_token_v1', params: params);
    }

    // Il telefono è di nuovo registrato e il token serve, a meno che nel
    // frattempo la persona sia uscita.
    if (_currentUserId != userId) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingDeletionKey);
  }

  // ========================================================
  // AVVISO DI PROVA E PROSSIMO AVVISO
  // ========================================================

  /// Chiede al server di mandare qui un avviso di prova, per la stessa
  /// strada dei promemoria. Falso se non è stato possibile.
  Future<bool> requestTestPush() async {
    await initialize();
    if (!supportedPlatform || _supabase.auth.currentSession == null) {
      return false;
    }

    // Quello della prova di prima non deve sembrare appena arrivato.
    await NotificationService.instance.remove(_testTag);

    final token = await _getCurrentToken();
    if (token == null || token.trim().isEmpty) return false;

    Future<bool> ask() async {
      final answer = await _supabase.rpc(
        'remind_request_test_push_v1',
        params: {'p_token': token},
      );
      return answer == true;
    }

    if (await ask()) return true;

    // Il server non ha (più) questo telefono: si registra di nuovo.
    await _oneAtATime(
      () async => _replaceRegisteredToken(token, await loadPreferences()),
    );
    return ask();
  }

  /// L'avviso di prova si vede tra le notifiche del telefono?
  Future<bool> testIsShowing() =>
      NotificationService.instance.isShowing(_testTag);

  /// Il prossimo promemoria per questo telefono, o null se nei prossimi due
  /// mesi non c'è niente da ricordare. Un errore se il server non risponde.
  Future<NextReminder?> nextReminder() async {
    final token = await _storedToken();
    if (token == null) throw StateError('Telefono non registrato.');

    final response = await _supabase.functions
        .invoke('push-reminder', body: {'token': token})
        .timeout(const Duration(seconds: 15));
    final data = response.data;
    if (data is! Map || data['registered'] != true) {
      throw StateError('Telefono non registrato.');
    }

    final next = data['next'];
    if (next is! Map) return null;
    return NextReminder(
      when: DateTime.parse('${next['date']}T${next['time']}:00'),
      title: next['title']?.toString().trim() ?? '',
    );
  }

  /// Il telefono limita Remind quando non è aperta (batteria «Limitata»):
  /// gli avvisi arriverebbero solo riaprendola.
  Future<bool> limitedInBackground() => PhoneService.limitedInBackground();

  Future<void> _disableToken(String token) async {
    await _supabase.rpc(
      'remind_disable_device_token_v1',
      params: {'p_token': token},
    );
  }

  Future<String?> _getCurrentToken() async {
    if (!supportedPlatform) return null;

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      for (var attempt = 0; attempt < 10; attempt++) {
        try {
          final apnsToken = await _messaging.getAPNSToken();

          if (apnsToken != null && apnsToken.isNotEmpty) {
            break;
          }
        } catch (_) {
          // Riprova per consentire la registrazione APNs.
        }

        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
    }

    try {
      return await _messaging.getToken().timeout(const Duration(seconds: 20));
    } catch (error) {
      debugPrint('Remind: codice del telefono non ottenuto: $error');
      return null;
    }
  }

  Future<String?> _storedToken() async {
    final prefs = await SharedPreferences.getInstance();

    final normalized = prefs.getString(_storedTokenKey)?.trim();

    if (normalized == null || normalized.isEmpty) {
      return null;
    }

    return normalized;
  }

  Future<void> _rememberToken(String token) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_storedTokenKey, token);
  }

  Future<void> _forgetStoredToken() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_storedTokenKey);
  }

  Future<void> dispose() async {
    await _tokenRefreshSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();

    _tokenRefreshSubscription = null;
    _foregroundSubscription = null;
    _openedSubscription = null;

    _recentMessageIds.clear();

    _initialized = false;
  }
}
