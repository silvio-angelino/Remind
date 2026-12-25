import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import 'common.dart';

/// Finestra "Non sono disponibile": la stessa nella Home, nel
/// dettaglio dell'incarico e nell'anteprima del tutorial.
class UnavailableDialog extends StatefulWidget {
  /// La nota lasciata la volta prima, se c'è.
  final String? note;

  const UnavailableDialog({super.key, this.note});

  /// Mostra la finestra e restituisce la nota (anche vuota) se si
  /// conferma, null se si annulla.
  static Future<String?> ask(BuildContext context, {String? note}) =>
      showDialog<String>(
        context: context,
        builder: (_) => UnavailableDialog(note: note),
      );

  @override
  State<UnavailableDialog> createState() => _UnavailableDialogState();
}

class _UnavailableDialogState extends State<UnavailableDialog> {
  late final TextEditingController _note = TextEditingController(
    text: widget.note ?? '',
  );

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = accentColorOf(context);
    final secondary = secondaryTextColorOf(context);

    return AlertDialog(
      // Con la tastiera aperta o i caratteri grandi il testo scorre e i
      // due pulsanti restano sempre raggiungibili.
      scrollable: true,
      backgroundColor: cardSurfaceColor(context),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(30, 26, 30, 0),
      contentPadding: const EdgeInsets.fromLTRB(30, 22, 30, 0),
      actionsPadding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
      title: Text(
        'Non sono disponibile',
        style: TextStyle(
          color: primaryTextColorOf(context),
          fontSize: 24,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Il responsabile verrà informato e potrà '
            'organizzare una sostituzione.',
            style: TextStyle(color: secondary, fontSize: 16, height: 1.45),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _note,
            minLines: 3,
            maxLines: 4,
            // Una nota breve: basta e avanza.
            inputFormatters: [LengthLimitingTextInputFormatter(1000)],
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(color: primaryTextColorOf(context)),
            decoration: InputDecoration(
              hintText: 'Nota facoltativa',
              hintStyle: TextStyle(
                color: secondary.withValues(alpha: 0.72),
                fontSize: 16,
              ),
              filled: true,
              fillColor: dark
                  ? const Color(0xFF1D1D1D)
                  : const Color(0xFFF9F7FA),
              contentPadding: const EdgeInsets.all(20),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(
                  color: dark
                      ? Colors.white.withValues(alpha: 0.14)
                      : const Color(0xFFD9CFDE),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(color: accent, width: 1.4),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(
            foregroundColor: accent,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          child: const Text('Annulla', style: TextStyle(fontSize: 16)),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _note.text.trim()),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.buttonPurple,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(kCardRadius),
            ),
          ),
          child: const Text('Conferma', style: TextStyle(fontSize: 16)),
        ),
      ],
    );
  }
}
