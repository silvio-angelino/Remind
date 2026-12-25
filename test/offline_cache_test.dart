import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:remind/models/assignment.dart';
import 'package:remind/models/personal_event.dart';
import 'package:remind/services/offline_cache.dart';
import 'package:remind/state/app_state.dart';
import 'package:remind/utils/date_labels.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Il server finto: risponde come Supabase finché c'è "connessione".
class _FakeServer {
  bool online = true;
  bool serverError = false;

  /// Il servizio è fermo: codice HTTP e corpo della risposta.
  (int, String)? outage;

  /// Gli impegni personali salvati, e se la prossima risposta si perde.
  final savedEvents = <Map<String, dynamic>>[];
  bool loseNextAnswer = false;

  late http.Request _request;

  http.Response _json(Object body) => http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
        request: _request,
      );

  Future<http.Response> handle(http.Request request) async {
    _request = request;
    if (!online) {
      throw http.ClientException('Nessuna connessione', request.url);
    }
    if (outage case (final int status, final String body)) {
      return http.Response(body, status, request: request);
    }
    if (serverError) {
      return http.Response(
        jsonEncode({'message': 'errore', 'code': 'XX000'}),
        500,
        headers: {'content-type': 'application/json'},
        request: request,
      );
    }

    switch (request.url.path) {
      case '/rest/v1/profiles':
        return _json([
          {'member_id': 'm1', 'role': 'member'},
        ]);
      case '/rest/v1/members':
        return _json([
          {
            'first_name': 'Mario',
            'last_name': 'Rossi',
            'congregation_id': 'c1',
          },
        ]);
      case '/rest/v1/congregations':
        return _json([
          {'name': 'Prova'},
        ]);
      case '/rest/v1/rpc/remind_my_assignments_v2':
        return _json([
          {
            'id': 'a1',
            'assignment_type': 'Preghiera iniziale',
            'assignment_date': '2027-01-13',
            'start_time': '19:15:00',
            'duration_minutes': 0,
            'my_role': 'primary',
            'response_status': 'pending',
          },
        ]);
      case '/rest/v1/personal_events':
        if (request.method == 'POST') {
          final event = {
            ...jsonDecode(request.body) as Map<String, dynamic>,
            'id': 'n${savedEvents.length + 1}',
          };
          savedEvents.add(event);
          if (loseNextAnswer) {
            loseNextAnswer = false;
            throw http.ClientException('Risposta persa', request.url);
          }
          return _json(event);
        }
        return _json([
          {
            'id': 'p1',
            'name': 'Visita dal dentista',
            'assignment': null,
            'event_date': '2027-01-10',
            'repetition': 'Mai',
          },
          ...savedEvents,
        ]);
      case '/rest/v1/rpc/remind_set_my_assignment_response_v2':
        // La risposta è salvata, poi la rete cade.
        online = false;
        return _json({'ok': true});
      default:
        // touch_last_seen, date spostate, riepilogo: nessun dato.
        return _json(<Object>[]);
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
      // Come nell'app: un solo nuovo tentativo, subito.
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
    server.online = true;
    server.serverError = false;
    server.outage = null;
    server.savedEvents.clear();
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  test('senza connessione Remind mostra gli ultimi dati scaricati', () async {
    // 1. Con la connessione: dati dal server, e copia sul telefono.
    final first = AppState();
    expect(await first.loadCurrentUserData(), isTrue);
    expect(first.assignments.map((a) => a.id), ['a1']);
    expect(first.personalEvents.map((e) => e.id), ['p1']);
    expect(first.offlineSince, isNull);
    await settle();

    // 2. L'app si riapre senza connessione: stessi dati, dalla copia.
    server.online = false;
    final offline = AppState();
    expect(await offline.loadCurrentUserData(), isTrue);
    expect(offline.fullName, 'Mario Rossi');
    expect(offline.congregation, 'Prova');
    expect(offline.assignments.map((a) => a.id), ['a1']);
    expect(offline.assignments.single.time, '19:15');
    expect(offline.personalEvents.map((e) => e.id), ['p1']);
    expect(offline.offlineSince, isNotNull);

    // Un aggiornamento senza rete non toglie niente.
    await offline.loadMyAssignments(silent: true);
    await offline.loadPersonalEvents(silent: true);
    expect(offline.assignments, hasLength(1));
    expect(offline.personalEvents, hasLength(1));
    expect(offline.offlineSince, isNotNull);

    // 3. Torna la connessione: dati freschi, niente più avviso.
    server.online = true;
    await offline.loadMyAssignments(silent: true);
    expect(offline.offlineSince, isNull);

    // 4. Uscita dall'account: la copia sparisce.
    offline.clearRemoteData();
    await settle();
    server.online = false;
    final afterLogout = AppState();
    expect(await afterLogout.loadCurrentUserData(), isFalse);
    expect(afterLogout.assignments, isEmpty);
  });

  test('servizio fermo: si riapre con gli ultimi dati', () async {
    final first = AppState();
    expect(await first.loadCurrentUserData(), isTrue);
    await settle();

    for (final outage in [
      (503, '<html>Service Unavailable</html>'),
      (540, '<html>Project paused</html>'),
      (503, jsonEncode({'message': 'terminating', 'code': '57P01'})),
    ]) {
      server.outage = outage;
      final next = AppState();
      expect(await next.loadCurrentUserData(), isTrue, reason: '$outage');
      expect(next.fullName, 'Mario Rossi');
      expect(next.assignments.map((a) => a.id), ['a1']);
      expect(next.offlineSince, isNotNull);
      expect(next.serviceDown, isTrue);
    }

    first.clearRemoteData();
    await settle();
  });

  test('una risposta data resta anche se poi cade la rete', () async {
    final first = AppState();
    expect(await first.loadCurrentUserData(), isTrue);
    await settle();

    await first.updateAssignmentStatus('a1', AssignmentStatus.confirmed);
    await settle();
    expect(server.online, isFalse);

    final reopened = AppState();
    expect(await reopened.loadCurrentUserData(), isTrue);
    expect(reopened.assignments.single.status, AssignmentStatus.confirmed);

    first.clearRemoteData();
    await settle();
  });

  test('un impegno già salvato non si aggiunge due volte', () async {
    final state = AppState();
    expect(await state.loadCurrentUserData(), isTrue);
    final event = PersonalEvent(
      id: '',
      name: 'Cena',
      assignment: 'Portare il dolce',
      date: DateTime(2027, 1, 20),
      repetition: 'Mai',
    );

    server.loseNextAnswer = true;
    await expectLater(state.addPersonalEvent(event), throwsException);
    // Intanto Remind può aver ricaricato l'elenco: c'è già.
    await state.loadPersonalEvents(silent: true);
    await state.addPersonalEvent(event);
    expect(server.savedEvents, hasLength(1));
    expect(state.personalEvents.map((e) => e.id), ['p1', 'n1']);

    // Uno uguale, chiesto apposta, si aggiunge.
    await state.addPersonalEvent(event);
    expect(server.savedEvents, hasLength(2));

    state.clearRemoteData();
    await settle();
  });

  test('copia vecchia: non si dice che la persona è libera', () {
    final state = AppState()..assignmentsError = null;
    expect(state.assignmentsMissing, isFalse);
    state.offlineSince = DateTime(2026, 12, 2);
    expect(state.assignmentsMissing, isTrue);
  });

  test('se il server risponde con un errore la copia non si usa', () async {
    final first = AppState();
    expect(await first.loadCurrentUserData(), isTrue);
    await settle();

    server.serverError = true;
    final next = AppState();
    expect(await next.loadCurrentUserData(), isFalse);
    expect(next.offlineSince, isNull);

    first.clearRemoteData();
    await settle();
  });

  test('la copia è legata all\'account', () async {
    await OfflineCache.save('u1', OfflineCache.profile, {'name': 'Mario'});
    expect(await OfflineCache.read('u2', OfflineCache.profile), isNull);
    final copy = await OfflineCache.read('u1', OfflineCache.profile);
    expect((copy!.data as Map)['name'], 'Mario');
    await OfflineCache.clear();
    expect(await OfflineCache.read('u1', OfflineCache.profile), isNull);
  });

  test('la riga «Senza connessione» dice di quando sono i dati', () {
    final now = DateTime(2026, 12, 16, 18, 0);
    expect(
      offlineLabel(DateTime(2026, 12, 16, 14, 5), now),
      'Senza connessione · dati delle 14:05',
    );
    expect(
      offlineLabel(DateTime(2026, 12, 15, 21, 0), now),
      'Senza connessione · dati di ieri',
    );
    expect(
      offlineLabel(DateTime(2026, 12, 2, 9, 0), now),
      'Senza connessione · dati del 2 dicembre',
    );
    expect(
      offlineLabel(DateTime(2026, 12, 16, 14, 5), now, serviceDown: true),
      'Servizio fermo · dati delle 14:05',
    );
  });

  test('servizio fermo: si usa la copia sul telefono', () {
    PostgrestException failure(String code) =>
        PostgrestException(message: 'errore', code: code);

    // Rete assente, manutenzione, database non raggiungibile.
    expect(AppState.isOfflineError(TimeoutException('lenta')), isTrue);
    expect(AppState.isOfflineError(failure('503')), isTrue);
    expect(AppState.isOfflineError(failure('PGRST002')), isTrue);

    // Una risposta vera del server: la copia sarebbe sbagliata.
    expect(AppState.isOfflineError(failure('500')), isFalse);
    expect(AppState.isOfflineError(failure('PGRST301')), isFalse);
    expect(AppState.isOfflineError(failure('42501')), isFalse);
    expect(AppState.isOfflineError(failure('P0001')), isFalse);
  });
}
