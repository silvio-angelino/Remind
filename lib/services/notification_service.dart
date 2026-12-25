import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'remind_assignment_reminders';

  static const String _channelName = 'Promemoria incarichi';

  static const String _channelDescription =
      'Promemoria relativi agli incarichi presenti in Remind.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  /// Il numero che Firebase dà agli avvisi con un'etichetta, quando li
  /// mostra il telefono da solo.
  static const int _firebaseId = 0;

  /// Chiamata quando si tocca un avviso mostrato con Remind aperta, con i
  /// suoi dati.
  void Function(Map<String, String> data)? onNotificationTap;

  bool get _isSupportedPlatform {
    if (kIsWeb) return false;

    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<void> initialize() async {
    if (_initialized) return;

    if (!_isSupportedPlatform) {
      _initialized = true;
      return;
    }

    // Il calendario bianco di Remind: Android colora da solo le icone
    // degli avvisi, e con il logo si vedrebbe solo un quadrato.
    const androidSettings = AndroidInitializationSettings('ic_notification');

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initializationSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (response) =>
          onNotificationTap?.call(dataFromPayload(response.payload)),
    );

    if (defaultTargetPlatform == TargetPlatform.android) {
      const androidChannel = AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDescription,
        importance: Importance.high,
        playSound: true,
      );

      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      await androidPlugin?.createNotificationChannel(androidChannel);
    }

    _initialized = true;
  }

  /// I dati dell'avviso (mostrato da Remind) che ha aperto l'app.
  Future<Map<String, String>> launchNotificationData() async {
    if (!_isSupportedPlatform) return const {};

    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return const {};

    return dataFromPayload(details.notificationResponse?.payload);
  }

  /// Vero se nelle impostazioni del telefono sono spenti proprio i
  /// promemoria di Remind, anche con le altre notifiche consentite.
  Future<bool> channelBlocked() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;

    final channels = await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.getNotificationChannels();
    return channels?.any(
          (channel) =>
              channel.id == _channelId && channel.importance == Importance.none,
        ) ??
        false;
  }

  /// L'avviso con questa etichetta è ancora tra le notifiche del telefono?
  Future<bool> isShowing(String tag) async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;

    try {
      final showing = await _plugin.getActiveNotifications();
      return showing.any((notification) => notification.tag == tag);
    } catch (_) {
      return false;
    }
  }

  /// Toglie dal telefono l'avviso con questa etichetta.
  Future<void> remove(String tag) async {
    try {
      await _plugin.cancel(id: _firebaseId, tag: tag);
      await _plugin.cancel(id: _stableId(tag), tag: tag);
    } catch (_) {
      // Resta lì: lo si toglie con un dito.
    }
  }

  /// Apre le impostazioni del telefono, alla pagina delle notifiche di
  /// Remind. Falso se non è stato possibile.
  Future<bool> openSystemSettings() async {
    if (!_isSupportedPlatform) return false;

    try {
      await initialize();

      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await androidPlugin?.openAppNotificationSettings() ?? false;
      }

      final iosPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await iosPlugin?.openAppNotificationSettings() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// I dati che accompagnano un avviso: di che cosa parla.
  static Map<String, String> dataOf(RemoteMessage message) => {
    for (final entry in message.data.entries)
      entry.key: entry.value?.toString().trim() ?? '',
  };

  /// Gli stessi dati, letti dall'avviso mostrato da Remind.
  @visibleForTesting
  static Map<String, String> dataFromPayload(String? payload) {
    final text = payload?.trim() ?? '';
    if (text.isEmpty) return const {};
    if (!text.startsWith('{')) {
      // Mostrato da una versione di prima: c'era solo l'incarico.
      return {'assignment_id': text};
    }
    try {
      return {
        for (final entry in (jsonDecode(text) as Map).entries)
          entry.key.toString(): entry.value?.toString() ?? '',
      };
    } catch (_) {
      return const {};
    }
  }

  /// Mostra una push FCM ricevuta quando Remind è aperta.
  ///
  /// Non programma alcun promemoria futuro.
  /// La pianificazione rimane esclusivamente su Supabase.
  Future<void> showForegroundPush(RemoteMessage message) async {
    if (!_isSupportedPlatform) return;

    await initialize();

    final notification = message.notification;

    final title = _firstNonEmpty([
      notification?.title,
      message.data['title']?.toString(),
    ]);

    final body = _firstNonEmpty([
      notification?.body,
      message.data['body']?.toString(),
    ]);

    // Evita notifiche vuote o puramente tecniche.
    if (title == null && body == null) {
      return;
    }

    // Con la stessa etichetta che usa Firebase quando Remind è chiusa:
    // «Oggi» prende il posto di «Domani» invece di aggiungersi. Il numero
    // invece è diverso per ogni etichetta: Android riconosce da quello quale
    // avviso si tocca.
    final tag = notification?.android?.tag;
    if (tag != null) await remove(tag);

    final androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      autoCancel: true,
      tag: tag,
      timeoutAfter: _validFor(message.data['reminder_type']?.toString()),
      category: AndroidNotificationCategory.reminder,
      color: const Color(0xFF705789),
      // Il testo intero, su più righe.
      styleInformation: BigTextStyleInformation(body ?? ''),
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentList: true,
      presentSound: true,
      presentBadge: false,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _plugin.show(
      id: _stableId(tag ?? message.messageId ?? '${DateTime.now()}'),
      title: title ?? 'Remind',
      body: body ?? '',
      notificationDetails: details,
      payload: jsonEncode(dataOf(message)),
    );
  }

  /// Per quanti millisecondi vale: «Domani» e «Oggi» solo fino a mezzanotte.
  static int? _validFor(String? reminderType) {
    if (reminderType != '1_day' && reminderType != 'same_day') return null;
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    return midnight.difference(now).inMilliseconds;
  }

  /// Elimina i vecchi promemoria programmati localmente.
  ///
  /// Non disattiva il sistema Firebase FCM.
  Future<void> cancelAllPending() async {
    await initialize();

    if (!_isSupportedPlatform) return;

    await _plugin.cancelAllPendingNotifications();
  }

  /// Toglie dal telefono tutti gli avvisi di Remind: chi entra dopo non deve
  /// trovare quelli di chi è uscito.
  Future<void> removeAll() async {
    if (!_isSupportedPlatform) return;

    try {
      await initialize();
      await _plugin.cancelAll();
    } catch (_) {
      // Restano lì: non impediscono l'uscita.
    }
  }

  String? _firstNonEmpty(List<String?> values) {
    for (final value in values) {
      final normalized = value?.trim();

      if (normalized != null && normalized.isNotEmpty) {
        return normalized;
      }
    }

    return null;
  }

  /// Un numero sempre uguale per lo stesso testo, mai zero.
  static int _stableId(String text) {
    var hash = 0;

    for (final unit in text.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }

    return hash == 0 ? 1 : hash;
  }
}
