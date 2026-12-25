import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remind/app.dart';
import 'package:remind/models/assignment.dart';
import 'package:remind/screens/tutorial_screen.dart';
import 'package:remind/services/push_notification_service.dart';
import 'package:remind/state/app_state.dart';

/// Stato di prova: niente Supabase.
class _FakeAppState extends AppState {
  @override
  Future<void> loadPersonalEvents({bool silent = false}) async {}

  @override
  Future<void> loadMyAssignments({bool silent = false}) async {}
}

/// Un telefono che riesce ad accendere gli avvisi solo al secondo tocco.
class _SlowPhoneState extends _FakeAppState {
  var attempts = 0;

  @override
  Future<PushUpdateResult> enableReminders() async {
    attempts++;
    if (attempts == 1) {
      return PushUpdateResult.failed;
    }
    notify1Day = true;
    notifyChanges = true;
    return PushUpdateResult.updated;
  }

  @override
  Future<void> markGuideSeen() async {}

  @override
  Future<void> markRemindersOffered() async {}
}

/// Il font di prova di Flutter ha glifi quadrati che generano falsi
/// overflow: usiamo il Roboto dell'app.
Future<void> _loadFonts() async {
  final loader = FontLoader('Roboto');
  var found = false;
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    final file = File('assets/fonts/Roboto-$weight.ttf');
    if (file.existsSync()) {
      final bytes = file.readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
      found = true;
    }
  }
  if (found) {
    await loader.load();
  }
}

Future<void> _wait(WidgetTester tester, int milliseconds) async {
  for (var elapsed = 0; elapsed < milliseconds; elapsed += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('il tutorial si muove solo toccando «Continua»', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      AppScope(
        notifier: _FakeAppState()..name = 'Mario',
        child: MaterialApp(
          theme: RemindApp.darkTheme(),
          home: const TutorialScreen(),
        ),
      ),
    );

    // Tutti i punti da illuminare si trovano, in ogni passo: la
    // finestra non resta mai senza luce.
    final notFound = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message != null && message.startsWith('Tutorial:')) {
        notFound.add(message);
      }
    };
    try {
      // Passo 1: il prossimo incarico. Resta fermo finché non si tocca.
      await _wait(tester, 2000);
      expect(notFound, isEmpty);
      expect(find.text('Il tuo prossimo incarico'), findsOneWidget);

      await _wait(tester, 8000);
      expect(find.text('Il tuo prossimo incarico'), findsOneWidget);
      expect(find.text('Gli incarichi in arrivo'), findsNothing);

      // Passo 2: la telecamera scende sugli incarichi in arrivo.
      await tester.tap(find.text('Continua'));
      await _wait(tester, 1200);
      expect(find.text('Gli incarichi in arrivo'), findsOneWidget);

      // Passo 3: i due tasti.
      await tester.tap(find.text('Continua'));
      await _wait(tester, 1200);
      expect(find.text('Ci sarai?'), findsOneWidget);

      // Passo 4: il tocco su «Non posso» e poi la finestra.
      await tester.tap(find.text('Continua'));
      await _wait(tester, 2600);
      expect(find.textContaining('Se tocchi'), findsOneWidget);
      expect(find.text('Ci sarai?'), findsNothing);
      expect(find.text('Non sono disponibile'), findsOneWidget);

      // Passo 5: il calendario, intero, senza puntare un giorno.
      await tester.tap(find.text('Continua'));
      await _wait(tester, 4500);
      expect(find.text('Il tuo calendario'), findsOneWidget);

      // Si torna indietro con uno swipe verso destra...
      await tester.drag(find.text('Il tuo calendario'), const Offset(200, 0));
      await _wait(tester, 1500);
      expect(find.textContaining('Se tocchi'), findsOneWidget);

      // ...oppure con il tasto «Indietro».
      await tester.tap(find.text('Indietro'));
      await _wait(tester, 1200);
      expect(find.text('Ci sarai?'), findsOneWidget);
    } finally {
      debugPrint = originalDebugPrint;
    }

    expect(notFound, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('se gli avvisi non si accendono, si riprova dalla guida', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final state = _SlowPhoneState()..name = 'Mario';
    await tester.pumpWidget(
      AppScope(
        notifier: state,
        child: MaterialApp(
          theme: RemindApp.darkTheme(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const TutorialScreen(replay: true),
                ),
              ),
              child: const Text('apri'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('apri'));
    await _wait(tester, 1500);
    for (var step = 0; step < 5; step++) {
      await tester.tap(find.text('Continua'));
      await _wait(tester, 1500);
    }
    expect(find.text('I promemoria'), findsOneWidget);

    await tester.tap(find.text('Attiva gli avvisi'));
    await _wait(tester, 800);
    expect(
      find.textContaining('Non è stato possibile attivare gli avvisi.'),
      findsOneWidget,
    );
    expect(find.text('I promemoria'), findsOneWidget);

    await tester.tap(find.text('Riprova'));
    await _wait(tester, 1500);
    expect(state.attempts, 2);
    expect(state.notify1Day, isTrue);
    expect(find.text('apri'), findsOneWidget);
    expect(find.text('I promemoria'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('nel tutorial il prossimo impegno è sempre quello da confermare', () {
    // Due settimane intere, a ore diverse: anche di mercoledì gli
    // incarichi già confermati restano nel passato.
    for (var offset = 0; offset < 14; offset++) {
      for (final hour in [0, 9, 20, 23]) {
        final now = DateTime(2026, 12, 14 + offset, hour, 30);
        final today = DateTime(now.year, now.month, now.day);
        final demo = tutorialDemoAssignments(now);

        final next = demo.firstWhere((a) => a.id == 'demo-1');
        expect(next.status, AssignmentStatus.pending);
        expect(next.date.weekday, DateTime.wednesday);
        expect(next.date.isAfter(today), isTrue);

        for (final other in demo.where((a) => a.id != 'demo-1')) {
          final day = DateTime(
            other.date.year,
            other.date.month,
            other.date.day,
          );
          expect(
            day.isBefore(today) || day.isAfter(next.date),
            isTrue,
            reason: '${other.id} il $day, oggi $today',
          );
        }
      }
    }
  });
}
