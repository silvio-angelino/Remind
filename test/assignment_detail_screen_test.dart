import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remind/app.dart';
import 'package:remind/models/assignment.dart';
import 'package:remind/screens/assignment_detail_screen.dart';
import 'package:remind/state/app_state.dart';

class _FakeAppState extends AppState {
  @override
  Future<void> loadMyAssignments({bool silent = false}) async {}
}

DateTime _day(int offset) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + offset);
}

Future<void> _open(WidgetTester tester, Assignment assignment) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final state = _FakeAppState()..assignments.add(assignment);
  await tester.pumpWidget(
    AppScope(
      notifier: state,
      child: MaterialApp(
        theme: RemindApp.darkTheme(),
        home: AssignmentDetailScreen(assignmentId: assignment.id),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('un incarico da svolgere chiede la risposta', (tester) async {
    await _open(
      tester,
      Assignment(
        id: 'a',
        type: 'Lettura della Bibbia',
        date: _day(4),
        time: '19:20',
        durationMinutes: 4,
      ),
    );
    expect(find.text('Conferma'), findsOneWidget);
    expect(find.text('Non posso'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('testimonianza pubblica: il luogo una volta sola', (
    tester,
  ) async {
    await _open(
      tester,
      Assignment(
        id: 'a',
        type: 'Testimonianza pubblica',
        title: 'Con Anna Russo · Espositori: 1-2',
        location: 'Mercato',
        date: _day(4),
        time: '10:00',
        durationMinutes: 120,
      ),
    );
    expect(find.textContaining('Mercato'), findsOneWidget);
    expect(find.textContaining('Anna'), findsOneWidget);
    expect(find.textContaining('12:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un incarico passato non chiede più niente', (tester) async {
    await _open(
      tester,
      Assignment(
        id: 'a',
        type: 'Lettura della Bibbia',
        date: _day(-4),
        time: '19:20',
        durationMinutes: 4,
      ),
    );
    expect(find.text('Conferma'), findsNothing);
    expect(find.text('Non posso'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le pulizie non chiedono conferma', (tester) async {
    await _open(
      tester,
      Assignment(
        id: 'a',
        type: 'Pulizia Sala del Regno - Gruppo 3',
        date: _day(2),
        endDate: _day(8),
        time: '',
        durationMinutes: 0,
      ),
    );
    expect(find.text('Conferma'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
