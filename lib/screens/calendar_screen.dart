import 'package:flutter/material.dart';

import '../models/assignment.dart';
import '../models/personal_event.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';

import 'add_event_screen.dart';
import 'assignment_detail_screen.dart';

bool _isDarkTheme(
  BuildContext context,
) =>
    Theme.of(context).brightness ==
    Brightness.dark;

Color _pageBackground(
  BuildContext context,
) =>
    Theme.of(context)
        .scaffoldBackgroundColor;

Color _surfaceColor(
  BuildContext context,
) =>
    _isDarkTheme(context)
        ? AppColors.surface
        : const Color(
            0xFFFFFFFF,
          );

Color _iconSurfaceColor(
  BuildContext context,
) =>
    _isDarkTheme(context)
        ? AppColors.iconSurface
        : const Color(
            0xFFF0EAF3,
          );

Color _primaryTextColor(
  BuildContext context,
) =>
    _isDarkTheme(context)
        ? Colors.white
        : const Color(
            0xFF241F27,
          );

Color _secondaryTextColor(
  BuildContext context,
) =>
    _isDarkTheme(context)
        ? AppColors.textSecondary
        : const Color(
            0xFF726B76,
          );

Color _accentColor(
  BuildContext context,
) =>
    _isDarkTheme(context)
        ? AppColors.lightPurple
        : AppColors.purple;

Color _borderColor(
  BuildContext context, {
  double darkAlpha = 0.10,
}) =>
    _isDarkTheme(context)
        ? Colors.white.withValues(
            alpha: darkAlpha,
          )
        : const Color(
            0xFFD9CFDE,
          );

const String _font =
    'Segoe UI';

const List<String> _months = [
  'Gennaio',
  'Febbraio',
  'Marzo',
  'Aprile',
  'Maggio',
  'Giugno',
  'Luglio',
  'Agosto',
  'Settembre',
  'Ottobre',
  'Novembre',
  'Dicembre',
];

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

const List<String> _weekdays = [
  'L',
  'M',
  'M',
  'G',
  'V',
  'S',
  'D',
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

bool _sameDay(
  DateTime a,
  DateTime b,
) {
  return a.year ==
          b.year &&
      a.month ==
          b.month &&
      a.day ==
          b.day;
}

class CalendarScreen
    extends StatefulWidget {
  const CalendarScreen({
    super.key,
  });

  @override
  State<CalendarScreen>
      createState() =>
          _CalendarScreenState();
}

class _CalendarScreenState
    extends State<CalendarScreen> {
  late DateTime _visibleMonth;

  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();

    final now =
        DateTime.now();

    final today =
        DateTime(
      now.year,
      now.month,
      now.day,
    );

    _selectedDate =
        today;

    _visibleMonth =
        DateTime(
      today.year,
      today.month,
      1,
    );
  }

  void _moveMonth(
    int delta,
  ) {
    setState(
      () {
        _visibleMonth =
            DateTime(
          _visibleMonth.year,
          _visibleMonth.month +
              delta,
          1,
        );
      },
    );
  }

  void _handleMonthSwipe(
    DragEndDetails details,
  ) {
    final velocity =
        details.primaryVelocity ??
            0;

    if (velocity < -150) {
      _moveMonth(
        1,
      );
    } else if (velocity >
        150) {
      _moveMonth(
        -1,
      );
    }
  }

  void _openDay(
    DateTime date,
  ) {
    setState(
      () {
        _selectedDate =
            date;
      },
    );

    final state =
        AppScope.of(
      context,
    );

    final assignments =
        state.assignments.where(
      (
        assignment,
      ) {
        return _sameDay(
          assignment.date,
          date,
        );
      },
    ).toList();

    final events =
        state.personalEventsForDay(
      date,
    );

    showModalBottomSheet<void>(
      context:
          context,
      backgroundColor:
          _surfaceColor(
        context,
      ),
      showDragHandle:
          true,
      isScrollControlled:
          true,
      builder:
          (
        bottomContext,
      ) {
        return SafeArea(
          child: Padding(
            padding:
                const EdgeInsets
                    .fromLTRB(
              22,
              4,
              22,
              24,
            ),
            child: Column(
              mainAxisSize:
                  MainAxisSize.min,
              crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
              children: [
                Text(
                  '${_weekdaysLong[date.weekday - 1]} '
                  '${date.day} '
                  '${_monthsLower[date.month - 1]}',
                  style:
                      TextStyle(
                    fontFamily:
                        _font,
                    fontSize:
                        22,
                    fontWeight:
                        FontWeight
                            .w700,
                    color:
                        _primaryTextColor(
                      bottomContext,
                    ),
                  ),
                ),
                const SizedBox(
                  height:
                      18,
                ),
                if (assignments
                        .isEmpty &&
                    events
                        .isEmpty)
                  Padding(
                    padding:
                        const EdgeInsets
                            .symmetric(
                      vertical:
                          24,
                    ),
                    child:
                        Center(
                      child:
                          Text(
                        'Nessun impegno per questo giorno.',
                        style:
                            TextStyle(
                          fontFamily:
                              _font,
                          fontSize:
                              14,
                          color:
                              _secondaryTextColor(
                            bottomContext,
                          ),
                        ),
                      ),
                    ),
                  ),
                for (final assignment
                    in assignments)
                  InkWell(
                    borderRadius:
                        BorderRadius
                            .circular(
                      15,
                    ),
                    onTap:
                        () {
                      Navigator.pop(
                        bottomContext,
                      );

                      Navigator.of(
                        context,
                      ).push(
                        MaterialPageRoute(
                          builder:
                              (_) =>
                                  AssignmentDetailScreen(
                            assignmentId:
                                assignment.id,
                          ),
                        ),
                      );
                    },
                    child:
                        Container(
                      width:
                          double
                              .infinity,
                      padding:
                          const EdgeInsets
                              .symmetric(
                        vertical:
                            14,
                      ),
                      decoration:
                          BoxDecoration(
                        border:
                            Border(
                          bottom:
                              BorderSide(
                            color:
                                _borderColor(
                              bottomContext,
                              darkAlpha:
                                  0.10,
                            ),
                          ),
                        ),
                      ),
                      child:
                          Row(
                        children: [
                          Expanded(
                            child:
                                Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment
                                      .start,
                              children: [
                                Text(
                                  assignment
                                      .type,
                                  style:
                                      TextStyle(
                                    fontFamily:
                                        _font,
                                    fontSize:
                                        16,
                                    fontWeight:
                                        FontWeight
                                            .w600,
                                    color:
                                        _primaryTextColor(
                                      bottomContext,
                                    ),
                                  ),
                                ),
                                if (assignment
                                            .title !=
                                        null &&
                                    assignment
                                        .title!
                                        .isNotEmpty) ...[
                                  const SizedBox(
                                    height:
                                        4,
                                  ),
                                  Text(
                                    assignment
                                        .title!,
                                    style:
                                        TextStyle(
                                      fontFamily:
                                          _font,
                                      fontSize:
                                          13,
                                      color:
                                          _secondaryTextColor(
                                        bottomContext,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Text(
                            '›',
                            style:
                                TextStyle(
                              fontFamily:
                                  _font,
                              fontSize:
                                  26,
                              color:
                                  _secondaryTextColor(
                                bottomContext,
                              ).withValues(
                                alpha:
                                    0.78,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                for (final event
                    in events)
                  Container(
                    width:
                        double
                            .infinity,
                    padding:
                        const EdgeInsets
                            .symmetric(
                      vertical:
                          14,
                    ),
                    decoration:
                        BoxDecoration(
                      border:
                          Border(
                        bottom:
                            BorderSide(
                          color:
                              _borderColor(
                            bottomContext,
                            darkAlpha:
                                0.10,
                          ),
                        ),
                      ),
                    ),
                    child:
                        Column(
                      crossAxisAlignment:
                          CrossAxisAlignment
                              .start,
                      children: [
                        Text(
                          event.name,
                          style:
                              TextStyle(
                            fontFamily:
                                _font,
                            fontSize:
                                16,
                            fontWeight:
                                FontWeight
                                    .w600,
                            color:
                                _primaryTextColor(
                              bottomContext,
                            ),
                          ),
                        ),
                        if (event
                                .assignment
                                ?.trim()
                                .isNotEmpty ==
                            true) ...[
                          const SizedBox(
                            height:
                                4,
                          ),
                          Text(
                            event.assignment!,
                            style:
                                TextStyle(
                              fontFamily:
                                  _font,
                              fontSize:
                                  13,
                              color:
                                  _secondaryTextColor(
                                bottomContext,
                              ),
                            ),
                          ),
                        ],
                        if (event
                                .repetition
                                .trim() !=
                            'Mai') ...[
                          const SizedBox(
                            height:
                                4,
                          ),
                          Text(
                            event.repetition,
                            style:
                                TextStyle(
                              fontFamily:
                                  _font,
                              fontSize:
                                  11.5,
                              color:
                                  _accentColor(
                                bottomContext,
                              ),
                            ),
                          ),
                        ],
                      ],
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
  Widget build(
    BuildContext context,
  ) {
    final state =
        AppScope.of(
      context,
    );

    final monthAssignments =
        state.assignments.where(
      (
        assignment,
      ) {
        return assignment
                    .date.year ==
                _visibleMonth
                    .year &&
            assignment
                    .date.month ==
                _visibleMonth
                    .month;
      },
    ).length;

    final monthPersonalEvents =
        state.personalEventsForMonth(
      _visibleMonth,
    );

    final monthPersonal =
        monthPersonalEvents.length;

    return Theme(
      data:
          Theme.of(
        context,
      ).copyWith(
        textTheme:
            Theme.of(
          context,
        ).textTheme.apply(
                  fontFamily:
                      _font,
                ),
      ),
      child:
          Scaffold(
        backgroundColor:
            _pageBackground(
          context,
        ),
        body:
            SingleChildScrollView(
          padding:
              const EdgeInsets
                  .fromLTRB(
            22,
            22,
            22,
            30,
          ),
          child:
              Column(
            crossAxisAlignment:
                CrossAxisAlignment
                    .start,
            children: [
              Row(
                children: [
                  CustomPaint(
                    size:
                        const Size(
                      23,
                      23,
                    ),
                    painter:
                        _CalendarOutlinePainter(
                      color:
                          _primaryTextColor(
                        context,
                      ),
                    ),
                  ),
                  const SizedBox(
                    width:
                        10,
                  ),
                  Text(
                    'Calendario',
                    style:
                        TextStyle(
                      fontFamily:
                          _font,
                      fontSize:
                          29,
                      height:
                          1.05,
                      fontWeight:
                          FontWeight
                              .w700,
                      letterSpacing:
                          -0.3,
                      color:
                          _primaryTextColor(
                        context,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(
                height:
                    8,
              ),
              Text(
                'Scorri i mesi e apri un giorno per vedere '
                'tutto ciò che hai in programma.',
                style:
                    TextStyle(
                  fontFamily:
                      _font,
                  fontSize:
                      12,
                  height:
                      1.4,
                  color:
                      _secondaryTextColor(
                    context,
                  ),
                ),
              ),
              const SizedBox(
                height:
                    20,
              ),
              GestureDetector(
                behavior:
                    HitTestBehavior
                        .translucent,
                onHorizontalDragEnd:
                    _handleMonthSwipe,
                child:
                    Container(
                  width:
                      double
                          .infinity,
                  padding:
                      const EdgeInsets
                          .all(
                    18,
                  ),
                  decoration:
                      BoxDecoration(
                    color:
                        _surfaceColor(
                      context,
                    ),
                    borderRadius:
                        BorderRadius
                            .circular(
                      22,
                    ),
                    border:
                        Border.all(
                      color:
                          _borderColor(
                        context,
                        darkAlpha:
                            0.12,
                      ),
                    ),
                  ),
                  child:
                      Column(
                    children: [
                      Row(
                        children: [
                          _MonthNavigationButton(
                            symbol:
                                '‹',
                            onTap:
                                () {
                              _moveMonth(
                                -1,
                              );
                            },
                          ),
                          Expanded(
                            child:
                                Text(
                              '${_months[_visibleMonth.month - 1]} '
                              '${_visibleMonth.year}',
                              textAlign:
                                  TextAlign
                                      .center,
                              style:
                                  TextStyle(
                                fontFamily:
                                    _font,
                                fontSize:
                                    19,
                                fontWeight:
                                    FontWeight
                                        .w700,
                                color:
                                    _primaryTextColor(
                                  context,
                                ),
                              ),
                            ),
                          ),
                          _MonthNavigationButton(
                            symbol:
                                '›',
                            onTap:
                                () {
                              _moveMonth(
                                1,
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(
                        height:
                            14,
                      ),
                      Row(
                        children: [
                          for (final weekday
                              in _weekdays)
                            Expanded(
                              child:
                                  Text(
                                weekday,
                                textAlign:
                                    TextAlign
                                        .center,
                                style:
                                    TextStyle(
                                  fontFamily:
                                      _font,
                                  fontSize:
                                      11,
                                  color:
                                      _secondaryTextColor(
                                    context,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(
                        height:
                            10,
                      ),
                      _MonthGrid(
                        month:
                            _visibleMonth,
                        selectedDate:
                            _selectedDate,
                        assignments:
                            state
                                .assignments,
                        personalEvents:
                            monthPersonalEvents,
                        onSelect:
                            _openDay,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(
                height:
                    18,
              ),
              _AddCommitmentButton(
                onTap:
                    () async {
                  final now =
                      DateTime
                          .now();

                  final today =
                      DateTime(
                    now.year,
                    now.month,
                    now.day,
                  );

                  await Navigator.of(
                    context,
                  ).push(
                    MaterialPageRoute(
                      builder:
                          (_) =>
                              AddEventScreen(
                        initialDate:
                            today,
                      ),
                    ),
                  );

                  if (!context.mounted) {
                    return;
                  }

                  await AppScope.of(
                    context,
                  ).loadPersonalEvents(
                    silent:
                        true,
                  );

                  if (context.mounted) {
                    setState(
                      () {},
                    );
                  }
                },
              ),
              const SizedBox(
                height:
                    22,
              ),
              Text(
                'Riepilogo del mese',
                style:
                    TextStyle(
                  fontFamily:
                      _font,
                  fontSize:
                      14,
                  fontWeight:
                      FontWeight
                          .w700,
                  color:
                      _primaryTextColor(
                    context,
                  ).withValues(
                    alpha:
                        0.84,
                  ),
                ),
              ),
              const SizedBox(
                height:
                    12,
              ),
              IntrinsicHeight(
                child:
                    Row(
                  crossAxisAlignment:
                      CrossAxisAlignment
                          .stretch,
                  children: [
                    Expanded(
                      flex:
                          135,
                      child:
                          _SummaryCard(
                        value:
                            '$monthAssignments',
                        label:
                            'incarichi da svolgere in congregazione',
                      ),
                    ),
                    const SizedBox(
                      width:
                          10,
                    ),
                    Expanded(
                      flex:
                          100,
                      child:
                          _SummaryCard(
                        value:
                            '$monthPersonal',
                        label:
                            'impegni personali',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// NAVIGAZIONE MESE
// ==========================================================

class _MonthNavigationButton
    extends StatelessWidget {
  final String symbol;
  final VoidCallback onTap;

  const _MonthNavigationButton({
    required this.symbol,
    required this.onTap,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return InkWell(
      onTap:
          onTap,
      borderRadius:
          BorderRadius.circular(
        12,
      ),
      child:
          Container(
        width:
            36,
        height:
            36,
        alignment:
            Alignment.center,
        decoration:
            BoxDecoration(
          borderRadius:
              BorderRadius.circular(
            12,
          ),
          border:
              Border.all(
            color:
                _borderColor(
              context,
              darkAlpha:
                  0.10,
            ),
          ),
        ),
        child:
            Text(
          symbol,
          style:
              TextStyle(
            fontFamily:
                _font,
            fontSize:
                25,
            height:
                1,
            color:
                _primaryTextColor(
              context,
            ).withValues(
              alpha:
                  0.78,
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// GRIGLIA MESE
// ==========================================================

class _MonthGrid
    extends StatelessWidget {
  final DateTime month;

  final DateTime?
      selectedDate;

  final List<Assignment>
      assignments;

  final List<PersonalEvent>
      personalEvents;

  final ValueChanged<DateTime>
      onSelect;

  const _MonthGrid({
    required this.month,
    required this.selectedDate,
    required this.assignments,
    required this.personalEvents,
    required this.onSelect,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final daysInMonth =
        DateTime(
      month.year,
      month.month + 1,
      0,
    ).day;

    final leading =
        DateTime(
              month.year,
              month.month,
              1,
            ).weekday -
            1;

    final totalCells =
        ((leading +
                    daysInMonth +
                    6) ~/
                7) *
            7;

    final rows =
        totalCells ~/
            7;

    final height =
        (rows *
                40.0) +
            ((rows - 1) *
                7.0);

    return SizedBox(
      height:
          height,
      child:
          GridView.builder(
        padding:
            EdgeInsets.zero,
        physics:
            const NeverScrollableScrollPhysics(),
        itemCount:
            totalCells,
        gridDelegate:
            const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount:
              7,
          mainAxisExtent:
              40,
          mainAxisSpacing:
              7,
          crossAxisSpacing:
              7,
        ),
        itemBuilder:
            (
          context,
          index,
        ) {
          final day =
              index -
                  leading +
                  1;

          if (day <
                  1 ||
              day >
                  daysInMonth) {
            return const SizedBox
                .shrink();
          }

          final date =
              DateTime(
            month.year,
            month.month,
            day,
          );

          final isSelected =
              selectedDate !=
                      null &&
                  _sameDay(
                    date,
                    selectedDate!,
                  );

          final isToday =
              _sameDay(
            date,
            DateTime.now(),
          );

          final hasEvent =
              assignments.any(
                (
                  assignment,
                ) =>
                    _sameDay(
                  assignment.date,
                  date,
                ),
              ) ||
              personalEvents.any(
                (
                  event,
                ) =>
                    _sameDay(
                  event.date,
                  date,
                ),
              );

          return InkWell(
            onTap:
                () {
              onSelect(
                date,
              );
            },
            borderRadius:
                BorderRadius
                    .circular(
              13,
            ),
            child:
                Container(
              decoration:
                  BoxDecoration(
                color:
                    isSelected
                        ? AppColors
                            .buttonPurple
                        : Colors
                            .transparent,
                borderRadius:
                    BorderRadius
                        .circular(
                  13,
                ),
                border:
                    isToday &&
                            !isSelected
                        ? Border
                            .all(
                            color:
                                _accentColor(
                              context,
                            ).withValues(
                              alpha:
                                  0.65,
                            ),
                          )
                        : null,
              ),
              child:
                  Stack(
                alignment:
                    Alignment
                        .center,
                children: [
                  Text(
                    '$day',
                    style:
                        TextStyle(
                      fontFamily:
                          _font,
                      fontSize:
                          15,
                      fontWeight:
                          FontWeight
                              .w500,
                      color:
                          isSelected
                              ? Colors
                                  .white
                              : _primaryTextColor(
                                  context,
                                ),
                    ),
                  ),
                  if (hasEvent)
                    Positioned(
                      bottom:
                          4,
                      child:
                          Container(
                        width:
                            5,
                        height:
                            5,
                        decoration:
                            BoxDecoration(
                          color:
                              isSelected
                                  ? Colors
                                      .white
                                  : _accentColor(
                                      context,
                                    ),
                          shape:
                              BoxShape
                                  .circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ==========================================================
// AGGIUNGI IMPEGNO
// ==========================================================

class _AddCommitmentButton
    extends StatelessWidget {
  final VoidCallback onTap;

  const _AddCommitmentButton({
    required this.onTap,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return InkWell(
      onTap:
          onTap,
      borderRadius:
          BorderRadius.circular(
        17,
      ),
      child:
          Container(
        width:
            double.infinity,
        height:
            56,
        padding:
            const EdgeInsets
                .symmetric(
          horizontal:
              19,
        ),
        decoration:
            BoxDecoration(
          color:
              _surfaceColor(
            context,
          ),
          borderRadius:
              BorderRadius.circular(
            17,
          ),
          border:
              Border.all(
            color:
                _borderColor(
              context,
              darkAlpha:
                  0.14,
            ),
          ),
        ),
        child:
            Row(
          children: [
            Container(
              width:
                  34,
              height:
                  34,
              alignment:
                  Alignment.center,
              decoration:
                  BoxDecoration(
                color:
                    _iconSurfaceColor(
                  context,
                ),
                borderRadius:
                    BorderRadius
                        .circular(
                  11,
                ),
              ),
              child:
                  Text(
                '+',
                style:
                    TextStyle(
                  fontFamily:
                      _font,
                  fontSize:
                      24,
                  height:
                      1,
                  fontWeight:
                      FontWeight
                          .w300,
                  color:
                      _accentColor(
                    context,
                  ),
                ),
              ),
            ),
            const SizedBox(
              width:
                  12,
            ),
            Expanded(
              child:
                  Text(
                'Aggiungi impegno',
                style:
                    TextStyle(
                  fontFamily:
                      _font,
                  fontSize:
                      16,
                  fontWeight:
                      FontWeight
                          .w600,
                  color:
                      _primaryTextColor(
                    context,
                  ),
                ),
              ),
            ),
            Text(
              '›',
              style:
                  TextStyle(
                fontFamily:
                    _font,
                fontSize:
                    27,
                color:
                    _secondaryTextColor(
                  context,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================================
// RIEPILOGO
// ==========================================================

class _SummaryCard
    extends StatelessWidget {
  final String value;
  final String label;

  const _SummaryCard({
    required this.value,
    required this.label,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      padding:
          const EdgeInsets
              .all(
        15,
      ),
      decoration:
          BoxDecoration(
        color:
            _surfaceColor(
          context,
        ),
        borderRadius:
            BorderRadius.circular(
          18,
        ),
        border:
            Border.all(
          color:
              _borderColor(
            context,
            darkAlpha:
                0.10,
          ),
        ),
      ),
      child:
          Column(
        crossAxisAlignment:
            CrossAxisAlignment
                .start,
        children: [
          Text(
            value,
            style:
                TextStyle(
              fontFamily:
                  _font,
              fontSize:
                  25,
              fontWeight:
                  FontWeight
                      .w800,
              color:
                  _primaryTextColor(
                context,
              ),
            ),
          ),
          const SizedBox(
            height:
                7,
          ),
          Text(
            label,
            style:
                TextStyle(
              fontFamily:
                  _font,
              fontSize:
                  12,
              height:
                  1.35,
              color:
                  _secondaryTextColor(
                context,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================================
// ICONA CALENDARIO
// ==========================================================

class _CalendarOutlinePainter
    extends CustomPainter {
  final Color color;

  const _CalendarOutlinePainter({
    required this.color,
  });

  @override
  void paint(
    Canvas canvas,
    Size size,
  ) {
    final scale =
        size.width /
            24;

    final paint =
        Paint()
          ..color =
              color
          ..style =
              PaintingStyle
                  .stroke
          ..strokeWidth =
              1.8 *
                  scale
          ..strokeCap =
              StrokeCap
                  .round
          ..strokeJoin =
              StrokeJoin
                  .round;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          3 *
              scale,
          5 *
              scale,
          18 *
              scale,
          16 *
              scale,
        ),
        Radius.circular(
          2 *
              scale,
        ),
      ),
      paint,
    );

    canvas.drawLine(
      Offset(
        8 *
            scale,
        3 *
            scale,
      ),
      Offset(
        8 *
            scale,
        7 *
            scale,
      ),
      paint,
    );

    canvas.drawLine(
      Offset(
        16 *
            scale,
        3 *
            scale,
      ),
      Offset(
        16 *
            scale,
        7 *
            scale,
      ),
      paint,
    );

    canvas.drawLine(
      Offset(
        3 *
            scale,
        10 *
            scale,
      ),
      Offset(
        21 *
            scale,
        10 *
            scale,
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(
    covariant _CalendarOutlinePainter
        oldDelegate,
  ) {
    return oldDelegate.color !=
        color;
  }
}