import 'package:flutter/material.dart';

import '../services/push_notification_service.dart';
import '../state/app_state.dart';
import 'common.dart';

// ==========================================================
// PROMEMORIA
//
// Accendere e spegnere gli avvisi dal Profilo, dalla guida iniziale o
// dalla proposta al primo accesso: le spiegazioni sono sempre le stesse.
// ==========================================================

/// Perché un avviso non si è potuto accendere o spegnere (null: è andato
/// tutto bene).
String? reminderProblem(PushUpdateResult result) => switch (result) {
  PushUpdateResult.updated => null,
  PushUpdateResult.unsupported =>
    'Gli avvisi arrivano sull’app installata sul telefono.',
  PushUpdateResult.permissionDenied =>
    'Per ricevere gli avvisi, consenti le notifiche di Remind nelle impostazioni del telefono.',
  PushUpdateResult.failed =>
    'Non è stato possibile aggiornare l’avviso. Controlla la connessione e riprova; se succede ancora, segnala il problema.',
};

/// Il messaggio in basso per un avviso non riuscito; se è il telefono a
/// bloccare le notifiche, porta alla pagina giusta delle impostazioni.
void showReminderProblem(
  ScaffoldMessengerState messenger,
  AppState state,
  PushUpdateResult result,
) {
  final message = reminderProblem(result);
  if (message == null) {
    return;
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        // Con un pulsante resterebbe lì finché non lo si tocca.
        persist: false,
        duration: const Duration(seconds: 8),
        action: result == PushUpdateResult.permissionDenied
            ? SnackBarAction(
                label: 'Impostazioni',
                onPressed: state.openNotificationSettings,
              )
            : null,
      ),
    );
}

/// La proposta che compare una volta sola, al primo accesso su un
/// telefono nuovo, dove gli avvisi sono ancora spenti.
Future<void> showReminderOffer(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: cardSurfaceColor(context),
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const _ReminderOffer(),
  );
}

class _ReminderOffer extends StatefulWidget {
  const _ReminderOffer();

  @override
  State<_ReminderOffer> createState() => _ReminderOfferState();
}

class _ReminderOfferState extends State<_ReminderOffer> {
  bool _working = false;
  PushUpdateResult? _problem;

  Future<void> _enable() async {
    final state = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    if (_problem == PushUpdateResult.permissionDenied) {
      navigator.pop();
      await state.openNotificationSettings();
      return;
    }

    setState(() {
      _working = true;
      _problem = null;
    });

    final result = await state.enableReminders();
    if (result == PushUpdateResult.failed) {
      state.offerRemindersNextTime();
    }

    if (!mounted) {
      // Il foglio è stato chiuso con il dito: l'esito si dice in basso.
      showReminderProblem(messenger, state, result);
      return;
    }

    if (result == PushUpdateResult.updated) {
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Avvisi attivati. Puoi cambiarli nel Profilo.'),
        ),
      );
      return;
    }

    setState(() {
      _working = false;
      _problem = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final problem = _problem == null ? null : reminderProblem(_problem!);

    return PopScope(
      canPop: !_working,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Vuoi un avviso prima degli incarichi?',
                style: TextStyle(
                  fontSize: 21,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.25,
                  color: primaryTextColorOf(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Remind te lo ricorda il giorno prima, al mattino, e ti avvisa quando ne hai uno nuovo.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: secondaryTextColorOf(context),
                ),
              ),
              if (problem != null) ...[
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    problem,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                      color: destructiveColorOf(context),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              PrimaryButton(
                text: switch (_problem) {
                  null => 'Attiva gli avvisi',
                  PushUpdateResult.permissionDenied => 'Apri le impostazioni',
                  _ => 'Riprova',
                },
                loading: _working,
                onPressed: _enable,
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: _working ? null : () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  foregroundColor: accentColorOf(context),
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text(
                  'Non ora',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
