import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'notification_service.dart';

class PushPreferences {
  final bool sevenDaysBefore;
  final bool oneDayBefore;
  final bool sameDay;

  const PushPreferences({
    required this.sevenDaysBefore,
    required this.oneDayBefore,
    required this.sameDay,
  });

  const PushPreferences.disabled()
    : sevenDaysBefore = false,
      oneDayBefore = false,
      sameDay = false;

  bool get anyEnabled => sevenDaysBefore || oneDayBefore || sameDay;
}

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  static const String _storedTokenKey = 'remind_push_registered_token';

  static const String _notify7DaysKey = 'remind_push_notify_7_days';

  static const String _notify1DayKey = 'remind_push_notify_1_day';

  static const String _notifySameDayKey = 'remind_push_notify_same_day';

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;

  final Map<String, DateTime> _recentMessageIds = {};

  bool _initialized = false;

  SupabaseClient get _supabase => Supabase.instance.client;

  bool get _isSupportedPlatform {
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

  Future<void> initialize() async {
    if (_initialized) return;

    _initialized = true;

    if (!_isSupportedPlatform) return;

    try {
      await NotificationService.instance.initialize();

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

      _tokenRefreshSubscription ??= _messaging.onTokenRefresh.listen((token) {
        unawaited(_handleTokenRefresh(token));
      });

      final preferences = await loadPreferences();

      if (!preferences.anyEnabled) return;

      if (_supabase.auth.currentSession == null) return;

      try {
        await refreshCurrentDeviceRegistration();
      } catch (error) {
        debugPrint(
          'Remind: registrazione push temporaneamente non riuscita: $error',
        );
      }
    } catch (error) {
      _initialized = false;
      debugPrint('Remind: inizializzazione push non riuscita: $error');
    }
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    if (!_isSupportedPlatform) return;

    if (_supabase.auth.currentSession == null) return;

    try {
      final preferences = await loadPreferences();

      // Nessuna notifica quando tutte le opzioni sono spente.
      if (!preferences.anyEnabled) return;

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
    } catch (error) {
      debugPrint(
        'Remind: impossibile mostrare la notifica in primo piano: $error',
      );
    }
  }

  Future<PushPreferences> loadPreferences() async {
    final userId = _currentUserId;

    if (userId == null || userId.isEmpty) {
      return const PushPreferences.disabled();
    }

    final prefs = await SharedPreferences.getInstance();

    return PushPreferences(
      sevenDaysBefore:
          prefs.getBool(_preferenceKey(_notify7DaysKey, userId)) ?? false,
      oneDayBefore:
          prefs.getBool(_preferenceKey(_notify1DayKey, userId)) ?? false,
      sameDay:
          prefs.getBool(_preferenceKey(_notifySameDayKey, userId)) ?? false,
    );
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
  }

  Future<bool> updatePreferences({
    required bool sevenDaysBefore,
    required bool oneDayBefore,
    required bool sameDay,
  }) async {
    await initialize();

    if (_supabase.auth.currentSession == null) {
      return false;
    }

    final previousPreferences = await loadPreferences();

    final preferences = PushPreferences(
      sevenDaysBefore: sevenDaysBefore,
      oneDayBefore: oneDayBefore,
      sameDay: sameDay,
    );

    if (!preferences.anyEnabled) {
      await _savePreferences(preferences);

      await NotificationService.instance.cancelAllPending();

      await disableCurrentDevice();

      return true;
    }

    if (!_isSupportedPlatform) return false;

    final isEnablingPreference =
        (!previousPreferences.sevenDaysBefore && preferences.sevenDaysBefore) ||
        (!previousPreferences.oneDayBefore && preferences.oneDayBefore) ||
        (!previousPreferences.sameDay && preferences.sameDay);

    if (isEnablingPreference) {
      final permissionGranted = await _ensureNotificationPermission();

      if (!permissionGranted) return false;
    }

    final token = await _getCurrentToken();

    if (token == null || token.trim().isEmpty) {
      return false;
    }

    await _registerToken(token: token, preferences: preferences);

    await _savePreferences(preferences);

    await _rememberToken(token);

    // Elimina eventuali vecchi promemoria programmati
    // dalle versioni precedenti dell'app.
    await NotificationService.instance.cancelAllPending();

    return true;
  }

  Future<bool> _ensureNotificationPermission() async {
    final settings = await _messaging.getNotificationSettings();

    if (settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional) {
      return true;
    }

    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      return false;
    }

    return NotificationService.instance.requestPermission();
  }

  Future<void> refreshCurrentDeviceRegistration() async {
    await initialize();

    if (!_isSupportedPlatform) return;

    if (_supabase.auth.currentSession == null) return;

    final preferences = await loadPreferences();

    if (!preferences.anyEnabled) return;

    final token = await _getCurrentToken();

    if (token == null || token.trim().isEmpty) return;

    final previousToken = await _storedToken();

    await _registerToken(token: token, preferences: preferences);

    if (previousToken != null &&
        previousToken.isNotEmpty &&
        previousToken != token) {
      try {
        await _disableToken(previousToken);
      } catch (_) {
        // La nuova registrazione rimane valida.
      }
    }

    await _rememberToken(token);
  }

  Future<void> disableCurrentDevice() async {
    final token = await _storedToken();

    if (token != null &&
        token.trim().isNotEmpty &&
        _supabase.auth.currentSession != null) {
      try {
        await _disableToken(token);
      } catch (error) {
        debugPrint(
          'Remind: impossibile disattivare il token sul server: $error',
        );
      }
    }

    if (_isSupportedPlatform) {
      try {
        await _messaging.deleteToken();
      } catch (_) {
        // Non blocca la disattivazione delle notifiche.
      }
    }

    await _forgetStoredToken();

    _recentMessageIds.clear();
  }

  Future<void> _handleTokenRefresh(String newToken) async {
    if (!_isSupportedPlatform) return;

    if (newToken.trim().isEmpty) return;

    if (_supabase.auth.currentSession == null) return;

    final preferences = await loadPreferences();

    if (!preferences.anyEnabled) return;

    final previousToken = await _storedToken();

    try {
      await _registerToken(token: newToken, preferences: preferences);

      if (previousToken != null &&
          previousToken.isNotEmpty &&
          previousToken != newToken) {
        try {
          await _disableToken(previousToken);
        } catch (_) {
          // Il nuovo token resta comunque registrato.
        }
      }

      await _rememberToken(newToken);
    } catch (error) {
      debugPrint('Remind: aggiornamento token FCM non riuscito: $error');
    }
  }

  Future<void> _registerToken({
    required String token,
    required PushPreferences preferences,
  }) async {
    final platform = _platformName;

    if (platform == null) {
      throw StateError('Piattaforma push non supportata.');
    }

    final timezoneInfo = await FlutterTimezone.getLocalTimezone();

    final timezone = timezoneInfo.identifier.trim();

    if (timezone.isEmpty) {
      throw StateError('Impossibile rilevare il fuso orario del dispositivo.');
    }

    await _supabase.rpc(
      'remind_register_device_token_v1',
      params: {
        'p_token': token,
        'p_platform': platform,
        'p_timezone': timezone,
        'p_notify_7_days': preferences.sevenDaysBefore,
        'p_notify_1_day': preferences.oneDayBefore,
        'p_notify_same_day': preferences.sameDay,
      },
    );
  }

  Future<void> _disableToken(String token) async {
    await _supabase.rpc(
      'remind_disable_device_token_v1',
      params: {'p_token': token},
    );
  }

  Future<String?> _getCurrentToken() async {
    if (!_isSupportedPlatform) return null;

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
      return await _messaging.getToken();
    } catch (_) {
      return null;
    }
  }

  Future<String?> _storedToken() async {
    final prefs = await SharedPreferences.getInstance();

    final value = prefs.getString(_storedTokenKey);

    final normalized = value?.trim();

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

    _tokenRefreshSubscription = null;
    _foregroundSubscription = null;

    _recentMessageIds.clear();

    _initialized = false;
  }
}
