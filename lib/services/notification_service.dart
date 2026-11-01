import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/assignment.dart';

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

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initializationSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(settings: initializationSettings);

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

  Future<bool> requestPermission() async {
    await initialize();

    if (!_isSupportedPlatform) return false;

    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      final result = await androidPlugin?.requestNotificationsPermission();

      return result ?? false;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final iosPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();

      final result = await iosPlugin?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );

      return result ?? false;
    }

    return false;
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

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      autoCancel: true,
      category: AndroidNotificationCategory.reminder,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentList: true,
      presentSound: true,
      presentBadge: false,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    final assignmentId = message.data['assignment_id']?.toString().trim();

    final payload = assignmentId != null && assignmentId.isNotEmpty
        ? assignmentId
        : null;

    await _plugin.show(
      id: _notificationId(message),
      title: title ?? 'Remind',
      body: body ?? '',
      notificationDetails: details,
      payload: payload,
    );
  }

  /// Elimina i vecchi promemoria programmati localmente.
  ///
  /// Non disattiva il sistema Firebase FCM.
  Future<void> cancelAllPending() async {
    await initialize();

    if (!_isSupportedPlatform) return;

    await _plugin.cancelAllPendingNotifications();
  }

  /// Metodo mantenuto per compatibilità con le schermate
  /// esistenti di Remind.
  ///
  /// I promemoria sono ora generati sul server tramite
  /// Supabase e Firebase, quindi NON vengono più
  /// programmati localmente.
  ///
  /// I parametri rimangono per evitare modifiche
  /// alle schermate che richiamano questo metodo.
  Future<void> rescheduleAssignmentReminders({
    required List<Assignment> assignments,
    required bool sevenDaysBefore,
    required bool oneDayBefore,
    required bool sameDay,
  }) async {
    await cancelAllPending();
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

  /// Genera un identificativo numerico stabile per
  /// i messaggi che possiedono un Firebase messageId.
  ///
  /// Evita di usare sempre lo stesso ID, perché
  /// altrimenti Android potrebbe sostituire una
  /// notifica precedente con quella successiva.
  int _notificationId(RemoteMessage message) {
    final messageId = message.messageId;

    if (messageId == null || messageId.isEmpty) {
      return DateTime.now().microsecondsSinceEpoch & 0x7fffffff;
    }

    var hash = 0;

    for (final unit in messageId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }

    return hash == 0 ? 1 : hash;
  }
}
