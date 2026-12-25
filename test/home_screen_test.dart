import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remind/models/assignment.dart';
import 'package:remind/models/personal_event.dart';
import 'package:remind/screens/home_screen.dart';
import 'package:remind/screens/shell_screen.dart';
import 'package:remind/services/push_notification_service.dart';
import 'package:remind/state/app_state.dart';
import 'package:remind/utils/date_labels.dart';

/// Stato di prova: niente Supabase, solo dati in memoria.
class _FakeAppState extends AppState {
  @override
  Future<void> loadPersonalEvents({bool silent = false}) async {}

  @override
  Future<void> loadMyAssignments({bool silent = false}) async {}
}

/// Chi ha appena consentito le notifiche dalle impostazioni del telefono.
class _BackFromSettingsState extends _FakeAppState {
  PushUpdateResult? result;

  @override
  Future<bool> loadCurrentUserData() async => true;

  @override
  Future<PushUpdateResult?> enableBlockedReminder() async => result;
}

DateTime _day(int offset) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + offset);
}

_FakeAppState _stateWithData() {
  final state = _FakeAppState()
    ..name = 'Mario'
    ..congregation = 'Prova';

  state.assignments.addAll([
    Assignment(
      id: 'a1',
      type: 'Microfoni',
      date: _day(1),
      time: '19:00',
      durationMinutes: 0,
      location: 'Sala del Regno',
    ),
    for (var i = 0; i < 7; i++)
      Assignment(
        id: 'b$i',
        type: i.isEven ? 'Lettura della Bibbia' : 'Pulizia',
        date: _day(3 + i * 5),
        time: '19:00',
        durationMinutes: 4,
      ),
  ]);

  state.personalEvents.add(
    PersonalEvent(
      id: 'p1',
      name: 'Visita dal dentista',
      date: _day(4),
      repetition: 'Mai',
    ),
  );

  return state;
}

Future<void> _pumpHome(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    AppScope(
      notifier: state,
      child: MaterialApp(
        theme: ThemeData(brightness: Brightness.dark, useMaterial3: true),
        home: const HomeScreen(),
      ),
    ),
  );
  await tester.pump();
}

/// Il font di prova di Flutter ("Ahem") ha glifi quadrati molto più larghi
/// di un font reale e genera falsi overflow. Se disponibile carichiamo
/// Segoe UI (Windows) così le misure sono realistiche.
Future<void> _loadRealFont() async {
  final file = File(r'C:\Windows\Fonts\segoeui.ttf');
  if (!file.existsSync()) {
    return;
  }
  final bytes = file.readAsBytesSync();
  final loader = FontLoader('Roboto')
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  setUpAll(_loadRealFont);

  testWidgets('Home mostra saluto e conto alla rovescia', (tester) async {
    await _pumpHome(tester, _stateWithData());

    expect(find.text(greetingFor(DateTime.now())), findsOneWidget);
    expect(find.text('Mario'), findsOneWidget);
    expect(find.text('Domani'), findsOneWidget);
  });

  testWidgets('nell’elenco il servizio della settimana viene dopo', (
    tester,
  ) async {
    final state = _FakeAppState()..name = 'Mario';
    state.assignments.addAll([
      Assignment(
        id: 'm',
        type: 'Lettura della Bibbia',
        date: _day(1),
        time: '19:20',
        durationMinutes: 4,
      ),
      Assignment(
        id: 'u',
        type: 'Usciere',
        title: 'Auditorium',
        date: _day(10),
        endDate: _day(16),
        time: '',
        durationMinutes: 0,
      ),
      Assignment(
        id: 'p',
        type: 'Presidente',
        date: _day(10),
        time: '19:15',
        durationMinutes: 0,
      ),
    ]);
    await _pumpHome(tester, state);
    await tester.scrollUntilVisible(find.textContaining('Usciere'), 200);
    expect(
      tester.getTopLeft(find.textContaining('Presidente').first).dy,
      lessThan(tester.getTopLeft(find.textContaining('Usciere').first).dy),
    );
  });

  testWidgets('Tutti gli impegni: ricerca e filtri', (tester) async {
    await _pumpHome(tester, _stateWithData());

    await tester.scrollUntilVisible(find.text('Visualizza tutti'), 200);
    await tester.tap(find.text('Visualizza tutti'));
    await tester.pumpAndSettle();

    expect(find.text('Tutti gli impegni'), findsOneWidget);
    expect(find.textContaining('Incarichi'), findsOneWidget);
    expect(find.textContaining('Personali'), findsOneWidget);

    // Filtro "Personali": resta solo l'impegno personale.
    await tester.tap(find.textContaining('Personali'));
    await tester.pumpAndSettle();
    expect(find.textContaining('dentista'), findsOneWidget);
    expect(find.textContaining('Pulizia'), findsNothing);

    // Ricerca senza risultati e ripristino.
    await tester.enterText(find.byType(TextField), 'nessunacorrispondenza');
    await tester.pumpAndSettle();
    expect(find.text('Nessun risultato'), findsOneWidget);

    await tester.tap(find.text('Mostra tutto'));
    await tester.pumpAndSettle();
    expect(find.text('Nessun risultato'), findsNothing);
    expect(find.textContaining('Pulizia'), findsWidgets);

    // Ricerca per parola chiave.
    await tester.enterText(find.byType(TextField), 'pulizia');
    await tester.pumpAndSettle();
    expect(find.textContaining('Pulizia'), findsWidgets);
    expect(find.textContaining('Lettura'), findsNothing);
  });
  testWidgets('impegno personale: nota, ripetizione e giorno libero',
      (tester) async {
    final state = _FakeAppState()
      ..name = 'Mario'
      ..congregation = 'Prova';
    state.personalEvents.add(
      PersonalEvent(
        id: 'p1',
        name: 'Corso di inglese',
        assignment: 'Portare il libro',
        date: _day(3),
        repetition: 'Ogni settimana',
      ),
    );
    state.assignments.add(
      Assignment(
        id: 'a1',
        type: 'Microfoni',
        date: _day(10),
        time: '19:00',
        durationMinutes: 0,
      ),
    );

    await _pumpHome(tester, state);

    expect(find.text('Portare il libro'), findsWidgets);
    expect(find.text('Si ripete ogni settimana'), findsWidgets);
    expect(find.text('Nessun incarico quel giorno'), findsWidgets);
  });

  testWidgets('impegno personale nello stesso giorno di un incarico',
      (tester) async {
    final state = _FakeAppState()
      ..name = 'Mario'
      ..congregation = 'Prova';
    state.personalEvents.add(
      PersonalEvent(
        id: 'p1',
        name: 'Visita dal dentista',
        date: _day(1),
        repetition: 'Mai',
      ),
    );
    state.assignments.add(
      Assignment(
        id: 'a1',
        type: 'Microfoni',
        date: _day(1),
        time: '19:00',
        durationMinutes: 0,
      ),
    );

    await _pumpHome(tester, state);
    await tester.drag(find.byType(PageView).first, const Offset(-300, 0));
    await tester.pumpAndSettle();

    expect(find.text('Non si ripete'), findsWidgets);
    expect(find.text('Domani hai anche: Microfonista alle 19:00'), findsWidgets);
  });

  testWidgets('consentite le notifiche, al ritorno l’avviso è acceso', (
    tester,
  ) async {
    final state = _BackFromSettingsState()..name = 'Mario';
    await tester.pumpWidget(
      AppScope(
        notifier: state,
        child: const MaterialApp(home: ShellScreen()),
      ),
    );
    await tester.pump();

    Future<void> leaveAndReturn() async {
      for (final step in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(step);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    // Tornato senza consentirle: nessun messaggio.
    await leaveAndReturn();
    expect(find.textContaining('Avvisi attivati'), findsNothing);

    // Consentite, ma la rete non risponde: va detto.
    state.result = PushUpdateResult.failed;
    await leaveAndReturn();
    expect(
      find.textContaining('Non è stato possibile aggiornare l’avviso'),
      findsOneWidget,
    );

    state.result = PushUpdateResult.updated;
    await leaveAndReturn();
    expect(find.textContaining('Avvisi attivati'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
