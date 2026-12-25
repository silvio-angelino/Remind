import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../models/assignment.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../utils/date_labels.dart';
import '../widgets/assignment_answer.dart';
import '../widgets/role_subtitle.dart';
import '../widgets/common.dart';
import '../widgets/month_calendar.dart';

bool _isDarkTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;
Color _pageBackground(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor;
Color _surfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.surface : Colors.white;

Color _primaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? Colors.white : const Color(0xFF241F27);
Color _secondaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF6E6872);
Color _accentColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;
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
const _weekdays = [
  'Lunedì',
  'Martedì',
  'Mercoledì',
  'Giovedì',
  'Venerdì',
  'Sabato',
  'Domenica',
];
String _fullDate(DateTime date) {
  return '${_weekdays[date.weekday - 1]} '
      '${date.day} '
      '${_months[date.month - 1]} '
      '${date.year}';
}

String _periodLabel(Assignment assignment) {
  final end = assignment.endDate;
  if (end == null ||
      (assignment.date.year == end.year &&
          assignment.date.month == end.month &&
          assignment.date.day == end.day)) {
    return _fullDate(assignment.date);
  }
  // "Dal 21 al 27 dicembre 2026", "Dall’8 al 14 dicembre 2026",
  // "Dal 28 dicembre al 3 gennaio 2027".
  final from = fromDayLabel(assignment.date.day);
  final capitalizedFrom = from[0].toUpperCase() + from.substring(1);
  if (assignment.date.year == end.year && assignment.date.month == end.month) {
    return '$capitalizedFrom ${toDayLabel(end.day)} '
        '${_months[end.month - 1]} ${end.year}';
  }
  return '$capitalizedFrom ${_months[assignment.date.month - 1]} '
      '${toDayLabel(end.day)} ${_months[end.month - 1]} ${end.year}';
}

class AssignmentDetailScreen extends StatefulWidget {
  final String assignmentId;
  const AssignmentDetailScreen({super.key, required this.assignmentId});
  @override
  State<AssignmentDetailScreen> createState() => _AssignmentDetailScreenState();
}

class _AssignmentDetailScreenState extends State<AssignmentDetailScreen> {
  bool _working = false;
  Future<void> _changeAssignmentDate(Assignment assignment) async {
    if (_working) {
      return;
    }

    final newDate = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: _surfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _SwapDateSheet(assignment: assignment),
    );

    if (!mounted || newDate == null) {
      return;
    }

    setState(() {
      _working = true;
    });

    try {
      final state = AppScope.of(context);
      await state.updateAssignmentDate(assignment.id, newDate);

      if (!mounted) {
        return;
      }

      final moved = state.assignmentById(assignment.id) ?? assignment;
      _success(
        assignment.isMultiDay
            ? 'Fatto: ora l’incarico è nella ${_inlineWeek(moved.date)}.'
            : 'Fatto: ora l’incarico è ${_inlineDate(moved.date)}.',
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      _error(error);
    } finally {
      if (mounted) {
        setState(() {
          _working = false;
        });
      }
    }
  }

  void _success(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _error(Object error) {
    showFriendlyErrorSnackBar(
      context,
      error,
      fallback: 'Non è stato possibile completare l’operazione. Riprova.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final assignment = state.assignmentById(widget.assignmentId);
    if (assignment == null) {
      return HeaderPage(
        backgroundColor: _pageBackground(context),
        title: 'Dettaglio incarico',
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Questo incarico non è più disponibile.',
              style: TextStyle(color: _secondaryTextColor(context)),
            ),
          ),
        ),
      );
    }
    final showAdvanceBanner =
        assignment.status == AssignmentStatus.pending &&
        daysUntil(assignment.date, DateTime.now()) > 7;
    return Scaffold(
      backgroundColor: _pageBackground(context),

      body: HeaderSafeArea(
        child: HeaderScrollView(
          header: PageHeader(
            title: 'Dettaglio incarico',
            onBack: () => Navigator.of(context).pop(),
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _WhenHeader(assignment: assignment),
                      const SizedBox(height: 14),
                      HeadingText(
                        assignment.displayTitle,
                        style: const TextStyle(
                          fontSize: 25,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      if (assignment.displaySubtitle
                          case final String subtitle) ...[
                        const SizedBox(height: 7),
                        RoleSubtitle(assignment: assignment, text: subtitle),
                      ],
                      const SizedBox(height: 22),
                      // Quando e dove, poi che cosa preparare e con chi:
                      // ogni riga compare solo se ha qualcosa da dire.
                      for (final (index, row) in _detailRows(
                        assignment,
                      ).indexed) ...[
                        if (index > 0) const SizedBox(height: 17),
                        row,
                      ],
                      if (_otherCommitments(context, assignment)
                          case final others?) ...[
                        const SizedBox(height: 17),
                        _DetailRow(
                          icon: Icons.event_note_outlined,
                          label: others.label,
                          value: others.value,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (!assignment.requiresConfirmation)
                  const _CleaningInformationCard()
                else ...[
                  // Un incarico passato conserva la risposta data, ma non
                  // si può più rispondere né spostarlo.
                  if (!assignment.isOver ||
                      assignment.status != AssignmentStatus.pending)
                    _AvailabilityCard(assignment: assignment),
                  if (!assignment.isOver) ...[
                    const SizedBox(height: 20),
                    AssignmentAnswerButtons(assignment: assignment),
                    if (showAdvanceBanner) ...[
                      const SizedBox(height: 10),
                      const FootnoteText(
                        'Puoi confermare già da ora: potrai cambiare la risposta in seguito.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: 24),
                    Center(
                      child: TextButton.icon(
                        onPressed: _working
                            ? null
                            : () => _changeAssignmentDate(assignment),
                        style: TextButton.styleFrom(
                          foregroundColor: _secondaryTextColor(context),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                        label: const Text(
                          'Hai scambiato questo incarico?',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "sabato 5 dicembre", da usare dentro una frase.
String _inlineDate(DateTime date) {
  return '${_weekdays[date.weekday - 1].toLowerCase()} '
      '${date.day} ${_months[date.month - 1]}';
}

/// "settimana del 21 dicembre", da usare dentro una frase: come nella
/// scheda dell'incarico, la settimana si chiama con il suo primo giorno.
String _inlineWeek(DateTime start) =>
    'settimana ${ofDayLabel(start.day)} ${_months[start.month - 1]}';

/// Pannello per spostare un incarico scambiato: una frase che dice
/// cosa fare, la data attuale, il calendario e un solo pulsante che
/// dice esattamente cosa succederà. I servizi di tutta la settimana
/// (usciere, microfoni, audio e video) si spostano di settimana.
class _SwapDateSheet extends StatefulWidget {
  final Assignment assignment;

  const _SwapDateSheet({required this.assignment});

  @override
  State<_SwapDateSheet> createState() => _SwapDateSheetState();
}

class _SwapDateSheetState extends State<_SwapDateSheet> {
  late final DateTime _current = DateTime(
    widget.assignment.date.year,
    widget.assignment.date.month,
    widget.assignment.date.day,
  );

  late DateTime _selected = _current;

  bool get _week => widget.assignment.isMultiDay;

  /// Il primo giorno dell'incarico spostato: per i servizi della
  /// settimana è sempre il lunedì, qualunque giorno si tocchi.
  DateTime get _newStart => widget.assignment.startFor(_selected);

  bool get _changed => _newStart != _current;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstDate = _current.isBefore(today) ? _current : today;
    final lastDate = DateTime(math.max(_current.year, today.year + 2), 12, 31);
    final accent = _accentColor(context);
    final movedFrom = widget.assignment.movedFrom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hai scambiato l’incarico?',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: _primaryTextColor(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _week
                  ? 'Tocca un giorno della settimana in cui lo svolgerai: Home, Calendario e promemoria si aggiornano da soli.'
                  : 'Tocca il giorno in cui lo svolgerai: Home, Calendario e promemoria si aggiornano da soli.',
              style: TextStyle(
                fontSize: 15,
                height: 1.4,
                color: _secondaryTextColor(context),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(Icons.event_outlined, size: 18, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _week
                        ? 'Ora è la ${_inlineWeek(_current)}'
                        : 'Ora è ${_inlineDate(_current)}',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: _primaryTextColor(context),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            MonthCalendarPicker(
              initialDate: _current,
              firstDate: firstDate,
              lastDate: lastDate,
              onChanged: (date) {
                setState(() {
                  _selected = DateTime(date.year, date.month, date.day);
                });
              },
            ),
            const SizedBox(height: 14),
            IgnorePointer(
              ignoring: !_changed,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 160),
                opacity: _changed ? 1 : 0.45,
                child: PrimaryButton(
                  text: !_changed
                      ? (_week
                            ? 'Scegli la nuova settimana'
                            : 'Scegli il nuovo giorno')
                      : _week
                      ? 'Sposta alla ${_inlineWeek(_newStart)}'
                      : 'Sposta a ${_inlineDate(_selected)}',
                  onPressed: () => Navigator.of(context).pop(_selected),
                ),
              ),
            ),
            // Lo scambio è saltato, o era uno sbaglio: torna al giorno
            // scritto nel programma.
            if (movedFrom != null) ...[
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(movedFrom),
                  style: TextButton.styleFrom(foregroundColor: accent),
                  child: Text(
                    _week
                        ? 'Rimetti alla ${_inlineWeek(movedFrom)}'
                        : 'Rimetti a ${_inlineDate(movedFrom)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(foregroundColor: accent),
                child: const Text(
                  'Annulla',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// In alto nella scheda: quando (oggi, domani, tra 3 giorni, in
/// corso per le pulizie), al posto di un'etichetta generica.
class _WhenHeader extends StatelessWidget {
  final Assignment assignment;

  const _WhenHeader({required this.assignment});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(
      assignment.date.year,
      assignment.date.month,
      assignment.date.day,
    );
    final end = assignment.endDate;
    final last = end == null ? start : DateTime(end.year, end.month, end.day);
    final ongoing =
        last.isAfter(start) && !today.isBefore(start) && !today.isAfter(last);

    return Text(
      ongoing ? 'In corso' : relativeDayLabel(assignment.date, now),
      style: TextStyle(
        color: _accentColor(context),
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _AvailabilityCard extends StatelessWidget {
  final Assignment assignment;
  const _AvailabilityCard({required this.assignment});
  @override
  Widget build(BuildContext context) {
    late final String statusText;
    late final Color statusColor;
    late final IconData statusIcon;
    switch (assignment.status) {
      case AssignmentStatus.pending:
        statusText = 'Da confermare';
        statusColor = _accentColor(context);
        statusIcon = Icons.schedule_rounded;
        break;
      case AssignmentStatus.confirmed:
        statusText = 'Disponibilità confermata';
        statusColor = _isDarkTheme(context)
            ? AppColors.confirmed
            : AppColors.purple;
        statusIcon = Icons.check_circle_outline_rounded;
        break;
      case AssignmentStatus.unavailable:
        statusText = 'Non disponibile';
        statusColor = _isDarkTheme(context)
            ? const Color(0xFFA6A6AC)
            : const Color(0xFF5B5560);
        statusIcon = Icons.cancel_outlined;
        break;
    }
    final hasNote =
        assignment.note != null && assignment.note!.trim().isNotEmpty;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Disponibilità',
            style: TextStyle(fontSize: 13, color: _secondaryTextColor(context)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(statusIcon, size: 20, color: statusColor),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 16,
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (assignment.status == AssignmentStatus.unavailable && hasNote) ...[
            const SizedBox(height: 14),
            Text(
              assignment.note!.trim(),
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: _secondaryTextColor(context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CleaningInformationCard extends StatelessWidget {
  const _CleaningInformationCard();
  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.cleaning_services_outlined, color: _accentColor(context)),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Conferma non richiesta',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 5),
                Text(
                  'Questo impegno riguarda l’intero gruppo di servizio. '
                  'Resta visibile per tutta la settimana indicata.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: _secondaryTextColor(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Le righe del dettaglio: quando, dove, che cosa preparare, con chi.
List<Widget> _detailRows(Assignment assignment) {
  final time = _timeValue(assignment);
  // Per la testimonianza pubblica il luogo è già sotto il titolo.
  final place = assignment.isPublicWitnessing
      ? null
      : assignment.meaningfulLocation;
  return [
    _DetailRow(
      icon: Icons.calendar_today_outlined,
      label: assignment.endDate == null ? 'Data' : 'Periodo',
      value: _periodLabel(assignment),
    ),
    if (assignment.isWeeklyDuty)
      const _DetailRow(
        icon: Icons.event_repeat_outlined,
        label: 'Quando',
        value: 'A ogni adunanza della settimana',
      ),
    if (time != null)
      _DetailRow(
        icon: Icons.schedule_outlined,
        label: time.contains('–') ? 'Orario' : 'Inizio',
        value: time,
      ),
    if (assignment.showsDuration)
      _DetailRow(
        icon: Icons.timer_outlined,
        label: 'Durata',
        value: '${assignment.durationMinutes} min',
      ),
    if (place != null)
      _DetailRow(
        icon: assignment.isOnline
            ? Icons.videocam_outlined
            : Icons.location_on_outlined,
        label: assignment.isOnline ? 'Collegamento' : 'Luogo',
        value: place,
      ),
    if (assignment.talkTheme case final String theme)
      _DetailRow(
        icon: Icons.mic_none_rounded,
        label: 'Discorso pubblico',
        value: '«$theme»',
      ),
    if (assignment.speaker case final String speaker)
      _DetailRow(
        icon: Icons.person_outline_rounded,
        label: 'Oratore',
        value: speaker,
      ),
    if (assignment.companions case final String companions)
      _DetailRow(
        icon: Icons.people_alt_outlined,
        label: 'Insieme a',
        value: companions,
      ),
    if (assignment.expositors case final String expositors)
      _DetailRow(
        icon: Icons.storefront_outlined,
        label: 'Espositori',
        value: expositors,
      ),
    // L'assistente delle parti in coppia è già nel riquadro del ruolo.
    // Nemmeno chi avvia Zoom nel servizio di campo: è sotto il titolo.
    if (!assignment.isAssistant &&
        !assignment.hasPartnerRole &&
        assignment.kind != AssignmentKind.fieldService &&
        (assignment.assistantName?.trim().isNotEmpty ?? false))
      _DetailRow(
        icon: Icons.people_outline_rounded,
        label: 'Assistente',
        value: assignment.assistantName!.trim(),
      ),
  ];
}

/// Ora di inizio; per i turni (testimonianza pubblica) dalle... alle...
String? _timeValue(Assignment assignment) {
  final time = assignment.timeRange;
  return time.isEmpty ? null : time;
}

/// Gli altri impegni degli stessi giorni, con l'etichetta giusta.
({String label, String value})? _otherCommitments(
  BuildContext context,
  Assignment assignment,
) {
  final others = AppScope.of(context).otherCommitmentsFor(assignment);
  if (others.isEmpty) {
    return null;
  }
  final end = assignment.endDate;
  final week =
      end != null &&
      (end.year != assignment.date.year ||
          end.month != assignment.date.month ||
          end.day != assignment.date.day);
  return (
    label: week ? 'La stessa settimana' : 'Lo stesso giorno',
    value: others.join(', '),
  );
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: SizedBox(
              width: 26,
              child: Icon(icon, size: 22, color: _accentColor(context)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    color: _secondaryTextColor(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: FontWeight.w500,
                    color: _primaryTextColor(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
