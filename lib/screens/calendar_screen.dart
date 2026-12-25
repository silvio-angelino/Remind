import 'package:flutter/material.dart';

import '../models/assignment.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../widgets/common.dart';
import '../widgets/month_calendar.dart';
import '../widgets/remind_icon.dart';

import 'add_event_screen.dart';
import 'assignment_detail_screen.dart';
import 'home_screen.dart' show confirmPersonalEventDeletion;

bool _isDarkTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _pageBackground(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor;

Color _surfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.surface : const Color(0xFFFFFFFF);

Color _primaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? Colors.white : const Color(0xFF241F27);

Color _secondaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF726B76);

Color _accentColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;

Color _borderColor(BuildContext context, {double darkAlpha = 0.10}) =>
    _isDarkTheme(context)
    ? Colors.white.withValues(alpha: darkAlpha)
    : const Color(0xFFD9CFDE);

const String _font = 'Roboto';

const List<String> _monthsLower = [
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

const List<String> _weekdaysLong = [
  'Lunedì',
  'Martedì',
  'Mercoledì',
  'Giovedì',
  'Venerdì',
  'Sabato',
  'Domenica',
];

/// A che punto è la risposta, come nell'elenco della Home. Per un
/// incarico passato conta solo la risposta data.
String? _sheetStatus(Assignment assignment) {
  if (!assignment.requiresConfirmation ||
      assignment.isOver && assignment.status == AssignmentStatus.pending) {
    return null;
  }
  return switch (assignment.status) {
    AssignmentStatus.pending => 'Da confermare',
    AssignmentStatus.confirmed => 'Disponibilità confermata',
    AssignmentStatus.unavailable => 'Non disponibile',
  };
}

/// "19:00 · Piazza del Comune": il luogo solo se non è la Sala del Regno.
String? _timeAndPlace(Assignment assignment) {
  final parts = <String>[
    if (assignment.timeRange.isNotEmpty) assignment.timeRange,
    if (assignment.placeBesideTime case final String place) place,
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// Vero se l'incarico occupa quel giorno: per gli incarichi su più
/// giorni (es. la settimana delle pulizie) conta ogni giorno del periodo.
bool _coversDay(Assignment assignment, DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  final start = DateTime(
    assignment.date.year,
    assignment.date.month,
    assignment.date.day,
  );
  final end = DateTime(
    assignment.effectiveEndDate.year,
    assignment.effectiveEndDate.month,
    assignment.effectiveEndDate.day,
  );
  return !day.isBefore(start) && !day.isAfter(end);
}

bool _sameDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  late DateTime _visibleMonth;

  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();

    final today = DateTime(now.year, now.month, now.day);

    _selectedDate = today;

    _visibleMonth = DateTime(today.year, today.month, 1);
  }

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _visibleMonth.year == now.year && _visibleMonth.month == now.month;
  }

  void _goToToday() {
    final now = DateTime.now();
    setState(() {
      _visibleMonth = DateTime(now.year, now.month, 1);
      _selectedDate = DateTime(now.year, now.month, now.day);
    });
  }

  void _moveMonth(int delta) {
    setState(() {
      _visibleMonth = DateTime(
        _visibleMonth.year,
        _visibleMonth.month + delta,
        1,
      );
    });
  }

  void _openDay(DateTime date) {
    setState(() {
      _selectedDate = date;
    });

    final state = AppScope.of(context);

    // Come nella Home: prima gli incarichi di quel giorno, poi i servizi
    // di tutta la settimana.
    final covering = state.assignments
        .where((assignment) => _coversDay(assignment, date))
        .toList();
    final assignments = [
      ...covering.where((assignment) => !assignment.isMultiDay),
      ...covering.where((assignment) => assignment.isMultiDay),
    ];

    final events = state.personalEventsForDay(date);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _surfaceColor(context),
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (bottomContext) {
        return SafeArea(
          top: false,
          // Con molti impegni, o con i caratteri grandi, scorre.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_weekdaysLong[date.weekday - 1]} '
                  '${date.day} '
                  '${_monthsLower[date.month - 1]}',
                  style: TextStyle(
                    fontFamily: _font,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: _primaryTextColor(bottomContext),
                  ),
                ),
                const SizedBox(height: 18),
                if (assignments.isEmpty && events.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        state.assignmentsMissing
                            ? 'Incarichi non caricati.'
                            : 'Nessun impegno per questo giorno.',
                        style: TextStyle(
                          fontFamily: _font,
                          fontSize: 14,
                          color: _secondaryTextColor(bottomContext),
                        ),
                      ),
                    ),
                  ),
                for (final assignment in assignments)
                  InkWell(
                    borderRadius: BorderRadius.circular(15),
                    onTap: () {
                      Navigator.pop(bottomContext);

                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AssignmentDetailScreen(
                            assignmentId: assignment.id,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: _borderColor(bottomContext, darkAlpha: 0.10),
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                HeadingText(
                                  assignment.displayTitle,
                                  style: TextStyle(
                                    fontFamily: _font,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: _primaryTextColor(bottomContext),
                                  ),
                                ),
                                if (assignment.displaySubtitle ??
                                        assignment.meetingLabel
                                    case final String subtitle) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    subtitle,
                                    style: TextStyle(
                                      fontFamily: _font,
                                      fontSize: 13,
                                      color: _secondaryTextColor(bottomContext),
                                    ),
                                  ),
                                ],
                                if (_timeAndPlace(assignment) != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    _timeAndPlace(assignment)!,
                                    style: TextStyle(
                                      fontFamily: _font,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: _accentColor(bottomContext),
                                    ),
                                  ),
                                ],
                                if (_sheetStatus(assignment)
                                    case final String status) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    status,
                                    style: TextStyle(
                                      fontFamily: _font,
                                      fontSize: 13,
                                      color: _secondaryTextColor(bottomContext),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 22,
                            color: tertiaryTextColorOf(bottomContext),
                          ),
                        ],
                      ),
                    ),
                  ),
                for (final event in events)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _borderColor(bottomContext, darkAlpha: 0.10),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                event.name,
                                style: TextStyle(
                                  fontFamily: _font,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: _primaryTextColor(bottomContext),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Impegno personale',
                                style: TextStyle(
                                  fontFamily: _font,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _accentColor(bottomContext),
                                ),
                              ),
                              if (event.assignment?.trim().isNotEmpty ==
                                  true) ...[
                                const SizedBox(height: 4),
                                Text(
                                  event.assignment!.trim(),
                                  style: TextStyle(
                                    fontFamily: _font,
                                    fontSize: 13,
                                    color: _secondaryTextColor(bottomContext),
                                  ),
                                ),
                              ],
                              if (event.repetition.trim() != 'Mai') ...[
                                const SizedBox(height: 4),
                                Text(
                                  event.repetition,
                                  style: TextStyle(
                                    fontFamily: _font,
                                    fontSize: 13,
                                    color: _secondaryTextColor(bottomContext),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Elimina impegno personale',
                          onPressed: () async {
                            final removed = await confirmPersonalEventDeletion(
                              context,
                              event,
                            );
                            if (removed && bottomContext.mounted) {
                              Navigator.pop(bottomContext);
                            }
                          },
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: destructiveColorOf(bottomContext),
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.pop(bottomContext);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AddEventScreen(initialDate: date),
                        ),
                      );
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: _accentColor(bottomContext),

                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text(
                      'Nuovo impegno',
                      style: TextStyle(
                        fontFamily: _font,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);

    final monthStart = _visibleMonth;
    final monthEnd = DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0);
    final monthAssignments = state.assignments.where((assignment) {
      // Conta anche gli incarichi su più giorni che toccano il mese.
      return !assignment.effectiveEndDate.isBefore(monthStart) &&
          !assignment.date.isAfter(monthEnd);
    }).length;

    final monthPersonalEvents = state.personalEventsForMonth(_visibleMonth);

    final monthPersonal = monthPersonalEvents.length;

    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: Theme.of(context).textTheme.apply(fontFamily: _font),
      ),
      child: Scaffold(
        backgroundColor: _pageBackground(context),
        body: Stack(
          children: [
            PullStretchFill(controller: _scrollController),
            SingleChildScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.only(
                bottom: 30 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _CalendarHeader(
                        showToday: !_isCurrentMonth,
                        onToday: _goToToday,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(
                                10,
                                12,
                                10,
                                14,
                              ),
                              decoration: cardDecoration(context),
                              child: MonthCalendar(
                                month: _visibleMonth,
                                selectedDate: _selectedDate,
                                hasMarker: (date) =>
                                    state.assignments.any(
                                      (assignment) =>
                                          _coversDay(assignment, date),
                                    ) ||
                                    monthPersonalEvents.any(
                                      (event) => _sameDay(event.date, date),
                                    ),
                                onSelect: _openDay,
                                onMoveMonth: _moveMonth,
                              ),
                            ),
                            const SizedBox(height: 18),
                            _AddCommitmentButton(
                              onTap: () async {
                                // Il giorno cerchiato nel calendario.
                                final now = DateTime.now();
                                final day =
                                    _selectedDate ??
                                    DateTime(now.year, now.month, now.day);

                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AddEventScreen(initialDate: day),
                                  ),
                                );

                                if (!context.mounted) {
                                  return;
                                }

                                await AppScope.of(
                                  context,
                                ).loadPersonalEvents(silent: true);

                                if (context.mounted) {
                                  setState(() {});
                                }
                              },
                            ),
                            const SizedBox(height: 30),
                            GroupedSection(
                              title: 'Riepilogo del mese',
                              children: [
                                GroupedRow(
                                  title: 'Incarichi in congregazione',
                                  value:
                                      monthAssignments == 0 &&
                                          state.assignmentsMissing
                                      ? '—'
                                      : '$monthAssignments',
                                ),
                                GroupedRow(
                                  title: 'Impegni personali',
                                  value: '$monthPersonal',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================================
// AGGIUNGI IMPEGNO
// ==========================================================

class _AddCommitmentButton extends StatelessWidget {
  final VoidCallback onTap;

  const _AddCommitmentButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GroupedSection(
      children: [
        GroupedRow(
          icon: Icons.add_rounded,
          title: 'Aggiungi impegno',
          onTap: onTap,
        ),
      ],
    );
  }
}

// ==========================================================
// RIEPILOGO
// ==========================================================

// ==========================================================
// ICONA CALENDARIO

// ==========================================================
// INTESTAZIONE CALENDARIO (stessa forma della pagina Profilo)
// ==========================================================

class _CalendarHeader extends StatelessWidget {
  final bool showToday;
  final VoidCallback onToday;

  const _CalendarHeader({required this.showToday, required this.onToday});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: double.infinity,
          color: AppColors.purple,
          padding: const EdgeInsets.fromLTRB(22, 18, 16, 18),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Center(child: RemindIcon(size: 24)),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Calendario',
                  style: TextStyle(
                    fontFamily: _font,
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.35,
                  ),
                ),
              ),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: showToday ? 1 : 0,
                child: IgnorePointer(
                  ignoring: !showToday,
                  child: TextButton(
                    onPressed: onToday,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 34),
                    ),
                    child: const Text(
                      'Oggi',
                      style: TextStyle(
                        fontFamily: _font,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
