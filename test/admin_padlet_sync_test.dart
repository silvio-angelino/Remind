import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:remind/app.dart';
import 'package:remind/screens/admin_padlet_sync_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Il server con un programma che ha molti incarichi in meno di prima.
class _FakeServer {
  /// Gli incarichi del PDF da confermare; null se è tutto aggiornato.
  int? waiting = 10;

  /// Il PDF cambia ancora mentre si conferma.
  bool changesAgain = false;

  /// Padlet non lascia scaricare il PDF: il programma resta com'era.
  bool unreadable = false;
  final calls = <Map<String, dynamic>>[];

  Future<http.Response> handle(http.Request request) async {
    http.Response json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
      request: request,
    );

    switch (request.url.path) {
      case '/functions/v1/padlet-sync':
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        calls.add(body);
        if (changesAgain) {
          waiting = 8;
        } else if (!unreadable && body['assignments'] == waiting) {
          waiting = null;
        }
        return json({'ok': true});
      case '/rest/v1/rpc/admin_backend_health_v1':
        final now = DateTime.now().toUtc().toIso8601String();
        return json({
          'sync': {
            'last_run_at': now,
            'status': waiting == null ? 'ok' : 'attention',
            'message': waiting == null
                ? 'Tutto aggiornato: 2 programmi letti.'
                : '1 programma da controllare.',
            'details': {
              'documents': [
                {'name': 'Presidenza', 'state': 'ok', 'text': 'Aggiornato.'},
                {
                  'name': 'Infrasettimanale gennaio',
                  'state': waiting == null ? 'ok' : 'attention',
                  'text': waiting == null
                      ? 'Aggiornato.'
                      : 'Il PDF ha $waiting incarichi, prima erano 30: '
                            'non è cambiato nulla.',
                  'accept': ?waiting,
                },
              ],
            },
          },
        });
      default:
        return json(<Object>[]);
    }
  }
}

void main() {
  final server = _FakeServer();

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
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

  setUp(() {
    server
      ..waiting = 10
      ..changesAgain = false
      ..unreadable = false
      ..calls.clear();
  });

  // Le risposte del server arrivano fuori dal tempo finto della prova.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: RemindApp.lightTheme(),
        home: const AdminPadletSyncScreen(),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await settle(tester);
  }

  testWidgets('«È giusto così» conferma proprio quel programma', (
    tester,
  ) async {
    await open(tester);
    expect(find.textContaining('prima erano 30'), findsOneWidget);
    expect(find.text('È giusto così'), findsOneWidget);

    await tap(tester, 'È giusto così');
    expect(find.text('Confermare il programma?'), findsOneWidget);
    await tap(tester, 'Annulla');
    expect(server.calls, isEmpty);

    await tap(tester, 'È giusto così');
    await tap(tester, 'Conferma');
    expect(server.calls, [
      {
        'action': 'accept_program',
        'program': 'Infrasettimanale gennaio',
        'assignments': 10,
      },
    ]);
    expect(find.text('È giusto così'), findsNothing);
    expect(find.text('Sincronizzazione completata.'), findsOneWidget);
  });

  testWidgets('se intanto il PDF è cambiato ancora, si richiede', (
    tester,
  ) async {
    server.changesAgain = true;
    await open(tester);
    await tap(tester, 'È giusto così');
    await tap(tester, 'Conferma');
    expect(
      find.text('Il programma è cambiato nel frattempo: controllalo di nuovo.'),
      findsOneWidget,
    );
    expect(find.textContaining('Il PDF ha 8 incarichi'), findsOneWidget);
    expect(find.text('È giusto così'), findsOneWidget);
  });

  testWidgets('se il PDF non si può leggere, non dice che è cambiato', (
    tester,
  ) async {
    server.unreadable = true;
    await open(tester);
    await tap(tester, 'È giusto così');
    await tap(tester, 'Conferma');
    expect(
      find.text('Il programma non è stato confermato. Riprova tra poco.'),
      findsOneWidget,
    );
    expect(find.text('È giusto così'), findsOneWidget);

    server.unreadable = false;
    await tap(tester, 'È giusto così');
    await tap(tester, 'Conferma');
    expect(find.text('Sincronizzazione completata.'), findsOneWidget);
    expect(find.text('È giusto così'), findsNothing);
  });

  testWidgets('senza niente da confermare il pulsante non c’è', (tester) async {
    server.waiting = null;
    await open(tester);
    expect(find.text('Infrasettimanale gennaio'), findsOneWidget);
    expect(find.text('È giusto così'), findsNothing);
    await tap(tester, 'Sincronizza adesso');
    expect(server.calls, [<String, dynamic>{}]);
  });
}
