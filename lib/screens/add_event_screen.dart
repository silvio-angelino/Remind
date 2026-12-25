import 'package:flutter/material.dart';

import '../models/personal_event.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/month_calendar.dart';

bool _isDarkTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _errorSurfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFF382A30) : const Color(0xFFFCEFF2);

Color _errorTextColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFFE5B8C0) : const Color(0xFF8D3D4C);

Color _errorIconColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFFD98B9A) : const Color(0xFFB75364);

const _months = [
  'gennaio',
  'febbraio',
  'marzo',
  'aprile',
  'maggio',
  'giugno',
  'luglio',
  'agosto',
  'settembre',
  'ottobre',
  'novembre',
  'dicembre',
];

String _dateText(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

/// "Mai" è il valore salvato; a schermo si legge "Non si ripete".
String _repetitionLabel(String repetition) =>
    repetition == 'Mai' ? 'Non si ripete' : repetition;

// ==========================================================
// NUOVO IMPEGNO
//
// Stessa intestazione delle altre pagine. Sotto: nome e nota, poi
// giorno e ripetizione come righe (si toccano per cambiarli) e il
// pulsante per salvare.
// ==========================================================

class AddEventScreen extends StatefulWidget {
  final DateTime initialDate;

  const AddEventScreen({super.key, required this.initialDate});

  @override
  State<AddEventScreen> createState() => _AddEventScreenState();
}

class _AddEventScreenState extends State<AddEventScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _note = TextEditingController();

  late DateTime _date = widget.initialDate;
  String _repetition = 'Mai';
  bool _nameError = false;
  bool _saving = false;
  String? _error;

  static const _repeatOptions = [
    'Mai',
    'Ogni giorno',
    'Ogni settimana',
    'Ogni 2 settimane',
    'Ogni mese',
    'Ogni anno',
  ];

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    closeKeyboard();
    final result = await pickDateFromCalendar(
      context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (result == null || !mounted) {
      return;
    }
    setState(() => _date = result);
  }

  Future<void> _pickRepetition() async {
    closeKeyboard();
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: cardSurfaceColor(context),
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) =>
          _RepetitionSheet(options: _repeatOptions, selected: _repetition),
    );
    if (choice == null || !mounted) {
      return;
    }
    setState(() => _repetition = choice);
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    closeKeyboard();

    final name = _name.text.trim();
    setState(() {
      _nameError = name.isEmpty;
      _error = null;
    });
    if (_nameError) {
      return;
    }

    setState(() => _saving = true);

    try {
      final note = _note.text.trim();
      await AppScope.of(context).addPersonalEvent(
        PersonalEvent(
          // L'id vero viene creato da Supabase.
          id: '',
          name: name,
          assignment: note.isEmpty ? null : note,
          date: _date,
          repetition: _repetition,
        ),
      );
      if (!mounted) {
        return;
      }
      // Se nel frattempo si è tornati indietro, non si chiude altro.
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _error = friendlyErrorMessage(
          error,
          fallback: 'Non è stato possibile salvare l’impegno. Riprova.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return HeaderPage(
      title: 'Nuovo impegno',
      subtitle: 'Lo vedi solo tu.',
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22,
          24,
          22,
          30 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FieldLabel('Nome dell’impegno'),
            TextField(
              controller: _name,
              enabled: !_saving,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              onChanged: (_) {
                if (_nameError || _error != null) {
                  setState(() {
                    _nameError = false;
                    _error = null;
                  });
                }
              },
              decoration: darkFieldDecoration(
                hint: 'Es. Visita dal dentista',
                error: _nameError,
              ),
            ),
            if (_nameError) ...[
              const SizedBox(height: 7),
              Text(
                'Inserisci un nome per l’impegno.',
                style: TextStyle(
                  fontSize: 13,
                  color: destructiveColorOf(context),
                ),
              ),
            ],
            const SizedBox(height: 18),
            const FieldLabel('Nota'),
            TextField(
              controller: _note,
              enabled: !_saving,
              textCapitalization: TextCapitalization.sentences,
              decoration: darkFieldDecoration(hint: 'Facoltativa'),
            ),
            const SizedBox(height: 24),
            GroupedSection(
              dividerIndent: GroupedRow.iconIndent,
              children: [
                GroupedRow(
                  icon: Icons.calendar_today_outlined,
                  title: 'Giorno',
                  value: _dateText(_date),
                  onTap: _saving ? null : _pickDate,
                  showChevron: true,
                ),
                GroupedRow(
                  icon: Icons.repeat_rounded,
                  title: 'Ripetizione',
                  value: _repetitionLabel(_repetition),
                  onTap: _saving ? null : _pickRepetition,
                  showChevron: true,
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: _errorSurfaceColor(context),
                  borderRadius: BorderRadius.circular(kCardRadius),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 19,
                      color: _errorIconColor(context),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: _errorTextColor(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 28),
            PrimaryButton(
              text: 'Salva impegno',
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

/// Le ripetizioni possibili, con la spunta su quella scelta.
class _RepetitionSheet extends StatelessWidget {
  final List<String> options;
  final String selected;

  const _RepetitionSheet({required this.options, required this.selected});

  @override
  Widget build(BuildContext context) {
    final accent = accentColorOf(context);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                'Ripetizione',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: primaryTextColorOf(context),
                ),
              ),
            ),
            const SizedBox(height: 8),
            GroupedSection(
              children: [
                for (final option in options)
                  Semantics(
                    selected: option == selected,
                    child: GroupedRow(
                      title: _repetitionLabel(option),
                      showChevron: false,
                      trailing: option == selected
                          ? Icon(Icons.check_rounded, size: 22, color: accent)
                          : null,
                      onTap: () => Navigator.of(context).pop(option),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
