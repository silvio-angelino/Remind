
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Mostra una sola volta la conferma di approvazione dell'account.
///
/// La notifica viene recuperata da Supabase e contrassegnata
/// come letta, così non viene riproposta agli accessi successivi.
///
/// Non modifica le preferenze delle notifiche degli incarichi
/// e non richiede autorizzazioni alle notifiche push.
Future<bool> showAccountApprovalNotice(
  BuildContext context,
) async {
  final response = await Supabase.instance.client.rpc(
    'remind_consume_account_approval_notice_v2',
  );

  if (!context.mounted) {
    return false;
  }

  if (response == null || response is! Map) {
    return false;
  }

  final notice = Map<String, dynamic>.from(response);

  final title =
      notice['title']?.toString() ?? 'Account approvato';

  final body = notice['body']?.toString() ??
      'Il tuo account è stato approvato. '
      'Ora puoi utilizzare Remind.';

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        title: Row(
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              color: Colors.green,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(title),
            ),
          ],
        ),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Continua'),
          ),
        ],
      );
    },
  );

  return true;
}
