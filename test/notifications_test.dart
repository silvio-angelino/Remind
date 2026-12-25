// Gli avvisi dell'app installata: la strada vera (PushNotificationService,
// NotificationService, AppState), con il telefono, Firebase e il server
// finti.
import 'dart:async';
import 'dart:convert';

// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:remind/models/assignment.dart';
import 'package:remind/screens/assignment_detail_screen.dart';
import 'package:remind/screens/profile_screen.dart';
import 'package:remind/screens/shell_screen.dart';
import 'package:remind/services/notification_service.dart';
import 'package:remind/services/push_notification_service.dart';
import 'package:remind/state/app_state.dart';
import 'package:remind/utils/date_labels.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _messaging = MethodChannel('plugins.flutter.io/firebase_messaging');

/// Il telefono: permesso, codice di Firebase e notifiche mostrate.
class _Phone {
  int permission = 1;
  int answer = 1;
  String token = 'telefono-1';
  int channelImportance = 4;
  bool limited = false;
  final shown = <Map<Object?, Object?>>[];
  List<Map<String, Object?>> tray = [];

  Future<Object?> firebase(MethodCall call) async => switch (call.method) {
    'Messaging#getNotificationSettings' => {'authorizationStatus': permission},
    'Messaging#requestPermission' => {
      'authorizationStatus': permission = answer,
    },
    'Messaging#getToken' => {'token': token},
    _ => null,
  };

  Future<Object?> notifications(MethodCall call) async {
    switch (call.method) {
      case 'show':
        shown.add(call.arguments as Map<Object?, Object?>);
      case 'cancelAll':
        shown.clear();
      case 'getActiveNotifications':
        return tray;
      case 'getNotificationChannels':
        return [
          {
            'id': 'remind_assignment_reminders',
            'name': 'Promemoria incarichi',
            'showBadge': true,
            'importance': channelImportance,
            'playSound': true,
            'enableVibration': true,
            'enableLights': false,
            'bypassDnd': false,
            'ledColor': 0,
          },
        ];
      case 'getNotificationAppLaunchDetails':
        return {'notificationLaunchedApp': false};
      case 'initialize':
        return true;
    }
    return null;
  }
}

/// Il server: quello nuovo, o quello che non conosce ancora i nuovi avvisi.
class _Server {
  bool old = false;
  bool offline = false;
  bool registered = true;
  Map<String, Object?>? next;
  final calls = <(String, Map<String, dynamic>)>[];

  List<String> get names => [for (final call in calls) call.$1];

  Future<http.Response> handle(http.Request request) async {
    if (offline) {
      throw http.ClientException('senza rete');
    }
    http.Response json(Object? body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
      request: request,
    );
    final name = request.url.pathSegments.last;
    final body = request.body.isEmpty ? null : jsonDecode(request.body);
    calls.add((name, body is Map<String, dynamic> ? body : const {}));
    if (old && (name.endsWith('_v2') || name.contains('test_push'))) {
      return json({'code': 'PGRST202', 'message': 'non trovata'}, 404);
    }
    return switch (name) {
      'remind_request_test_push_v1' => json(registered),
      'remind_register_device_token_v2' => json(() {
        registered = true;
        return 'telefono';
      }()),
      'push-reminder' => json({
        'ok': true,
        'registered': registered,
        'next': next,
      }),
      _ => json(<Object>[]),
    };
  }
}

final _phone = _Phone();
final _server = _Server();

/// Un avviso che arriva con Remind aperta, o toccato ([opened]).
Future<void> _receive(
  Map<String, String> data, {
  bool opened = false,
  String title = 'Gemme spirituali',
  String? tag,
}) async {
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        _messaging.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall(
            opened ? 'Messaging#onMessageOpenedApp' : 'Messaging#onMessage',
            {
              'messageId': 'm${_messages++}',
              'data': data,
              'notification': {
                'title': title,
                'body': 'Domani alle 19:31',
                'android': {'tag': tag},
              },
            },
          ),
        ),
        (_) {},
      );
  await Future<void>.delayed(const Duration(milliseconds: 60));
}

var _messages = 0;

/// Per le schermate: niente server, si contano le ricariche.
class _FakeState extends AppState {
  _FakeState() {
    name = 'Mario';
    surname = 'Rossi';
    assignments.add(_assignment('a1'));
  }

  static Assignment _assignment(String id) => Assignment(
    id: id,
    type: 'Gemme spirituali',
    title: '2. Gemme spirituali',
    date: DateTime.now().add(const Duration(days: 5)),
    time: '19:31',
    durationMinutes: 10,
  );

  int loads = 0;
  int reminderLoads = 0;
  final arriving = <Assignment>[];

  /// Arrivano solo con la ricarica completa della riapertura.
  final arrivingLater = <Assignment>[];

  @override
  Future<bool> loadCurrentUserData() async {
    assignments.addAll(arrivingLater);
    arrivingLater.clear();
    return true;
  }

  @override
  Future<void> loadMyAssignments({bool silent = false}) async {
    loads++;
    assignments.addAll(arriving);
    arriving.clear();
    notifyListeners();
  }

  @override
  Future<void> loadPersonalEvents({bool silent = false}) async {}

  @override
  Future<void> loadNextReminder() async => reminderLoads++;

  @override
  Future<bool> shouldOfferReminders() async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final push = PushNotificationService.instance;

  setUpAll(() async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    messenger
      ..setMockMethodCallHandler(_messaging, _phone.firebase)
      ..setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        _phone.notifications,
      )
      ..setMockMethodCallHandler(
        const MethodChannel('flutter_timezone'),
        (_) async => 'Europe/Rome',
      )
      ..setMockMethodCallHandler(
        const MethodChannel('remind/telefono'),
        (_) async => _phone.limited,
      );

    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://prova.supabase.co',
      publishableKey: 'chiave-di-prova',
      httpClient: MockClient(_server.handle),
      postgrestOptions: const PostgrestClientOptions(retryCount: 0),
      authOptions: const FlutterAuthClientOptions(
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
    await Supabase.instance.client.auth.recoverSession(
      jsonEncode({
        'access_token': 'token-di-prova',
        'token_type': 'bearer',
        'expires_in': 36000,
        'refresh_token': 'refresh-di-prova',
        'user': {
          'id': 'u1',
          'aud': 'authenticated',
          'email': 'mario@example.com',
          'created_at': '2026-01-01T00:00:00Z',
          'app_metadata': <String, dynamic>{},
          'user_metadata': <String, dynamic>{},
        },
      }),
    );
    await push.initialize();
  });

  setUp(() async {
    await (await SharedPreferences.getInstance()).clear();
    _phone
      ..permission = 1
      ..answer = 1
      ..token = 'telefono-1'
      ..channelImportance = 4
      ..limited = false
      ..tray = []
      ..shown.clear();
    _server
      ..old = false
      ..offline = false
      ..registered = true
      ..next = null
      ..calls.clear();
    push.openedPush.value = null;
    push.receivesUnavailabilityAlerts = false;
  });

  Map<String, dynamic> registration() =>
      _server.calls.lastWhere((call) => call.$1.contains('register')).$2;

  group('interruttori', () {
    test('la proposta accende il giorno prima e i nuovi incarichi', () async {
      final state = AppState();
      expect(await state.enableReminders(), PushUpdateResult.updated);

      expect([state.notify1Day, state.notifyChanges], [true, true]);
      expect(registration(), {
        'p_token': 'telefono-1',
        'p_platform': 'android',
        'p_timezone': 'Europe/Rome',
        'p_notify_7_days': false,
        'p_notify_1_day': true,
        'p_notify_same_day': false,
        'p_notify_changes': true,
      });
    });

    test('ogni interruttore muove solo se stesso', () async {
      final state = AppState();
      await state.changeNotificationPreference('7_days', true);
      expect([state.notify7Days, state.notifyChanges], [true, false]);
      expect(registration()['p_notify_changes'], isFalse);

      await state.changeNotificationPreference('changes', true);
      await state.changeNotificationPreference('7_days', false);
      expect([state.notify7Days, state.notifyChanges], [false, true]);
      expect(registration()['p_notify_changes'], isTrue);
      expect(_server.names, isNot(contains('remind_disable_device_token_v1')));

      // Spento anche l'ultimo, il server non scrive più a questo telefono.
      await state.changeNotificationPreference('changes', false);
      expect(_server.names.last, 'remind_disable_device_token_v1');
    });

    test('chi aveva già i promemoria riceve anche i nuovi incarichi', () async {
      final prefs = await SharedPreferences.getInstance();
      expect((await push.loadPreferences()).anyEnabled, isFalse);

      await prefs.setBool('remind_push_notify_1_day.u1', true);
      expect((await push.loadPreferences()).changes, isTrue);

      // Finché non li spegne.
      await push.updatePreferences({'changes': false});
      final saved = await push.loadPreferences();
      expect([saved.oneDayBefore, saved.changes], [true, false]);
    });

    test('con il server di prima i promemoria funzionano lo stesso', () async {
      _server.old = true;
      final state = AppState();
      expect(await state.enableReminders(), PushUpdateResult.updated);
      expect(_server.names.where((name) => name.contains('register')), [
        'remind_register_device_token_v2',
        'remind_register_device_token_v1',
      ]);
      expect(registration().containsKey('p_notify_changes'), isFalse);
    });

    test('senza permesso o senza rete tornano com’erano', () async {
      final state = AppState();
      _phone
        ..permission = 0
        ..answer = 0;
      expect(await state.enableReminders(), PushUpdateResult.permissionDenied);
      expect([state.notify1Day, state.notifyChanges], [false, false]);

      // Consentite dalle impostazioni: si accendono tutti e due da soli.
      _phone.permission = 1;
      expect(await state.enableBlockedReminder(), PushUpdateResult.updated);
      expect([state.notify1Day, state.notifyChanges], [true, true]);

      _server.offline = true;
      expect(
        await state.changeNotificationPreference('same_day', true),
        PushUpdateResult.failed,
      );
      expect(state.notifySameDay, isFalse);
    });

    test('rifiutati uno alla volta, poi consentiti: tornano tutti', () async {
      final state = AppState();
      _phone
        ..permission = 0
        ..answer = 0;
      await state.changeNotificationPreference('1_day', true);
      await state.changeNotificationPreference('7_days', true);
      await state.changeNotificationPreference('changes', true);
      // Uno non lo vuole più.
      await state.changeNotificationPreference('7_days', false);

      _phone.permission = 1;
      expect(await state.enableBlockedReminder(), PushUpdateResult.updated);
      expect(
        [state.notify7Days, state.notify1Day, state.notifyChanges],
        [false, true, true],
      );
      expect(await state.enableBlockedReminder(), isNull);
    });

    test('acceso e rispento senza rete: resta quello salvato', () async {
      final state = AppState();
      await state.changeNotificationPreference('1_day', true);

      _server.offline = true;
      final changes = [
        state.changeNotificationPreference('7_days', true),
        state.changeNotificationPreference('7_days', false),
        state.changeNotificationPreference('1_day', false),
        state.changeNotificationPreference('1_day', true),
      ];
      expect([state.notify7Days, state.notify1Day], [false, true]);
      await Future.wait(changes);
      expect([state.notify7Days, state.notify1Day], [false, true]);
    });

    test('il telefono blocca i promemoria, o limita Remind', () async {
      final state = AppState();
      await state.enableReminders();
      expect(
        [state.notificationsBlocked, state.limitedInBackground],
        [false, false],
      );

      _phone.limited = true;
      await state.changeNotificationPreference('same_day', true);
      expect(
        [state.notificationsBlocked, state.limitedInBackground],
        [false, true],
      );

      // Spenti solo i promemoria, con le notifiche consentite.
      _phone.channelImportance = 0;
      await state.changeNotificationPreference('7_days', true);
      expect(
        [state.notificationsBlocked, state.limitedInBackground],
        [true, false],
      );
    });
  });

  group('avviso di prova', () {
    test('arriva con Remind aperta', () async {
      final state = AppState();
      await state.enableReminders();
      unawaited(state.sendTestPush());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(state.testPush, TestPush.coming);
      expect(_server.names, contains('remind_request_test_push_v1'));

      await _receive({'reminder_type': 'test'}, tag: 'remind-test');
      expect(state.testPush, TestPush.arrived);
      expect(_phone.shown.single['title'], 'Gemme spirituali');
    });

    test('arriva con Remind da parte: lo si trova tra le notifiche', () async {
      final state = AppState();
      await state.enableReminders();
      unawaited(state.sendTestPush());
      await Future<void>.delayed(const Duration(milliseconds: 50));

      await state.followTestPush(inForeground: false);
      await state.followTestPush(inForeground: true);
      expect(state.testPush, TestPush.coming);

      _phone.tray = [
        {'id': 0, 'tag': 'remind-test', 'title': 'Avviso di prova'},
      ];
      await state.followTestPush(inForeground: true);
      expect(state.testPush, TestPush.arrived);
    });

    test('il server non conosce più il telefono: si registra', () async {
      final state = AppState();
      await state.enableReminders();
      _server
        ..registered = false
        ..calls.clear();
      unawaited(state.sendTestPush());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(_server.names.where((name) => name.startsWith('remind')), [
        'remind_request_test_push_v1',
        'remind_register_device_token_v2',
        'remind_request_test_push_v1',
      ]);
      expect(state.testPush, TestPush.coming);
    });

    test('senza rete, o con il server di prima, lo dice subito', () async {
      final state = AppState();
      await state.enableReminders();
      _server.offline = true;
      await state.sendTestPush();
      expect(state.testPush, TestPush.failed);

      _server
        ..offline = false
        ..old = true;
      await state.sendTestPush();
      expect(state.testPush, TestPush.failed);
    });
  });

  group('prossimo avviso', () {
    test('quello del server; se non risponde non si inventa', () async {
      final state = AppState();
      _server.next = {
        'date': '2027-01-05',
        'time': '10:00',
        'title': 'Gemme spirituali',
        'body': 'Domani alle 19:31',
      };
      await state.enableReminders();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(state.nextReminderKnown, isTrue);
      expect(state.nextReminder!.when, DateTime(2027, 1, 5, 10));
      expect(state.nextReminder!.title, 'Gemme spirituali');

      _server.next = null;
      await state.loadNextReminder();
      expect([state.nextReminderKnown, state.nextReminder], [true, null]);

      _server.offline = true;
      await state.loadNextReminder();
      expect(state.nextReminderKnown, isFalse);
    });

    test('come si legge', () {
      final now = DateTime(2027, 1, 4, 22);
      String label(DateTime when) => reminderTimeLabel(when, now);
      expect(label(DateTime(2027, 1, 4, 22, 5)), 'oggi alle 22:05');
      expect(label(DateTime(2027, 1, 5, 10)), 'domani alle 10');
      expect(label(DateTime(2027, 1, 12, 8)), 'martedì 12 gennaio alle 8');
    });
  });

  group('avviso arrivato con Remind aperta', () {
    test('si aggiorna tutto; «Oggi» prende il posto di «Domani»', () async {
      await push.updatePreferences({'1_day': true});
      final before = push.received.value;
      for (var i = 0; i < 2; i++) {
        await _receive({'assignment_id': 'a1'}, tag: 'a1');
      }
      expect(push.received.value, before + 2);
      // Lo stesso incarico, lo stesso numero: il secondo prende il posto del
      // primo. Mai zero, che è quello degli avvisi mostrati da Firebase.
      final ids = [for (final shown in _phone.shown) shown['id'] as int];
      expect(ids.toSet(), hasLength(1));
      expect(ids.first, isNot(0));
      expect((_phone.shown.last['platformSpecifics'] as Map)['tag'], 'a1');

      // Un altro avviso ha un altro numero: se no, toccando il primo si
      // aprirebbe il secondo.
      await _receive({'personal_event_id': 'p1'}, tag: 'p1');
      expect(_phone.shown.removeLast()['id'], isNot(ids.first));

      // Toccandolo si sa di che cosa parla.
      expect(
        NotificationService.dataFromPayload(
          _phone.shown.last['payload'] as String?,
        ),
        {'assignment_id': 'a1'},
      );
    });

    test('«Domani» e «Oggi» spariscono a mezzanotte, gli altri no', () async {
      await push.updatePreferences({'1_day': true});
      final limits = <String, Object?>{};
      for (final type in ['1_day', 'same_day', '7_days', 'new_assignment']) {
        await _receive({'reminder_type': type, 'assignment_id': 'a1'});
        final details = _phone.shown.last['platformSpecifics'] as Map;
        limits[type] = details['timeoutAfter'];
      }
      expect([limits['7_days'], limits['new_assignment']], [null, null]);
      final now = DateTime.now();
      final left = DateTime(now.year, now.month, now.day + 1).difference(now);
      for (final type in ['1_day', 'same_day']) {
        expect(limits[type] as int, closeTo(left.inMilliseconds, 5000));
      }
    });

    test('chi entra dopo non trova gli avvisi di chi è uscito', () async {
      final auth = Supabase.instance.client.auth;
      final session = jsonEncode(auth.currentSession!.toJson());
      await push.updatePreferences({'1_day': true});
      await _receive({'assignment_id': 'a1'}, tag: 'a1');
      expect(_phone.shown, isNotEmpty);
      await signOutOfRemind();
      expect([auth.currentSession, _phone.shown], [null, isEmpty]);
      await auth.recoverSession(session);
    });

    test('avvisi mostrati da una versione di prima', () {
      expect(NotificationService.dataFromPayload('a1'), {
        'assignment_id': 'a1',
      });
      expect(NotificationService.dataFromPayload(null), isEmpty);
      expect(NotificationService.dataFromPayload('{rotto'), isEmpty);
    });
  });

  group('toccando un avviso', () {
    Future<_FakeState> open(WidgetTester tester, {int page = 0}) async {
      final state = _FakeState();
      await tester.pumpWidget(
        AppScope(
          notifier: state,
          child: MaterialApp(home: ShellScreen(initialIndex: page)),
        ),
      );
      await tester.pump();
      return state;
    }

    Future<void> tap(WidgetTester tester, Map<String, String> data) async {
      push.openedPush.value = data;
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
    }

    testWidgets('si apre il suo incarico, anche appena aggiunto', (
      tester,
    ) async {
      final state = await open(tester);
      state.arriving.add(_FakeState._assignment('nuovo'));
      // La prima risposta può essere superata dalla ricarica della riapertura.
      state.arrivingLater.add(_FakeState._assignment('nuovissimo'));
      for (final id in ['nuovo', 'nuovissimo']) {
        await tap(tester, {
          'reminder_type': 'new_assignment',
          'assignment_id': id,
        });
        expect(
          tester
              .widget<AssignmentDetailScreen>(
                find.byType(AssignmentDetailScreen).last,
              )
              .assignmentId,
          id,
        );
        expect(push.openedPush.value, isNull);
      }
    });

    testWidgets('più incarichi, uno annullato, un impegno: la Home', (
      tester,
    ) async {
      final state = await open(tester, page: 2);
      for (final data in [
        {'reminder_type': 'new_assignment'},
        {'reminder_type': 'removed_assignment'},
        {'reminder_type': '1_day', 'personal_event_id': 'p1'},
        {'reminder_type': '1_day', 'assignment_id': 'non-c-e-più'},
      ]) {
        final before = state.loads;
        await tap(tester, data);
        expect(find.byType(AssignmentDetailScreen), findsNothing);
        expect(tester.widget<IndexedStack>(find.byType(IndexedStack)).index, 0);
        expect(state.loads, greaterThan(before));
      }
    });

    testWidgets('la prova porta al Profilo', (tester) async {
      await open(tester);
      await tap(tester, {'reminder_type': 'test'});
      expect(tester.widget<IndexedStack>(find.byType(IndexedStack)).index, 2);
      expect(find.byType(ProfileScreen), findsOneWidget);
    });

    testWidgets('nel Profilo, arrivato un avviso si vede il prossimo', (
      tester,
    ) async {
      final state = await open(tester, page: 2);
      push.received.value++;
      await tester.pump();
      expect(state.reminderLoads, 1);
    });

    testWidgets('nel Profilo si legge solo quello che è vero', (tester) async {
      final state = await open(tester, page: 2);
      Future<void> show(void Function() change) async {
        change();
        state.notifyListeners();
        await tester.pump();
      }

      Finder text(String value) =>
          find.textContaining(value, skipOffstage: false);
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      NextReminder next(String title) => NextReminder(
        when: DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 10),
        title: title,
      );

      await show(() => state.notify1Day = true);
      expect(text('I promemoria arrivano al mattino.'), findsOneWidget);

      // Anche con un incarico domani: il suo avviso è già arrivato.
      await show(() => state.nextReminderKnown = true);
      expect(text('Per ora non ci sono avvisi in programma.'), findsOneWidget);

      await show(() => state.nextReminder = next('Gemme spirituali'));
      expect(
        find.text(
          'Prossimo avviso domani alle 10: Gemme spirituali.',
          skipOffstage: false,
        ),
        findsOneWidget,
      );
      await show(() => state.nextReminder = next('Cosa direste?'));
      expect(
        find.text(
          'Prossimo avviso domani alle 10: Cosa direste?',
          skipOffstage: false,
        ),
        findsOneWidget,
      );

      await show(() => state.testPush = TestPush.arrived);
      expect(text('gli avvisi funzionano'), findsOneWidget);

      // Con la batteria limitata non si promette niente.
      await show(() => state.limitedInBackground = true);
      expect(text('Remind è limitata dal telefono'), findsOneWidget);
      expect(text('ma solo perché Remind è aperta.'), findsOneWidget);
      expect(text('gli avvisi funzionano'), findsNothing);
      expect(text('Prossimo avviso'), findsNothing);
    });

    testWidgets('gli avvisi ai responsabili non aprono niente a un altro', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, {'reminder_type': 'registration'});
      expect(find.text('Area riservata'), findsNothing);
    });

    testWidgets('Remind aperta a lungo si aggiorna da sola', (tester) async {
      final state = await open(tester);
      expect(state.loads, 0);
      await tester.pump(const Duration(minutes: 5, seconds: 1));
      expect(state.loads, 1);
      push.received.value++;
      await tester.pump();
      expect([state.loads, state.reminderLoads], [2, 0]);

      // Da parte, niente: ci pensa la riapertura.
      for (final step in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(step);
      }
      await tester.pump(const Duration(minutes: 11));
      expect(state.loads, 2);
      for (final step in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(step);
      }
    });
  });
}
