import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/assignment.dart';
import '../models/personal_event.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import 'assignment_detail_screen.dart';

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

bool _sameDay(
  DateTime a,
  DateTime b,
) {
  return a.year == b.year &&
      a.month == b.month &&
      a.day == b.day;
}

DateTime _dayOnly(
  DateTime date,
) {
  return DateTime(
    date.year,
    date.month,
    date.day,
  );
}

bool _assignmentCoversDate(
  Assignment assignment,
  DateTime date,
) {
  final selected =
      _dayOnly(
    date,
  );

  final start =
      _dayOnly(
    assignment.date,
  );

  final end =
      _dayOnly(
    assignment.endDate ??
        assignment.date,
  );

  return !selected.isBefore(
        start,
      ) &&
      !selected.isAfter(
        end,
      );
}

String _periodLabel(
  Assignment assignment,
) {
  final start =
      assignment.date;

  final end =
      assignment.endDate;

  if (end == null ||
      _sameDay(
        start,
        end,
      )) {
    return '${_weekdays[start.weekday - 1]} '
        '${start.day} '
        '${_months[start.month - 1]}';
  }

  if (start.year ==
          end.year &&
      start.month ==
          end.month) {
    return '${start.day}–${end.day} '
        '${_months[start.month - 1]}';
  }

  if (start.year ==
      end.year) {
    return '${start.day} ${_months[start.month - 1]} – '
        '${end.day} ${_months[end.month - 1]}';
  }

  return '${start.day} ${_months[start.month - 1]} ${start.year} – '
      '${end.day} ${_months[end.month - 1]} ${end.year}';
}

bool _looksLikeUuid(
  String value,
) {
  return RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
  ).hasMatch(
    value,
  );
}

class DayViewScreen
    extends StatefulWidget {
  final DateTime date;

  const DayViewScreen({
    super.key,
    required this.date,
  });

  @override
  State<DayViewScreen>
      createState() =>
          _DayViewScreenState();
}

class _DayViewScreenState
    extends State<DayViewScreen> {
  String? _deletingEventId;

  Future<void>
      _deletePersonalEvent(
    PersonalEvent event,
  ) async {
    if (_deletingEventId !=
        null) {
      return;
    }

    final confirmed =
        await showDialog<bool>(
      context: context,
      builder: (
        dialogContext,
      ) {
        return AlertDialog(
          backgroundColor:
              AppColors.surface,
          title:
              const Text(
            'Eliminare questo impegno?',
          ),
          content:
              const Text(
            'Verrà eliminato soltanto questo impegno personale. '
            'Gli incarichi della congregazione non possono essere eliminati.',
            style:
                TextStyle(
              color:
                  AppColors
                      .textSecondary,
              height:
                  1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed:
                  () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child:
                  const Text(
                'Annulla',
              ),
            ),
            FilledButton(
              onPressed:
                  () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              style:
                  FilledButton
                      .styleFrom(
                backgroundColor:
                    const Color(
                  0xFFB44343,
                ),
              ),
              child:
                  const Text(
                'Elimina',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true ||
        !mounted) {
      return;
    }

    setState(
      () {
        _deletingEventId =
            event.id;
      },
    );

    final state =
        AppScope.of(
      context,
    );

    try {
      if (_looksLikeUuid(
        event.id,
      )) {
        await Supabase
            .instance
            .client
            .from(
              'personal_events',
            )
            .delete()
            .eq(
              'id',
              event.id,
            );
      }

      state.personalEvents
          .removeWhere(
        (
          item,
        ) =>
            item.id ==
            event.id,
      );

      await state
          .loadCurrentUserData();

      if (!mounted) {
        return;
      }

      setState(
        () {
          _deletingEventId =
              null;
        },
      );

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        const SnackBar(
          content:
              Text(
            'Impegno personale eliminato.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(
        () {
          _deletingEventId =
              null;
        },
      );

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content:
              Text(
            'Non è stato possibile eliminare l’impegno: $error',
          ),
        ),
      );
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    final state =
        AppScope.of(
      context,
    );

    final date =
        widget.date;

    final assignments =
        state.assignments
            .where(
              (
                assignment,
              ) =>
                  _assignmentCoversDate(
                assignment,
                date,
              ),
            )
            .toList();

    final personalEvents =
        state.personalEvents
            .where(
              (
                event,
              ) =>
                  _sameDay(
                event.date,
                date,
              ),
            )
            .toList();

    return Scaffold(
      backgroundColor:
          AppColors.background,
      body: SafeArea(
        child:
            SingleChildScrollView(
          padding:
              const EdgeInsets
                  .fromLTRB(
            22,
            20,
            22,
            30,
          ),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment
                    .start,
            children: [
              TextButton.icon(
                onPressed:
                    () =>
                        Navigator.pop(
                  context,
                ),
                style:
                    TextButton
                        .styleFrom(
                  padding:
                      EdgeInsets
                          .zero,
                  foregroundColor:
                      AppColors
                          .confirmed,
                ),
                icon:
                    const Icon(
                  Icons
                      .chevron_left_rounded,
                  size:
                      21,
                ),
                label:
                    const Text(
                  'Calendario',
                  style:
                      TextStyle(
                    fontSize:
                        15,
                  ),
                ),
              ),
              const SizedBox(
                height: 8,
              ),
              Row(
                crossAxisAlignment:
                    CrossAxisAlignment
                        .end,
                children: [
                  Expanded(
                    child:
                        Column(
                      crossAxisAlignment:
                          CrossAxisAlignment
                              .start,
                      children: [
                        Text(
                          _weekdays[
                              date.weekday -
                                  1],
                          style:
                              TextStyle(
                            fontSize:
                                14,
                            color:
                                Colors
                                    .white
                                    .withValues(
                              alpha:
                                  0.60,
                            ),
                          ),
                        ),
                        const SizedBox(
                          height:
                              7,
                        ),
                        Text(
                          '${date.day}',
                          style:
                              const TextStyle(
                            fontSize:
                                44,
                            height:
                                0.9,
                            fontWeight:
                                FontWeight
                                    .w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets
                            .only(
                      bottom:
                          2,
                    ),
                    child:
                        Text(
                      '${_months[date.month - 1]} '
                      '${date.year}',
                      style:
                          TextStyle(
                        fontSize:
                            14,
                        color:
                            Colors
                                .white
                                .withValues(
                          alpha:
                              0.68,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(
                height: 18,
              ),
              Container(
                width:
                    double.infinity,
                padding:
                    const EdgeInsets
                        .symmetric(
                  horizontal:
                      16,
                ),
                decoration:
                    BoxDecoration(
                  color:
                      AppColors
                          .surface,
                  borderRadius:
                      BorderRadius
                          .circular(
                    22,
                  ),
                  border:
                      Border.all(
                    color:
                        Colors
                            .white
                            .withValues(
                      alpha:
                          0.12,
                    ),
                  ),
                ),
                child:
                    assignments
                                .isEmpty &&
                            personalEvents
                                .isEmpty
                        ? Padding(
                            padding:
                                const EdgeInsets
                                    .symmetric(
                              vertical:
                                  22,
                            ),
                            child:
                                Text(
                              'Nessun impegno per questo giorno.',
                              textAlign:
                                  TextAlign
                                      .center,
                              style:
                                  TextStyle(
                                color:
                                    Colors
                                        .white
                                        .withValues(
                                  alpha:
                                      0.68,
                                ),
                              ),
                            ),
                          )
                        : Column(
                            children: [
                              for (
                                int i =
                                    0;
                                i <
                                    assignments.length +
                                        personalEvents.length;
                                i++
                              ) ...[
                                if (i <
                                    assignments
                                        .length)
                                  _AssignmentRow(
                                    assignment:
                                        assignments[
                                            i],
                                  )
                                else
                                  _PersonalRow(
                                    event:
                                        personalEvents[
                                            i -
                                                assignments.length],
                                    deleting:
                                        _deletingEventId ==
                                            personalEvents[
                                                    i -
                                                        assignments.length]
                                                .id,
                                    onDelete:
                                        () {
                                      _deletePersonalEvent(
                                        personalEvents[
                                            i -
                                                assignments.length],
                                      );
                                    },
                                  ),
                                if (i <
                                    assignments.length +
                                        personalEvents.length -
                                        1)
                                  Divider(
                                    height:
                                        1,
                                    color:
                                        Colors
                                            .white
                                            .withValues(
                                      alpha:
                                          0.10,
                                    ),
                                  ),
                              ],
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

class _AssignmentRow
    extends StatelessWidget {
  final Assignment assignment;

  const _AssignmentRow({
    required this.assignment,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final subtitleParts =
        <String>[
      if (assignment
              .displaySubtitle !=
          null)
        assignment
            .displaySubtitle!,
      if (assignment.endDate !=
          null)
        _periodLabel(
          assignment,
        ),
      if (assignment.endDate ==
          null)
        _statusLabel(
          assignment.status,
        ),
    ];

    return InkWell(
      onTap:
          () {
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
      child: Padding(
        padding:
            const EdgeInsets
                .symmetric(
          vertical: 15,
        ),
        child: Row(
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
                        .displayTitle,
                    style:
                        const TextStyle(
                      fontSize:
                          17,
                      fontWeight:
                          FontWeight
                              .w700,
                    ),
                  ),
                  if (subtitleParts
                      .isNotEmpty) ...[
                    const SizedBox(
                      height:
                          5,
                    ),
                    Text(
                      subtitleParts
                          .join(
                        ' · ',
                      ),
                      style:
                          TextStyle(
                        fontSize:
                            13,
                        color:
                            Colors
                                .white
                                .withValues(
                          alpha:
                              0.62,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(
              width: 10,
            ),
            Icon(
              Icons
                  .chevron_right_rounded,
              color:
                  Colors.white
                      .withValues(
                alpha:
                    0.42,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonalRow
    extends StatelessWidget {
  final PersonalEvent event;
  final bool deleting;
  final VoidCallback onDelete;

  const _PersonalRow({
    required this.event,
    required this.deleting,
    required this.onDelete,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final details =
        <String>[
      if (event.assignment !=
              null &&
          event.assignment!
              .trim()
              .isNotEmpty)
        event.assignment!,
      if (event.repetition !=
          'Mai')
        event.repetition,
    ].join(
      ' · ',
    );

    return Padding(
      padding:
          const EdgeInsets
              .symmetric(
        vertical: 15,
      ),
      child: Row(
        children: [
          Expanded(
            child:
                Column(
              crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
              children: [
                Text(
                  event.name,
                  style:
                      const TextStyle(
                    fontSize:
                        17,
                    fontWeight:
                        FontWeight
                            .w700,
                  ),
                ),
                if (details
                    .isNotEmpty) ...[
                  const SizedBox(
                    height:
                        5,
                  ),
                  Text(
                    details,
                    style:
                        TextStyle(
                      fontSize:
                          13,
                      color:
                          Colors
                              .white
                              .withValues(
                        alpha:
                            0.62,
                      ),
                    ),
                  ),
                ],
                const SizedBox(
                  height: 5,
                ),
                Text(
                  'Impegno personale',
                  style:
                      TextStyle(
                    fontSize:
                        11,
                    fontWeight:
                        FontWeight
                            .w600,
                    color:
                        AppColors
                            .lightPurple
                            .withValues(
                      alpha:
                          0.90,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(
            width: 10,
          ),
          IconButton(
            tooltip:
                'Elimina impegno personale',
            onPressed:
                deleting
                    ? null
                    : onDelete,
            icon:
                deleting
                    ? const SizedBox(
                        width:
                            18,
                        height:
                            18,
                        child:
                            CircularProgressIndicator(
                          strokeWidth:
                              2,
                        ),
                      )
                    : const Icon(
                        Icons
                            .delete_outline_rounded,
                        color:
                            Color(
                          0xFFE58A8A,
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

String _statusLabel(
  AssignmentStatus status,
) {
  return switch (status) {
    AssignmentStatus.pending =>
      'Da confermare',
    AssignmentStatus.confirmed =>
      'Disponibilità confermata',
    AssignmentStatus.unavailable =>
      'Non disponibile',
  };
}