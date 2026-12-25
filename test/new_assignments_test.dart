import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:remind/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Un server finto con le regole di remind_new_assignments_v2: leggere i
/// nuovi incarichi non li segna come visti, lo fa solo quello che l'app
/// rimanda dopo che la persona ha chiuso il riepilogo.
class _FakeServer {
  final assignments = <String>[];

  /// Fin dove la persona ha visto (la posizione nell'elenco).
  int seen = 0;
  int requests = 0;
  bool offline = false;
  bool loseAnswer = false;

  /// La risposta aspetta finché non si completa.
  Completer<void>? hold;

  Future<http.Response> handle(http.Request request) async {
    if (!request.url.path.endsWith('/remind_new_assignments_v2')) {
      return http.Response('[]', 200, request: request);
    }
    requests++;
    if (offline) {
      throw http.ClientException('Nessuna connessione', request.url);
    }
    final until = (jsonDecode(request.body) as Map)['p_seen_until'];
    if (until != null) {
      final position = int.parse('$until'.split('.').last);
      if (position > seen) seen = position;
    }
    final rows = [
      for (var i = seen; i < assignments.length; i++)
        {
          'id': assignments[i],
          'assignment_type': 'Preghiera iniziale',
          'assignment_date': '2027-01-${10 + i}',
          'start_time': '19:15',
          'my_role': 'primary',
          'seen_until': '2026-12-25T10:00:00.${assignments.length}',
        },
    ];
    await hold?.future;
    if (loseAnswer) {
      throw http.ClientException('Risposta persa', request.url);
    }
    return http.Response(
      jsonEncode(rows),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
      request: request,
    );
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
  });

  Future<void> signIn(String user) =>
      Supabase.instance.client.auth.recoverSession(
        jsonEncode({
          'access_token': 'token-di-$user',
          'token_type': 'bearer',
          'expires_in': 3600,
          'refresh_token': 'refresh-di-$user',
          'user': {
            'id': user,
            'aud': 'authenticated',
            'email': '$user@example.com',
            'created_at': '2026-01-01T00:00:00Z',
            'app_metadata': <String, dynamic>{},
            'user_metadata': <String, dynamic>{},
          },
        }),
      );

  setUp(() async {
    await signIn('mario');
    server
      ..assignments.clear()
      ..seen = 0
      ..requests = 0
      ..offline = false
      ..loseAnswer = false
      ..hold = null;
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  List<String> waiting(AppState state) => [
    for (final notice in state.pendingNewAssignmentNotices) notice.id,
  ];

  test('Remind chiusa prima di vedere il riepilogo: torna', () async {
    server.assignments.add('a');
    final first = AppState();
    await first.loadNewAssignmentDigest();
    expect(waiting(first), ['a']);

    final reopened = AppState();
    await reopened.loadNewAssignmentDigest();
    expect(waiting(reopened), ['a']);

    // Visto e chiuso: da qui in poi non torna più.
    reopened.markNewAssignmentsShown(reopened.pendingNewAssignmentNotices);
    expect(waiting(reopened), isEmpty);
    await settle();
    expect(server.seen, 1);

    final last = AppState();
    await last.loadNewAssignmentDigest();
    expect(waiting(last), isEmpty);
  });

  test('una risposta persa non fa perdere il nuovo incarico', () async {
    server
      ..assignments.add('a')
      ..loseAnswer = true;
    final state = AppState();
    await expectLater(state.loadNewAssignmentDigest(), throwsException);
    server.loseAnswer = false;
    await state.loadNewAssignmentDigest();
    expect(waiting(state), ['a']);
  });

  test('quello arrivato a riepilogo aperto resta in attesa', () async {
    server.assignments.add('a');
    final state = AppState();
    await state.loadNewAssignmentDigest();
    final shown = state.pendingNewAssignmentNotices;

    server.assignments.add('b');
    await state.loadNewAssignmentDigest();
    state.markNewAssignmentsShown(shown);
    expect(waiting(state), ['b']);
    await settle();
    expect(waiting(state), ['b']);
    expect(server.seen, 1);
  });

  test('aperto toccando il suo avviso: il riepilogo non lo ripete', () async {
    // Prima l'elenco, poi il tocco.
    server.assignments.addAll(['a', 'b']);
    final state = AppState();
    await state.loadNewAssignmentDigest();
    state.markAssignmentOpened('a');
    expect(waiting(state), ['b']);
    await state.loadNewAssignmentDigest();
    expect(waiting(state), ['b']);
    // «b» non è stato ancora visto: il server non deve segnare niente.
    expect(server.seen, 0);
    state.markAssignmentOpened('b');
    await settle();
    expect(server.seen, 2);

    // Prima il tocco, poi l'elenco.
    server.assignments.add('c');
    state.markAssignmentOpened('c');
    await state.loadNewAssignmentDigest();
    await settle();
    expect(waiting(state), isEmpty);
    expect(server.seen, 3);
    expect(server.requests, 5);
  });

  test('senza rete, che l’ha visto si dice con la richiesta dopo', () async {
    server.assignments.add('a');
    final state = AppState();
    await state.loadNewAssignmentDigest();
    server.offline = true;
    state.markNewAssignmentsShown(state.pendingNewAssignmentNotices);
    await settle();
    expect(server.seen, 0);

    server.offline = false;
    await state.loadNewAssignmentDigest();
    expect(waiting(state), isEmpty);
    expect(server.seen, 1);
  });

  test('una risposta vecchia non riporta quelli già visti', () async {
    server
      ..assignments.add('a')
      ..hold = Completer<void>();
    final state = AppState();
    final old = state.loadNewAssignmentDigest();
    await settle();
    final held = server.hold!;
    server.hold = null;
    await state.loadNewAssignmentDigest();
    state.markNewAssignmentsShown(state.pendingNewAssignmentNotices);
    held.complete();
    await old;
    await settle();
    expect(waiting(state), isEmpty);
  });

  test('sessione finita a riepilogo aperto: chi entra vede i suoi', () async {
    server.assignments.add('di Mario');
    final state = AppState();
    await state.loadNewAssignmentDigest();
    final shown = state.pendingNewAssignmentNotices;

    // Come in main.dart: via i dati, poi l'accesso, e il foglio si chiude.
    await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    state.clearRemoteData();
    state.markNewAssignmentsShown(shown);
    await settle();
    expect(server.seen, 0);

    server.assignments
      ..clear()
      ..add('di Anna');
    await signIn('anna');
    await state.loadNewAssignmentDigest();
    expect(waiting(state), ['di Anna']);
    expect(server.seen, 0);
  });

  test('uscita mentre arriva la risposta: non resta niente', () async {
    server
      ..assignments.add('a')
      ..hold = Completer<void>();
    final state = AppState();
    final load = state.loadNewAssignmentDigest();
    await settle();
    state.clearRemoteData();
    server.hold!.complete();
    await load;
    expect(waiting(state), isEmpty);
  });
}
