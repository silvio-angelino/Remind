import 'package:flutter_test/flutter_test.dart';
import 'package:remind/models/assignment.dart';
import 'package:remind/models/unavailability_period.dart';

void main() {
  group('Incarichi — regole Remind', () {
    test('solo le pulizie non richiedono conferma', () {
      final cleaning = Assignment.fromRpc({
        'id': 'clean-1',
        'assignment_type': 'Pulizie Sala del Regno',
        'title': 'Gruppo 2',
        'assignment_date': '2026-10-05',
        'assignment_end_date': '2026-10-11',
        'start_time': '10:00:00',
      });
      expect(cleaning.isCleaning, isTrue);
      expect(cleaning.requiresConfirmation, isFalse);
      expect(cleaning.cleaningGroup, 'Gruppo 2');
      expect(cleaning.effectiveEndDate, DateTime(2026, 10, 11));

      final witnessing = Assignment.fromRpc({
        'id': 'tp-1',
        'assignment_type': 'Testimonianza pubblica',
        'assignment_date': '2026-10-08',
        'start_time': '09:00:00',
      });
      expect(witnessing.isPublicWitnessing, isTrue);
      expect(witnessing.requiresConfirmation, isTrue);
      expect(witnessing.time, '09:00');

      final microphone = Assignment.fromRpc({
        'id': 'mic-1',
        'assignment_type': 'Microfonista',
        'assignment_date': '2026-10-05',
        'assignment_end_date': '2026-10-11',
        'start_time': '19:15:00',
        'my_role': 'assistant',
      });
      expect(microphone.requiresConfirmation, isTrue);
      expect(microphone.isAssistant, isTrue);
      expect(microphone.roleLabel, 'ASSISTENTE');
    });
  });

  group('Indisponibilità — date inclusive', () {
    final period = UnavailabilityPeriod(
      id: 'absence',
      startDate: DateTime(2026, 10, 5),
      endDate: DateTime(2026, 10, 11),
    );

    test('include il primo e l’ultimo giorno', () {
      expect(period.contains(DateTime(2026, 10, 5)), isTrue);
      expect(period.contains(DateTime(2026, 10, 11)), isTrue);
      expect(period.contains(DateTime(2026, 10, 12)), isFalse);
    });

    test('intervallo di una settimana non è un singolo giorno', () {
      expect(period.isSingleDay, isFalse);
    });
  });
}
