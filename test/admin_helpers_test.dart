import 'package:flutter_test/flutter_test.dart';
import 'package:remind/screens/admin_padlet_sync_screen.dart';
import 'package:remind/widgets/member_picker.dart';

void main() {
  test('ricerca di una persona: ordine, maiuscole e accenti non contano', () {
    const member = {'first_name': 'Niccolò', 'last_name': 'D’Angelo'};
    expect(memberListName(member), 'D’Angelo Niccolò');
    expect(memberFullName(member), 'Niccolò D’Angelo');
    expect(memberMatches(member, 'nicc d\'ang'), isTrue);
    expect(memberMatches(member, 'ANGELO niccolo'), isTrue);
    expect(memberMatches(member, ''), isTrue);
    expect(memberMatches(member, 'rossi'), isFalse);
  });

  test('programmi letti in passato: uno per nome, senza planimetria', () {
    final rows = [
      {
        'document_name': 'Infrasettimanale_dicembre.pdf',
        'processed_at': '2026-12-21T10:00:00Z',
      },
      {
        'document_name': 'Infrasettimanale_novembre.pdf',
        'processed_at': '2026-11-10T10:00:00Z',
        'status': 'error',
      },
      {
        'document_name': 'Infrasettimanale_novembre.pdf',
        'processed_at': '2026-12-07T10:00:00Z',
        'status': 'imported',
      },
      {
        'document_name': 'Planimetria_parcheggi.pdf',
        'processed_at': '2026-12-24T10:00:00Z',
      },
    ];
    final older = olderPrograms(rows, ['Infrasettimanale dicembre']);
    expect(older, hasLength(1));
    expect(older.single['status'], 'imported');
    expect(
      readableDocumentName('Programma_TP__e_Scuola_Ottobre_.pdf'),
      'Programma TP e Scuola Ottobre',
    );
  });
}
