import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/assignment.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import 'common.dart';
import 'unavailable_dialog.dart';

// ==========================================================
// LA RISPOSTA A UN INCARICO
//
// I pulsanti «Conferma» e «Non posso» (o «Modifica disponibilità»,
// quando si è già risposto): gli stessi nella Home e nel dettaglio.
// Mentre si salva non si può toccare di nuovo, e l'esito si vede
// sempre: la risposta aggiornata oppure perché non è riuscita.
// ==========================================================

enum _Answer { confirm, unavailable, reset }

class AssignmentAnswerButtons extends StatefulWidget {
  final Assignment assignment;

  const AssignmentAnswerButtons({super.key, required this.assignment});

  @override
  State<AssignmentAnswerButtons> createState() =>
      _AssignmentAnswerButtonsState();
}

class _AssignmentAnswerButtonsState extends State<AssignmentAnswerButtons> {
  bool _saving = false;

  /// La nota di un «Non posso» non salvato: riprovando non va riscritta.
  String? _unsavedNote;

  Assignment get _assignment => widget.assignment;

  Future<void> _answer(_Answer answer) async {
    if (_saving) {
      return;
    }
    final state = AppScope.of(context);
    // Il messaggio va mostrato anche se nel frattempo si cambia pagina.
    final messenger = ScaffoldMessenger.of(context);
    final id = _assignment.id;

    String? note;
    if (answer == _Answer.unavailable) {
      note = await UnavailableDialog.ask(
        context,
        note: _unsavedNote ?? _assignment.note,
      );
      if (note == null || !mounted) {
        return;
      }
    }

    HapticFeedback.mediumImpact();
    setState(() {
      _saving = true;
    });

    final (status, done) = switch (answer) {
      _Answer.confirm => (AssignmentStatus.confirmed, 'Incarico confermato.'),
      _Answer.unavailable => (
        AssignmentStatus.unavailable,
        'Disponibilità aggiornata.',
      ),
      _Answer.reset => (
        AssignmentStatus.pending,
        'La risposta è tornata su “Da confermare”.',
      ),
    };

    String message;
    try {
      await state.updateAssignmentStatus(id, status, note: note);
      message = done;
      _unsavedNote = null;
    } catch (error) {
      _unsavedNote = note;
      message = friendlyErrorMessage(
        error,
        fallback: 'Non è stato possibile salvare la risposta. Riprova.',
      );
    }

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

    if (mounted) {
      setState(() {
        _saving = false;
      });
    }
  }

  Future<void> _change() async {
    final answer = await showModalBottomSheet<_Answer>(
      context: context,
      backgroundColor: cardSurfaceColor(context),
      showDragHandle: true,
      // Con i caratteri grandi o su un telefono piccolo il foglio può
      // essere più alto di metà schermo.
      isScrollControlled: true,
      builder: (sheetContext) => _AnswerSheet(current: _assignment.status),
    );
    if (answer == null || !mounted) {
      return;
    }
    await _answer(answer);
  }

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(kCardRadius),
    );

    Widget spinner(Color color) => SizedBox(
      width: 17,
      height: 17,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );

    if (_assignment.status != AssignmentStatus.pending) {
      final accent = accentColorOf(context);
      return SizedBox(
        width: double.infinity,
        height: 52,
        child: OutlinedButton.icon(
          onPressed: _saving ? null : _change,
          style: OutlinedButton.styleFrom(
            foregroundColor: accent,
            backgroundColor: cardSurfaceColor(context),
            side: BorderSide.none,
            shape: shape,
          ),
          icon: _saving ? spinner(accent) : const Icon(Icons.tune_rounded),
          label: const _ButtonLabel('Modifica disponibilità', strong: true),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: _saving ? null : () => _answer(_Answer.confirm),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.buttonPurple,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.buttonPurple.withValues(
                  alpha: 0.6,
                ),
                disabledForegroundColor: Colors.white,
                shape: shape,
              ),
              icon: _saving
                  ? spinner(Colors.white)
                  : const Icon(Icons.check_rounded),
              label: const _ButtonLabel('Conferma', strong: true),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SizedBox(
            height: 52,
            child: OutlinedButton.icon(
              onPressed: _saving ? null : () => _answer(_Answer.unavailable),
              style: OutlinedButton.styleFrom(
                foregroundColor: primaryTextColorOf(context),
                backgroundColor: cardSurfaceColor(context),
                side: BorderSide.none,
                shape: shape,
              ),
              icon: const Icon(Icons.close_rounded),
              label: const _ButtonLabel('Non posso'),
            ),
          ),
        ),
      ],
    );
  }
}

/// Con i caratteri grandi il testo si stringe invece di andare a capo.
class _ButtonLabel extends StatelessWidget {
  final String text;
  final bool strong;

  const _ButtonLabel(this.text, {this.strong = false});

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        style: strong ? const TextStyle(fontWeight: FontWeight.w700) : null,
      ),
    );
  }
}

/// Le tre risposte possibili, con un segno su quella attuale.
class _AnswerSheet extends StatelessWidget {
  final AssignmentStatus current;

  const _AnswerSheet({required this.current});

  @override
  Widget build(BuildContext context) {
    void choose(_Answer answer) => Navigator.pop(context, answer);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Modifica disponibilità',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: primaryTextColorOf(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Scegli la risposta da associare a questo incarico.',
              style: TextStyle(
                fontSize: 13.5,
                height: 1.35,
                color: secondaryTextColorOf(context),
              ),
            ),
            const SizedBox(height: 10),
            _AnswerRow(
              selected: current == AssignmentStatus.confirmed,
              icon: Icons.check_rounded,
              iconColor: AppColors.confirmed,
              title: 'Sono disponibile',
              onTap: () => choose(_Answer.confirm),
            ),
            _AnswerRow(
              selected: current == AssignmentStatus.unavailable,
              icon: Icons.close_rounded,
              iconColor: AppColors.unavailable,
              title: 'Non sono disponibile',
              onTap: () => choose(_Answer.unavailable),
            ),
            _AnswerRow(
              selected: current == AssignmentStatus.pending,
              icon: Icons.schedule_rounded,
              iconColor: accentColorOf(context),
              title: 'Torna a “Da confermare”',
              onTap: () => choose(_Answer.reset),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerRow extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final Color iconColor;
  final String title;
  final VoidCallback onTap;

  const _AnswerRow({
    required this.selected,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Pressable(
        highlight: true,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Icon(icon, color: iconColor, size: 23),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: primaryTextColorOf(context),
                  ),
                ),
              ),
              if (selected)
                Icon(
                  Icons.check_rounded,
                  color: accentColorOf(context),
                  size: 22,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
