import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remind/models/assignment.dart';
import 'package:remind/screens/calendar_screen.dart';
import 'package:remind/state/app_state.dart';

class _FakeAppState extends AppState {
  @override
  Future<void> loadPersonalEvents({bool silent = false}) async {}
  @override
  Future<void> loadMyAssignments({bool silent = false}) async {}
}

/// Il font di prova "Ahem" è molto più largo di un font reale:
/// se disponibile usiamo Segoe UI per avere misure realistiche.
Future<void> _loadRealFont() async {
  final file = File(r'C:\Windows\Fonts\segoeui.ttf');
  if (!file.existsSync()) {
    return;
  }
  final bytes = file.readAsBytesSync();
  for (final family in ['Roboto', 'Segoe UI']) {
    await (FontLoader(family)
          ..addFont(Future.value(ByteData.view(bytes.buffer))))
        .load();
  }
}

void main() {
  setUpAll(_loadRealFont);

  testWidgets(
    'un incarico di più giorni compare in ogni giorno del periodo',
    (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final state = _FakeAppState();
      state.assignments.add(
        Assignment(
          id: 'c1',
          type: 'Pulizia Sala del Regno',
          title: 'Gruppo 2',
          date: DateTime(now.year, now.month, 2),
          endDate: DateTime(now.year, now.month, 8),
          time: '',
          durationMinutes: 0,
        ),
      );

      await tester.pumpWidget(
        AppScope(
          notifier: state,
          child: const MaterialApp(home: CalendarScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Giorno in mezzo al periodo (non il primo).
      await tester.tap(find.text('5').first);
      await tester.pumpAndSettle();

      // Nel foglio del giorno il titolo è lo stesso della Home.
      expect(find.textContaining('Pulizie Sala del'), findsOneWidget);
      expect(
        find.text('Nuovo impegno'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'nel foglio del giorno i servizi della settimana vengono dopo',
    (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();

      final now = DateTime.now();
      final state = _FakeAppState();
      state.assignments.addAll([
        Assignment(
          id: 'u1',
          type: 'Usciere',
          title: 'Auditorium',
          date: DateTime(now.year, now.month, 2),
          endDate: DateTime(now.year, now.month, 8),
          time: '',
          durationMinutes: 0,
        ),
        Assignment(
          id: 't1',
          type: 'Testimonianza pubblica',
          title: 'Con Anna Russo',
          location: 'Mercato',
          date: DateTime(now.year, now.month, 5),
          time: '10:00',
          durationMinutes: 120,
        ),
      ]);

      await tester.pumpWidget(
        AppScope(
          notifier: state,
          child: const MaterialApp(home: CalendarScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Chi usa un lettore di schermo può aprire il giorno.
      final day = find.bySemanticsLabel(RegExp(r' 5 .*con impegni'));
      expect(
        tester.getSemantics(day),
        isSemantics(hasTapAction: true, isButton: true),
      );
      await tester.tap(day);
      await tester.pumpAndSettle();

      final shift = find.textContaining('Testimonianza');
      final week = find.textContaining('Usciere');
      expect(shift, findsOneWidget);
      expect(week, findsOneWidget);
      expect(
        tester.getTopLeft(shift).dy,
        lessThan(tester.getTopLeft(week).dy),
      );
      expect(
        find.textContaining('10:00\u00A0–\u2060\u00A012:00'),
        findsOneWidget,
      );
      semantics.dispose();
    },
  );
}
