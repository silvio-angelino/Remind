import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:remind/app_version.dart';
import 'package:remind/models/assignment.dart';
import 'package:remind/models/personal_event.dart';
import 'package:remind/services/timeout_client.dart';
import 'package:remind/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String _day(int offset) {
  final now = DateTime.now();
  return DateTime(
    now.year,
    now.month,
    now.day + offset,
  ).toIso8601String().substring(0, 10);
}

DateTime _date(int offset) => DateTime.parse(_day(offset));

/// Un server finto che ricorda date spostate e richieste ricevute.
class _FakeServer {
  final overrides = <String, String>{};
  final calls = <String>[];
  String status = 'pending';

  Future<http.Response> handle(http.Request request) async {
    http.Response json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
      request: request,
    );

    final path = request.url.path;
    calls.add('${request.method} $path');

    switch (path) {
      case '/rest/v1/profiles':
        return json([
          {'member_id': 'm1', 'role': 'member'},
        ]);
      case '/rest/v1/members':
        return json([
          {
            'first_name': 'Mario',
            'last_name': 'Rossi',
            'congregation_id': 'c1',
          },
        ]);
      case '/rest/v1/congregations':
        return json([
          {'name': 'Prova'},
        ]);
      case '/rest/v1/rpc/remind_my_assignments_v2':
        return json([
          {
            'id': 'part',
            'assignment_type': 'Preghiera iniziale',
            'assignment_date': _day(5),
            'start_time': '19:15:00',
            'duration_minutes': 0,
            'my_role': 'primary',
            'response_status': status,
          },
          {
            'id': 'week',
            'assignment_type': 'Usciere',
            'assignment_date': _day(10),
            'assignment_end_date': _day(16),
            'duration_minutes': 0,
            'my_role': 'primary',
            'response_status': 'pending',
          },
        ]);
      case '/rest/v1/rpc/remind_set_my_assignment_response_v2':
        final body = jsonDecode(request.body) as Map;
        if (body['p_assignment_id'] == 'part') {
          status = '${body['p_status']}';
        }
        return json(<Object>[]);
      case '/rest/v1/assignment_date_overrides':
        if (request.method == 'POST') {
          for (final row in jsonDecode(request.body) as List) {
            overrides['${row['assignment_key']}'] = '${row['new_date']}';
          }
          return json(<Object>[]);
        }
        if (request.method == 'DELETE') {
          overrides.clear();
          return json(<Object>[]);
        }
        return json([
          for (final entry in overrides.entries)
            {'assignment_key': entry.key, 'new_date': entry.value},
        ]);
      default:
        return json(<Object>[]);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final server = _FakeServer();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://prova.supabase.co',
      publishableKey: 'chiave-di-prova',
      httpClient: MockClient(server.handle),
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
        'expires_in': 3600,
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
  });

  setUp(() {
    server.overrides.clear();
    server.calls.clear();
    server.status = 'pending';
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 40));

  test('la risposta si vede subito e resta dopo il ricaricamento', () async {
    final state = AppState();
    expect(await state.loadCurrentUserData(), isTrue);

    await state.updateAssignmentStatus('part', AssignmentStatus.confirmed);
    expect(state.assignmentById('part')!.status, AssignmentStatus.confirmed);

    await settle();
    expect(state.assignmentById('part')!.status, AssignmentStatus.confirmed);
  });

  test(
    'spostare una parte: nuova data, poi di nuovo quella prevista',
    () async {
      final state = AppState();
      await state.loadCurrentUserData();

      await state.updateAssignmentDate('part', _date(12));
      expect(state.assignmentById('part')!.date, _date(12));
      // Due chiavi: quella dell'incarico e quella letta dai promemoria.
      expect(server.overrides, hasLength(2));
      expect(server.overrides.values.toSet(), {_day(12)});

      await settle();
      final moved = state.assignmentById('part')!;
      expect(moved.date, _date(12));
      expect(moved.plannedDate, _date(5));

      await state.updateAssignmentDate('part', _date(5));
      await settle();
      expect(server.overrides, isEmpty);
      expect(state.assignmentById('part')!.date, _date(5));
      expect(state.assignmentById('part')!.movedFrom, isNull);
    },
  );

  test('un servizio settimanale si sposta di settimane intere', () async {
    final state = AppState();
    await state.loadCurrentUserData();

    // Un giorno qualsiasi della settimana dopo: vale il suo inizio.
    await state.updateAssignmentDate('week', _date(20));
    await settle();

    final moved = state.assignmentById('week')!;
    expect(moved.date, _date(17));
    expect(moved.endDate, _date(23));
  });

  test('«Non posso» e poi lo scambio: nel giorno nuovo ci sarà', () async {
    server.status = 'unavailable';
    final state = AppState();
    await state.loadCurrentUserData();
    expect(state.assignmentById('part')!.status, AssignmentStatus.unavailable);

    await state.updateAssignmentDate('part', _date(12));
    await settle();
    expect(server.status, 'confirmed');
    expect(state.assignmentById('part')!.status, AssignmentStatus.confirmed);
  });

  test(
    'gli impegni ripetuti non saltano né si ripetono col cambio dell’ora',
    () {
      final state = AppState();
      state.personalEvents.addAll([
        PersonalEvent(
          id: 'g',
          name: 'Medicina',
          date: DateTime(2026, 10, 20),
          repetition: 'Ogni giorno',
        ),
        PersonalEvent(
          id: 's',
          name: 'Studio',
          date: DateTime(2026, 10, 18),
          repetition: 'Ogni settimana',
        ),
      ]);

      List<int> days(String id, DateTime month) => [
        for (final event in state.personalEventsForMonth(month))
          if (event.id == id) event.date.day,
      ];

      // Il 25 ottobre dura 25 ore, il 28 marzo 23.
      expect(days('g', DateTime(2026, 10)), [
        for (var day = 20; day <= 31; day++) day,
      ]);
      expect(days('s', DateTime(2026, 10)), [18, 25]);
      expect(days('s', DateTime(2027, 3)), [7, 14, 21, 28]);
      expect(days('g', DateTime(2027, 3)), [
        for (var day = 1; day <= 31; day++) day,
      ]);
    },
  );

  test('la guida si apre solo la prima volta', () async {
    final state = AppState();
    expect(await state.shouldShowGuide(), isTrue);
    await state.markGuideSeen();
    expect(await state.shouldShowGuide(), isFalse);
  });

  group('tempo massimo delle richieste', () {
    test('una richiesta senza risposta si ferma', () async {
      final client = TimeoutClient(
        inner: MockClient((_) => Completer<http.Response>().future),
        limit: const Duration(milliseconds: 30),
      );
      await expectLater(
        client.get(Uri.parse('https://prova.supabase.co/auth/v1/user')),
        throwsA(isA<TimeoutException>()),
      );
    });

    test('la lettura dei programmi può durare di più', () async {
      final client = TimeoutClient(
        inner: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          return http.Response('ok', 200);
        }),
        limit: const Duration(milliseconds: 20),
      );
      final response = await client.post(
        Uri.parse('https://prova.supabase.co/functions/v1/padlet-sync'),
      );
      expect(response.body, 'ok');
    });

    test('ma nessuna funzione del server resta appesa', () async {
      final client = TimeoutClient(
        inner: MockClient((_) => Completer<http.Response>().future),
        limit: const Duration(milliseconds: 10),
      );
      for (final name in ['padlet-sync', 'review-profile-change']) {
        await expectLater(
          client.post(
            Uri.parse('https://prova.supabase.co/functions/v1/$name'),
          ),
          throwsA(isA<TimeoutException>()),
        );
      }
    });
  });

  test('la versione mostrata è quella dell’app', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version:\s*([0-9.]+)',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    expect(kAppVersion, version);
  });
}
