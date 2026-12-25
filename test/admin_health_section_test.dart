import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remind/app.dart';
import 'package:remind/screens/admin_health_section.dart';

/// Stato del server come lo restituisce admin_backend_health_v1.
Map<String, dynamic> health({
  required DateTime syncAt,
  required DateTime pushAt,
  String syncStatus = 'attention',
  int people = 0,
  int? failures,
}) {
  return {
    'now': DateTime.now().toUtc().toIso8601String(),
    'sync': {
      'last_run_at': syncAt.toUtc().toIso8601String(),
      'last_ok_at': syncAt.toUtc().toIso8601String(),
      'status': syncStatus,
      'message': syncStatus == 'ok'
          ? 'Tutto aggiornato: 12 programmi letti.'
          : '1 programma da controllare.',
      'details': {
        'documents': [
          {'name': 'Infrasettimanale novembre', 'state': 'ok', 'text': 'Aggiornato.'},
          {
            'name': 'Infrasettimanale dicembre',
            'state': syncStatus == 'ok' ? 'ok' : 'attention',
            'text': syncStatus == 'ok'
                ? 'Aggiornato.'
                : 'Da controllare: 1 nome non presente nell\'elenco della congregazione (Rosa Bianchi (23 dicembre)).',
          },
          {'name': 'Planimetria parcheggi', 'state': 'ignored', 'text': 'Non contiene incarichi.'},
        ],
      },
    },
    'push': {
      'last_run_at': pushAt.toUtc().toIso8601String(),
      'status': 'ok',
      'message': 'Controllo eseguito: nessun promemoria da inviare adesso.',
    },
    'accounts': 8,
    'people_with_reminders': people,
    'push_failures': ?failures,
    'pending_links': 3,
    'pending_profile_changes': 0,
    'unanswered_next_7_days': 5,
    'unavailable': [
      {
        'name': 'Mario Rossi',
        'type': 'Microfonista',
        'date': DateTime.now().add(const Duration(days: 4)).toIso8601String().substring(0, 10),
        'note': 'Sono fuori città',
      },
    ],
  };
}

Widget wrap(Widget child) {
  return MaterialApp(
    theme: RemindApp.lightTheme(),
    home: Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [child],
      ),
    ),
  );
}

void main() {
  testWidgets('mostra stato, cose da fare, «Non posso» e avvisi', (tester) async {
    final now = DateTime.now();
    var openedLinks = false;
    await tester.pumpWidget(wrap(AdminHealthSection(
      onOpenPendingLinks: () => openedLinks = true,
      loader: () async => (
        health: health(
          syncAt: now.subtract(const Duration(hours: 2)),
          pushAt: now.subtract(const Duration(minutes: 1)),
        ),
        notices: [
          {
            'id': 'n1',
            'title': 'Programma da controllare',
            'body': 'Infrasettimanale dicembre: Da controllare',
            'read_at': null,
            'created_at': now.toUtc().toIso8601String(),
          },
        ],
      ),
    )));
    await tester.pumpAndSettle();

    expect(find.text('Stato di Remind'), findsOneWidget);
    expect(find.textContaining('1 programma da controllare.'), findsOneWidget);
    expect(find.textContaining('Attivi'), findsOneWidget);
    expect(find.textContaining('Nessuno li riceve ancora'), findsOneWidget);
    expect(find.text('3 registrazioni da approvare'), findsOneWidget);
    expect(find.text('5 incarichi senza risposta'), findsOneWidget);
    expect(find.text('Mario Rossi'), findsOneWidget);
    expect(find.textContaining('«Sono fuori città»'), findsOneWidget);
    expect(find.text('Programma da controllare'), findsOneWidget);
    expect(find.text('Segna come letti'), findsOneWidget);

    await tester.tap(find.text('3 registrazioni da approvare'));
    expect(openedLinks, isTrue);

    // Il dettaglio dei programmi: prima quello da controllare, niente
    // planimetria.
    await tester.tap(find.text('Programmi da Padlet'));
    await tester.pumpAndSettle();
    expect(find.text('Infrasettimanale dicembre'), findsOneWidget);
    expect(find.text('Planimetria parcheggi'), findsNothing);
  });

  testWidgets('promemoria fermi e sincronizzazione ferma si vedono subito', (tester) async {
    final now = DateTime.now();
    await tester.pumpWidget(wrap(AdminHealthSection(
      loader: () async => (
        health: health(
          syncAt: now.subtract(const Duration(days: 2)),
          pushAt: now.subtract(const Duration(hours: 3)),
          syncStatus: 'ok',
          people: 4,
        ),
        notices: const <Map<String, dynamic>>[],
      ),
    )));
    await tester.pumpAndSettle();

    expect(find.textContaining('La sincronizzazione è ferma.'), findsOneWidget);
    expect(find.textContaining('Fermi. Ultimo controllo'), findsOneWidget);
    expect(find.textContaining('Li ricevono 4 persone.'), findsOneWidget);
    expect(find.text('Avvisi'), findsNothing);
  });

  testWidgets('un promemoria non partito si vede, anche se i controlli vanno', (tester) async {
    final now = DateTime.now();
    for (final (failures, text) in [
      (1, '1 promemoria non inviato negli ultimi 7 giorni.'),
      (3, '3 promemoria non inviati negli ultimi 7 giorni.'),
      (0, 'Attivi · controllo'),
    ]) {
      await tester.pumpWidget(wrap(AdminHealthSection(
        key: ValueKey(failures),
        loader: () async => (
          health: health(
            syncAt: now.subtract(const Duration(hours: 1)),
            pushAt: now.subtract(const Duration(minutes: 1)),
            syncStatus: 'ok',
            people: 1,
            failures: failures,
          ),
          notices: const <Map<String, dynamic>>[],
        ),
      )));
      await tester.pumpAndSettle();
      expect(find.textContaining(text), findsOneWidget);
      expect(find.textContaining('Li riceve 1 persona.'), findsOneWidget);
    }
  });

  testWidgets('senza risposta dal server la sezione non compare', (tester) async {
    await tester.pumpWidget(wrap(AdminHealthSection(
      loader: () async => (
        health: null,
        notices: const <Map<String, dynamic>>[],
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Stato di Remind'), findsNothing);
  });
}
