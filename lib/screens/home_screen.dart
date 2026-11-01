import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/assignment.dart';
import '../models/personal_event.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../widgets/availability_sheet.dart';
import 'assignment_detail_screen.dart';

bool _isDarkTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _pageBackground(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor;

Color _surfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.surface : const Color(0xFFFFFFFF);

Color _personalTileColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFF302A34) : const Color(0xFFF0E8F4);

Color _iconSurfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.iconSurface : const Color(0xFFF0EAF3);

Color _primaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? Colors.white : const Color(0xFF241F27);

Color _secondaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF726B76);

Color _accentColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;

Color _borderColor(
  BuildContext context, {
  double darkAlpha = 0.12,
}) =>
    _isDarkTheme(context)
        ? Colors.white.withValues(alpha: darkAlpha)
        : const Color(0xFFD9CFDE);

Color _countBackground(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFF302938) : const Color(0xFFECE3F1);

Color _countTextColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFFD9C1E9) : const Color(0xFF654579);

// ==========================================================
// RUOLO NELLE PARTI "EFFICACI NEL MINISTERO"
//
// Mostriamo questa indicazione SOLO per le parti del ministero
// che prevedono realmente un assistente. In questo modo chi
// vede l'impegno in Home capisce subito se deve condurre la
// parte oppure se deve semplicemente fare da assistente.
// ==========================================================

String _normalizedAssignmentText(Assignment assignment) {
  return '${assignment.type} ${assignment.title ?? ''}'
      .toLowerCase()
      .replaceAll('’', "'")
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

bool _isMinistryPartWithAssistant(Assignment assignment) {
  final text = _normalizedAssignmentText(assignment);

  final isMinistryPart =
      text.contains('efficaci nel ministero') ||
      text.contains('iniziare una conversazione') ||
      text.contains("coltivare l'interesse") ||
      text.contains('coltivare l interesse') ||
      text.contains('fare discepoli') ||
      text.contains('spiegare quello in cui si crede') ||
      text.contains('spiegare cio in cui si crede') ||
      text.contains('cosa direste');

  if (!isMinistryPart) {
    return false;
  }

  final hasAssistant =
      assignment.assistantName?.trim().isNotEmpty ?? false;

  return assignment.isAssistant || hasAssistant;
}

String _ministryRoleLabel(Assignment assignment) {
  return assignment.isAssistant
      ? 'SEI ASSISTENTE'
      : 'CONDUCI TU LA PARTE';
}

String? _ministryRoleContext(Assignment assignment) {
  if (assignment.isAssistant) {
    final primaryName = assignment.primaryName?.trim() ?? '';

    if (primaryName.isNotEmpty) {
      return 'Affianchi $primaryName';
    }

    return null;
  }

  final assistantName = assignment.assistantName?.trim() ?? '';

  if (assistantName.isNotEmpty) {
    return 'Assistente: $assistantName';
  }

  return null;
}

String _compactMinistryRoleText(Assignment assignment) {
  if (assignment.isAssistant) {
    final primaryName = assignment.primaryName?.trim() ?? '';

    return primaryName.isNotEmpty
        ? 'Assistente · affianchi $primaryName'
        : 'Sei assistente';
  }

  final assistantName = assignment.assistantName?.trim() ?? '';

  return assistantName.isNotEmpty
      ? 'Conduci tu · assistente $assistantName'
      : 'Conduci tu la parte';
}


Future<void> _showUnavailableDialog(
  BuildContext context,
  Assignment assignment,
) async {
  final controller = TextEditingController(
    text: assignment.note ?? '',
  );

  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: _surfaceColor(dialogContext),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
        ),
        titlePadding: const EdgeInsets.fromLTRB(
          30,
          26,
          30,
          0,
        ),
        contentPadding: const EdgeInsets.fromLTRB(
          30,
          22,
          30,
          0,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(
          22,
          18,
          22,
          22,
        ),
        title: Text(
          'Non sono disponibile',
          style: TextStyle(
            color: _primaryTextColor(dialogContext),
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
              style: TextStyle(
                color: _secondaryTextColor(dialogContext),
                fontSize: 16,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: controller,
              minLines: 3,
              maxLines: 4,
              style: TextStyle(
                color: _primaryTextColor(dialogContext),
              ),
              decoration: InputDecoration(
                hintText: 'Nota facoltativa',
                hintStyle: TextStyle(
                  color: _secondaryTextColor(dialogContext)
                      .withValues(alpha: 0.72),
                  fontSize: 16,
                ),
                filled: true,
                fillColor: _isDarkTheme(dialogContext)
                    ? const Color(0xFF1D1D1D)
                    : const Color(0xFFF9F7FA),
                contentPadding: const EdgeInsets.all(20),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: _borderColor(
                      dialogContext,
                      darkAlpha: 0.14,
                    ),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: _accentColor(dialogContext),
                    width: 1.4,
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            style: TextButton.styleFrom(
              foregroundColor: _accentColor(dialogContext),
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            child: const Text(
              'Annulla',
              style: TextStyle(
                fontSize: 16,
              ),
            ),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.buttonPurple,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: 25,
                vertical: 13,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            child: const Text(
              'Conferma',
              style: TextStyle(
                fontSize: 16,
              ),
            ),
          ),
        ],
      );
    },
  );

  if (result != true || !context.mounted) {
    controller.dispose();
    return;
  }

  try {
    await AppScope.of(context).updateAssignmentStatus(
      assignment.id,
      AssignmentStatus.unavailable,
      note: controller.text,
    );

    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Disponibilità aggiornata.',
        ),
      ),
    );
  } catch (error) {
    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error
              .toString()
              .replaceFirst('Exception: ', ''),
        ),
      ),
    );
  } finally {
    controller.dispose();
  }
}

// ==========================================================
// FORMATTATORI
// ==========================================================

const List<String> _months = [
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
  'Lunedì',
  'Martedì',
  'Mercoledì',
  'Giovedì',
  'Venerdì',
  'Sabato',
  'Domenica',
];

String _prettyDate(
  DateTime date,
) {
  return '${_weekdays[date.weekday - 1]} '
      '${date.day} '
      '${_months[date.month - 1]}';
}

String _shortMonth(
  DateTime date,
) {
  return _months[date.month - 1]
      .substring(
        0,
        3,
      )
      .toUpperCase();
}

String _shortWeekday(
  DateTime date,
) {
  return _weekdays[date.weekday - 1]
      .substring(
        0,
        3,
      )
      .toUpperCase();
}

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

bool _assignmentExpired(
  Assignment assignment,
  DateTime now,
) {
  final today = _dayOnly(
    now,
  );

  final lastDay = _dayOnly(
    assignment.endDate ??
        assignment.date,
  );

  return lastDay.isBefore(
    today,
  );
}

bool _personalEventExpired(
  PersonalEvent event,
  DateTime now,
) {
  return _dayOnly(
    event.date,
  ).isBefore(
    _dayOnly(
      now,
    ),
  );
}

DateTime _assignmentRelevantDate(
  Assignment assignment,
  DateTime now,
) {
  final today = _dayOnly(
    now,
  );

  final start = _dayOnly(
    assignment.date,
  );

  final end = _dayOnly(
    assignment.endDate ??
        assignment.date,
  );

  final activeInterval =
      !today.isBefore(
        start,
      ) &&
      !today.isAfter(
        end,
      );

  return activeInterval
      ? today
      : start;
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
    return _prettyDate(
      start,
    );
  }

  if (start.year == end.year &&
      start.month == end.month) {
    return '${start.day}–${end.day} '
        '${_months[start.month - 1]}';
  }

  if (start.year == end.year) {
    return '${start.day} ${_months[start.month - 1]} – '
        '${end.day} ${_months[end.month - 1]}';
  }

  return '${start.day} ${_months[start.month - 1]} ${start.year} – '
      '${end.day} ${_months[end.month - 1]} ${end.year}';
}

// ==========================================================
// ELEMENTO HOME
//
// Un elemento può essere:
// - incarico della congregazione
// - impegno personale
// ==========================================================

class _HomeItem {
  final Assignment? assignment;
  final PersonalEvent? personalEvent;

  const _HomeItem.assignment(
    Assignment value,
  )   : assignment = value,
        personalEvent = null;

  const _HomeItem.personal(
    PersonalEvent value,
  )   : assignment = null,
        personalEvent = value;

  bool get isPersonal =>
      personalEvent != null;

  String get key {
    if (personalEvent != null) {
      return 'personal-${personalEvent!.id}';
    }

    return 'assignment-${assignment!.id}';
  }

  DateTime relevantDate(
    DateTime now,
  ) {
    if (personalEvent != null) {
      return _dayOnly(
        personalEvent!.date,
      );
    }

    return _assignmentRelevantDate(
      assignment!,
      now,
    );
  }
}

// ==========================================================
// ELIMINAZIONE IMPEGNO PERSONALE
// ==========================================================

Future<bool> _deletePersonalEvent(
  BuildContext context,
  PersonalEvent event,
) async {
  final confirmed =
      await showDialog<bool>(
    context: context,
    builder: (
      dialogContext,
    ) {
      return AlertDialog(
        backgroundColor:
            _surfaceColor(context),
        title: const Text(
          'Eliminare questo impegno?',
          style: TextStyle(
            fontWeight:
                FontWeight.w700,
          ),
        ),
        content: Text(
          '“${event.name}” verrà eliminato dai tuoi impegni personali.',
          style: TextStyle(
            color:
                _secondaryTextColor(context),
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(
                dialogContext,
                false,
              );
            },
            child: const Text(
              'Annulla',
            ),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(
                dialogContext,
                true,
              );
            },
            style:
                FilledButton.styleFrom(
              backgroundColor:
                  const Color(
                0xFF9E4545,
              ),
              foregroundColor:
                  Colors.white,
            ),
            child: const Text(
              'Elimina',
            ),
          ),
        ],
      );
    },
  );

  if (confirmed != true ||
      !context.mounted) {
    return false;
  }

  try {
    await AppScope.of(
      context,
    ).deletePersonalEvent(
      event.id,
    );

    if (!context.mounted) {
      return true;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(
      const SnackBar(
        content: Text(
          'Impegno personale eliminato.',
        ),
      ),
    );

    return true;
  } catch (error) {
    if (!context.mounted) {
      return false;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(
      SnackBar(
        content: Text(
          'Non è stato possibile eliminare l’impegno: $error',
        ),
      ),
    );

    return false;
  }
}

// ==========================================================
// HOME
// ==========================================================

class HomeScreen
    extends StatefulWidget {
  const HomeScreen({
    super.key,
  });

  @override
  State<HomeScreen>
      createState() =>
          _HomeScreenState();
}

class _HomeScreenState
    extends State<HomeScreen> {
  // Il pannello viola segue lo scorrimento normale, ma resta fermo
  // durante il trascinamento verso il basso per aggiornare la Home.
  final ScrollController _homeScrollController = ScrollController();

  int _currentItem = 0;

  Timer? _midnightTimer;

  bool _personalEventsRequested = false;

  @override
  void initState() {
    super.initState();

    _scheduleMidnightRefresh();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_personalEventsRequested) {
      return;
    }

    _personalEventsRequested = true;

    WidgetsBinding.instance.addPostFrameCallback(
      (_) async {
        if (!mounted) {
          return;
        }

        await AppScope.of(
          context,
        ).loadPersonalEvents(
          silent: true,
        );
      },
    );
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();

    final now =
        DateTime.now();

    final nextMidnight =
        DateTime(
      now.year,
      now.month,
      now.day + 1,
    );

    _midnightTimer =
        Timer(
      nextMidnight.difference(
            now,
          ) +
          const Duration(
            seconds: 1,
          ),
      () {
        if (!mounted) {
          return;
        }

        setState(
          () {
            _currentItem = 0;
          },
        );

        _scheduleMidnightRefresh();
      },
    );
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    _homeScrollController.dispose();

    super.dispose();
  }

  List<_HomeItem> _buildItems(
    AppState state,
    DateTime now,
  ) {
    final items =
        <_HomeItem>[];

    for (final assignment
        in state.upcomingAssignments) {
      if (!_assignmentExpired(
        assignment,
        now,
      )) {
        items.add(
          _HomeItem.assignment(
            assignment,
          ),
        );
      }
    }

    for (final event
        in state.upcomingPersonalEvents) {
      if (!_personalEventExpired(
        event,
        now,
      )) {
        items.add(
          _HomeItem.personal(
            event,
          ),
        );
      }
    }

    items.sort(
      (
        a,
        b,
      ) {
        final dateComparison =
            a
                .relevantDate(
                  now,
                )
                .compareTo(
                  b.relevantDate(
                    now,
                  ),
                );

        if (dateComparison !=
            0) {
          return dateComparison;
        }

        /*
         * A parità di giorno, gli incarichi
         * della congregazione vengono mostrati
         * prima degli impegni personali.
         */
        if (a.isPersonal !=
            b.isPersonal) {
          return a.isPersonal
              ? 1
              : -1;
        }

        if (a.assignment != null &&
            b.assignment != null) {
          return a.assignment!.time
              .compareTo(
            b.assignment!.time,
          );
        }

        return 0;
      },
    );

    return items;
  }

  void _openAssignment(
    Assignment assignment,
  ) {
    HapticFeedback
        .selectionClick();

    Navigator.of(
      context,
    ).push(
      CupertinoPageRoute(
        builder: (_) =>
            AssignmentDetailScreen(
          assignmentId:
              assignment.id,
        ),
      ),
    );
  }

  void _changeItem(
    int newIndex,
    int total,
  ) {
    if (newIndex < 0 ||
        newIndex >= total) {
      return;
    }

    HapticFeedback
        .selectionClick();

    setState(
      () {
        _currentItem =
            newIndex;
      },
    );
  }

  void _handleSwipe(
    DragEndDetails details,
    int total,
  ) {
    if (total <= 1) {
      return;
    }

    final velocity =
        details.primaryVelocity ??
            0;

    if (velocity < -170) {
      _changeItem(
        _currentItem + 1,
        total,
      );
    } else if (velocity >
        170) {
      _changeItem(
        _currentItem - 1,
        total,
      );
    }
  }

  Future<void>
      _removePersonalEvent(
    PersonalEvent event,
  ) async {
    final removed =
        await _deletePersonalEvent(
      context,
      event,
    );

    if (!mounted ||
        !removed) {
      return;
    }

    setState(
      () {
        _currentItem = 0;
      },
    );
  }

  Future<void> _refreshHome() async {
    final state =
        AppScope.of(
      context,
    );

    await Future.wait([
      state.loadMyAssignments(
        silent: true,
      ),
      state.loadPersonalEvents(
        silent: true,
      ),
    ]);

    if (!mounted) {
      return;
    }

    setState(() {
      _currentItem = 0;
    });
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    final state =
        AppScope.of(
      context,
    );

    final now =
        DateTime.now();

    final items =
        _buildItems(
      state,
      now,
    );

    final mainItems =
        <_HomeItem>[];

    if (items.isNotEmpty) {
      final firstRelevantDate =
          items.first.relevantDate(
        now,
      );

      mainItems.addAll(
        items.where(
          (
            item,
          ) =>
              _sameDay(
            item.relevantDate(
              now,
            ),
            firstRelevantDate,
          ),
        ),
      );
    }

    final mainItemKeys =
        mainItems
            .map(
              (
                item,
              ) =>
                  item.key,
            )
            .toSet();

    final upcomingItems =
        items
            .where(
              (
                item,
              ) =>
                  !mainItemKeys
                      .contains(
                item.key,
              ),
            )
            .toList();

    final visibleUpcoming =
        upcomingItems
            .take(
              6,
            )
            .toList();

    final showViewAll =
        upcomingItems.length > 6;

    if (mainItems.length <= 1 &&
        _currentItem != 0) {
      _currentItem = 0;
    }

    if (mainItems.isNotEmpty &&
        _currentItem >=
            mainItems.length) {
      _currentItem = 0;
    }

    return Scaffold(
      backgroundColor: _pageBackground(context),
      body: RefreshIndicator(
        onRefresh: _refreshHome,
        color: _accentColor(context),
        backgroundColor: _surfaceColor(context),
        // La rotellina compare sotto il pannello viola, non sopra.
        edgeOffset: 116,
        displacement: 36,
        child: SingleChildScrollView(
          controller: _homeScrollController,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          child: Column(
            children: [
              // Il pannello scorre verso l'alto assieme agli incarichi.
              // Solo durante l'overscroll di aggiornamento compensiamo
              // lo spostamento per lasciare ferma l'intestazione.
              AnimatedBuilder(
                animation: _homeScrollController,
                builder: (context, child) {
                  final offset = _homeScrollController.hasClients
                      ? _homeScrollController.offset
                      : 0.0;
                  return Transform.translate(
                    offset: Offset(0, offset < 0 ? offset : 0),
                    child: child,
                  );
                },
                child: Container(
            width:
                double.infinity,
            color:
                AppColors.purple,
            padding:
                const EdgeInsets
                    .fromLTRB(
              24,
              30,
              24,
              28,
            ),
            child: Row(
              crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                    children: [
                      Text(
                        'Ciao, ${state.name}',
                        style:
                            const TextStyle(
                          fontSize: 31,
                          height: 1.04,
                          fontWeight:
                              FontWeight
                                  .w700,
                          letterSpacing:
                              -0.6,
                          color:
                              Colors.white,
                        ),
                      ),
                      const SizedBox(
                        height: 8,
                      ),
                      Text(
                        'Congregazione di ${state.congregation}',
                        maxLines: 1,
                        softWrap: false,
                        style:
                            TextStyle(
                          fontSize: 13.5,
                          height: 1.25,
                          color:
                              Colors.white
                                  .withValues(
                            alpha: 0.70,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(
                  width: 12,
                ),

                _TodayBadge(
                  date: now,
                ),
              ],
            ),
          ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 38),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                  _MainSectionHeader(
                    count:
                        mainItems.length,
                  ),

                  const SizedBox(
                    height: 16,
                  ),

                  if (mainItems.isEmpty)
                    const _NoAssignmentCard()
                  else
                    GestureDetector(
                      behavior:
                          HitTestBehavior
                              .translucent,
                      onHorizontalDragEnd:
                          (
                        details,
                      ) {
                        _handleSwipe(
                          details,
                          mainItems
                              .length,
                        );
                      },
                      child:
                          _MainCommitmentArea(
                        item:
                            mainItems[
                                _currentItem],
                        currentIndex:
                            _currentItem,
                        totalItems:
                            mainItems
                                .length,
                        onPrevious:
                            () {
                          _changeItem(
                            _currentItem -
                                1,
                            mainItems
                                .length,
                          );
                        },
                        onNext:
                            () {
                          _changeItem(
                            _currentItem +
                                1,
                            mainItems
                                .length,
                          );
                        },
                        onOpenAssignment:
                            () {
                          final assignment =
                              mainItems[
                                      _currentItem]
                                  .assignment;

                          if (assignment !=
                              null) {
                            _openAssignment(
                              assignment,
                            );
                          }
                        },
                        onDeletePersonal:
                            () {
                          final event =
                              mainItems[
                                      _currentItem]
                                  .personalEvent;

                          if (event !=
                              null) {
                            _removePersonalEvent(
                              event,
                            );
                          }
                        },
                      ),
                    ),

                  const SizedBox(
                    height: 38,
                  ),

                  _UpcomingHeader(
                    total:
                        upcomingItems
                            .length,
                    onViewAll:
                        showViewAll
                            ? () {
                                HapticFeedback
                                    .selectionClick();

                                Navigator.of(
                                  context,
                                ).push(
                                  CupertinoPageRoute(
                                    builder:
                                        (_) =>
                                            const _AllCommitmentsScreen(),
                                  ),
                                );
                              }
                            : null,
                  ),

                  const SizedBox(
                    height: 10,
                  ),

                  if (upcomingItems
                      .isEmpty)
                    const _NoUpcoming()
                  else
                    for (final item
                        in visibleUpcoming)
                      _UpcomingItemRow(
                        item: item,
                        onTapAssignment:
                            item.assignment ==
                                    null
                                ? null
                                : () {
                                    _openAssignment(
                                      item.assignment!,
                                    );
                                  },
                        onDeletePersonal:
                            item.personalEvent ==
                                    null
                                ? null
                                : () {
                                    _removePersonalEvent(
                                      item.personalEvent!,
                                    );
                                  },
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
// DATA ODIERNA
// ==========================================================

class _TodayBadge extends StatelessWidget {
  final DateTime date;

  const _TodayBadge({required this.date});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 101,
      height: 57,
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.16),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.calendar_today_outlined,
            size: 17,
            color: Colors.white.withValues(alpha: 0.86),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${date.day} ${_shortMonth(date)}',
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _shortWeekday(date),
                  maxLines: 1,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 11,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.25,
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

// ==========================================================
// HEADER PROSSIMO IMPEGNO
// ==========================================================

class _MainSectionHeader
    extends StatelessWidget {
  final int count;

  const _MainSectionHeader({
    required this.count,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final multiple =
        count > 1;

    return Row(
      children: [
        Text(
          multiple
              ? 'Prossimi impegni'
              : 'Prossimo impegno',
          style:
              const TextStyle(
            fontSize: 21,
            height: 1.1,
            fontWeight:
                FontWeight.w700,
            letterSpacing:
                -0.30,
          ),
        ),

        if (multiple) ...[
          const SizedBox(
            width: 9,
          ),

          Container(
            constraints:
                const BoxConstraints(
              minWidth: 26,
            ),
            height: 24,
            padding:
                const EdgeInsets
                    .symmetric(
              horizontal: 8,
            ),
            alignment:
                Alignment.center,
            decoration:
                BoxDecoration(
              color:
                  _countBackground(context),
              borderRadius:
                  BorderRadius
                      .circular(
                999,
              ),
            ),
            child: Text(
              '$count',
              style:
                  TextStyle(
                fontSize: 12,
                height: 1,
                fontWeight:
                    FontWeight
                        .w700,
                color: _countTextColor(context),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ==========================================================
// AREA PRINCIPALE
// ==========================================================

class _MainCommitmentArea
    extends StatelessWidget {
  final _HomeItem item;

  final int currentIndex;
  final int totalItems;

  final VoidCallback onPrevious;
  final VoidCallback onNext;

  final VoidCallback
      onOpenAssignment;

  final VoidCallback
      onDeletePersonal;

  const _MainCommitmentArea({
    required this.item,
    required this.currentIndex,
    required this.totalItems,
    required this.onPrevious,
    required this.onNext,
    required this.onOpenAssignment,
    required this.onDeletePersonal,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final multiple =
        totalItems > 1;

    final showPrevious =
        multiple &&
        currentIndex > 0;

    final showNext =
        multiple &&
        currentIndex <
            totalItems - 1;

    return Column(
      mainAxisSize:
          MainAxisSize.min,
      children: [
        Stack(
          clipBehavior:
              Clip.none,
          alignment:
              Alignment.center,
          children: [
            AnimatedSwitcher(
              duration:
                  const Duration(
                milliseconds:
                    220,
              ),
              switchInCurve:
                  Curves.easeOutCubic,
              switchOutCurve:
                  Curves.easeInCubic,
              child: item.isPersonal
                  ? _PersonalEventMainCard(
                      key:
                          ValueKey(
                        item.key,
                      ),
                      event:
                          item.personalEvent!,
                    )
                  : GestureDetector(
                      key:
                          ValueKey(
                        item.key,
                      ),
                      behavior:
                          HitTestBehavior
                              .opaque,
                      onTap:
                          onOpenAssignment,
                      child:
                          _AssignmentMainCard(
                        assignment:
                            item.assignment!,
                      ),
                    ),
            ),

            if (showPrevious)
              Positioned(
                left: -18,
                child:
                    _CarouselArrow(
                  icon:
                      CupertinoIcons
                          .chevron_left,
                  onTap:
                      onPrevious,
                ),
              ),

            if (showNext)
              Positioned(
                right: -18,
                child:
                    _CarouselArrow(
                  icon:
                      CupertinoIcons
                          .chevron_right,
                  onTap:
                      onNext,
                ),
              ),
          ],
        ),

        if (multiple) ...[
          const SizedBox(
            height: 11,
          ),

          _CarouselIndicator(
            currentIndex:
                currentIndex,
            total:
                totalItems,
          ),
        ],

        const SizedBox(
          height: 13,
        ),

        if (item.isPersonal) ...[
          const _NoConfirmationNotice(
            message:
                'Per gli impegni personali non è richiesta la conferma.',
          ),
          const SizedBox(
            height: 5,
          ),
          _DeletePersonalButton(
            onTap:
                onDeletePersonal,
          ),
        ] else
          _AssignmentActions(
            assignment:
                item.assignment!,
          ),
      ],
    );
  }
}

// ==========================================================
// CARD INCARICO CONGREGAZIONE
// ==========================================================

class _AssignmentMainCard
    extends StatelessWidget {
  final Assignment assignment;

  const _AssignmentMainCard({
    required this.assignment,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      width:
          double.infinity,
      padding:
          const EdgeInsets.all(
        18,
      ),
      decoration:
          BoxDecoration(
        color:
            _surfaceColor(context),
        borderRadius:
            BorderRadius.circular(
          22,
        ),
        border:
            Border.all(
          color:
              _borderColor(context),
        ),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          _AssignmentDateTile(
            assignment:
                assignment,
          ),

          const SizedBox(
            width: 16,
          ),

          Expanded(
            child:
                _AssignmentContent(
              assignment:
                  assignment,
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================================
// CARD IMPEGNO PERSONALE
// ==========================================================

class _PersonalEventMainCard
    extends StatelessWidget {
  final PersonalEvent event;

  const _PersonalEventMainCard({
    super.key,
    required this.event,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      width:
          double.infinity,
      padding:
          const EdgeInsets.all(
        18,
      ),
      decoration:
          BoxDecoration(
        color:
            _surfaceColor(context),
        borderRadius:
            BorderRadius.circular(
          22,
        ),
        border:
            Border.all(
          color:
              _borderColor(context),
        ),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          _PersonalDateTile(
            date:
                event.date,
          ),

          const SizedBox(
            width: 16,
          ),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'IMPEGNO PERSONALE',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1,
                    letterSpacing:
                        1.15,
                    fontWeight:
                        FontWeight.w700,
                    color:
                        _accentColor(context),
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                Text(
                  event.name,
                  style:
                      TextStyle(
                    fontSize: 23,
                    height: 1.10,
                    fontWeight:
                        FontWeight.w700,
                    letterSpacing:
                        -0.25,
                    color:
                        _primaryTextColor(context),
                  ),
                ),

                if (event.assignment !=
                        null &&
                    event.assignment!
                        .trim()
                        .isNotEmpty) ...[
                  const SizedBox(
                    height: 5,
                  ),

                  Text(
                    event.assignment!,
                    maxLines: 2,
                    overflow:
                        TextOverflow
                            .ellipsis,
                    style:
                        TextStyle(
                      fontSize: 14,
                      height: 1.3,
                      color:
                          _secondaryTextColor(context),
                    ),
                  ),
                ],

                const SizedBox(
                  height: 13,
                ),

                Row(
                  children: [
                    const _CalendarOutlineIcon(),

                    const SizedBox(
                      width: 8,
                    ),

                    Expanded(
                      child: Text(
                        _prettyDate(
                          event.date,
                        ),
                        style:
                            TextStyle(
                          fontSize: 14,
                          fontWeight:
                              FontWeight
                                  .w600,
                          color:
                              _primaryTextColor(context).withValues(alpha: 0.80),
                        ),
                      ),
                    ),
                  ],
                ),

                if (event.repetition !=
                    'Mai') ...[
                  const SizedBox(
                    height: 11,
                  ),

                  Row(
                    children: [
                      Icon(
                        Icons
                            .repeat_rounded,
                        size: 15,
                        color:
                            _secondaryTextColor(context).withValues(alpha: 0.72),
                      ),

                      const SizedBox(
                        width: 7,
                      ),

                      Expanded(
                        child: Text(
                          event.repetition,
                          style:
                              TextStyle(
                            fontSize: 12,
                            color:
                                _secondaryTextColor(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================================
// AZIONI INCARICO
// ==========================================================

class _AssignmentActions
    extends StatelessWidget {
  final Assignment assignment;

  const _AssignmentActions({
    required this.assignment,
  });

  Future<void> _openAvailabilityEditor(
    BuildContext context,
  ) async {
    final action =
        await showModalBottomSheet<_HomeAvailabilityAction>(
      context: context,
      backgroundColor:
          _surfaceColor(context),
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.fromLTRB(
              18,
              0,
              18,
              22,
            ),
            child: Column(
              mainAxisSize:
                  MainAxisSize.min,
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Modifica disponibilità',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight:
                        FontWeight.w800,
                    color:
                        _primaryTextColor(
                      context,
                    ),
                  ),
                ),
                const SizedBox(
                  height: 8,
                ),
                Text(
                  'Scegli la risposta da associare '
                  'a questo incarico.',
                  style: TextStyle(
                    fontSize: 13,
                    color:
                        _secondaryTextColor(
                      context,
                    ),
                  ),
                ),
                const SizedBox(
                  height: 10,
                ),
                _HomeAvailabilityChoice(
                  selected:
                      assignment.status ==
                          AssignmentStatus.confirmed,
                  icon:
                      Icons.check_rounded,
                  iconColor:
                      AppColors.confirmed,
                  title:
                      'Sono disponibile',
                  onTap: () {
                    Navigator.pop(
                      sheetContext,
                      _HomeAvailabilityAction.confirm,
                    );
                  },
                ),
                _HomeAvailabilityChoice(
                  selected:
                      assignment.status ==
                          AssignmentStatus.unavailable,
                  icon:
                      Icons.close_rounded,
                  iconColor:
                      AppColors.unavailable,
                  title:
                      'Non sono disponibile',
                  onTap: () {
                    Navigator.pop(
                      sheetContext,
                      _HomeAvailabilityAction.unavailable,
                    );
                  },
                ),
                _HomeAvailabilityChoice(
                  selected:
                      assignment.status ==
                          AssignmentStatus.pending,
                  icon:
                      Icons.schedule_rounded,
                  iconColor:
                      _accentColor(context),
                  title:
                      'Torna a “Da confermare”',
                  onTap: () {
                    Navigator.pop(
                      sheetContext,
                      _HomeAvailabilityAction.reset,
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!context.mounted ||
        action == null) {
      return;
    }

    switch (action) {
      case _HomeAvailabilityAction.confirm:
        await confirmAssignmentAvailability(
          context,
          assignment,
        );
        break;

      case _HomeAvailabilityAction.unavailable:
        await _showUnavailableDialog(
          context,
          assignment,
        );
        break;

      case _HomeAvailabilityAction.reset:
        try {
          await AppScope.of(
            context,
          ).updateAssignmentStatus(
            assignment.id,
            AssignmentStatus.pending,
          );

          if (!context.mounted) {
            return;
          }

          ScaffoldMessenger.of(
            context,
          ).showSnackBar(
            const SnackBar(
              content: Text(
                'La risposta è tornata su “Da confermare”.',
              ),
            ),
          );
        } catch (error) {
          if (!context.mounted) {
            return;
          }

          ScaffoldMessenger.of(
            context,
          ).showSnackBar(
            SnackBar(
              content: Text(
                error
                    .toString()
                    .replaceFirst(
                      'Exception: ',
                      '',
                    ),
              ),
            ),
          );
        }
        break;
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    final pending =
        assignment.status ==
            AssignmentStatus.pending;

    if (!assignment
        .requiresConfirmation) {
      return _NoConfirmationNotice(
        message:
            assignment
                .confirmationNotRequiredMessage,
      );
    }

    if (pending) {
      return Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: () {
                  confirmAssignmentAvailability(
                    context,
                    assignment,
                  );
                },
                style:
                    FilledButton.styleFrom(
                  backgroundColor:
                      AppColors.buttonPurple,
                  foregroundColor:
                      Colors.white,
                  shape:
                      RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(
                      16,
                    ),
                  ),
                ),
                icon: const Icon(
                  Icons.check_rounded,
                ),
                label: const Text(
                  'Conferma',
                  style: TextStyle(
                    fontWeight:
                        FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(
            width: 10,
          ),
          Expanded(
            child: SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                onPressed: () {
                  _showUnavailableDialog(
                    context,
                    assignment,
                  );
                },
                style:
                    OutlinedButton.styleFrom(
                  foregroundColor:
                      _primaryTextColor(
                    context,
                  ),
                  side: BorderSide(
                    color:
                        _borderColor(
                      context,
                      darkAlpha: 0.14,
                    ),
                  ),
                  shape:
                      RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(
                      16,
                    ),
                  ),
                ),
                icon: const Icon(
                  Icons.close_rounded,
                ),
                label: const Text(
                  'Non posso',
                ),
              ),
            ),
          ),
        ],
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        onPressed: () {
          _openAvailabilityEditor(
            context,
          );
        },
        style:
            OutlinedButton.styleFrom(
          foregroundColor:
              _accentColor(context),
          side: BorderSide(
            color:
                _accentColor(context)
                    .withValues(
              alpha: 0.35,
            ),
          ),
          shape:
              RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(
              16,
            ),
          ),
        ),
        icon: const Icon(
          Icons.tune_rounded,
        ),
        label: const Text(
          'Modifica disponibilità',
          style: TextStyle(
            fontWeight:
                FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

enum _HomeAvailabilityAction {
  confirm,
  unavailable,
  reset,
}

class _HomeAvailabilityChoice
    extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final Color iconColor;
  final String title;
  final VoidCallback onTap;

  const _HomeAvailabilityChoice({
    required this.selected,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final selectedBackground =
        _isDarkTheme(context)
            ? const Color(
                0xFF302A36,
              )
            : const Color(
                0xFFF0E8F4,
              );

    return Container(
      margin:
          const EdgeInsets.symmetric(
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: selected
            ? selectedBackground
            : Colors.transparent,
        borderRadius:
            BorderRadius.circular(
          14,
        ),
        border: selected
            ? Border.all(
                color:
                    _accentColor(
                  context,
                ).withValues(
                  alpha: 0.28,
                ),
              )
            : null,
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 1,
        ),
        leading: Container(
          width: 48,
          height: 48,
          alignment:
              Alignment.center,
          decoration: BoxDecoration(
            color:
                _iconSurfaceColor(
              context,
            ),
            borderRadius:
                BorderRadius.circular(
              14,
            ),
          ),
          child: Icon(
            icon,
            color: iconColor,
            size: 24,
          ),
        ),
        title: Text(
          title,
          style: TextStyle(
            color:
                _primaryTextColor(
              context,
            ),
            fontWeight: selected
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
        trailing: selected
            ? Icon(
                Icons.check_circle_rounded,
                color:
                    _accentColor(
                  context,
                ),
                size: 21,
              )
            : null,
        shape:
            RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(
            14,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}

// ==========================================================
// ELIMINA IMPEGNO PERSONALE
// ==========================================================

class _DeletePersonalButton
    extends StatelessWidget {
  final VoidCallback onTap;

  const _DeletePersonalButton({
    required this.onTap,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Align(
      alignment:
          Alignment.center,
      child: TextButton.icon(
        onPressed:
            onTap,
        style:
            TextButton.styleFrom(
          foregroundColor:
              const Color(
            0xFFD48A8A,
          ),
          padding:
              const EdgeInsets
                  .symmetric(
            horizontal: 13,
            vertical: 8,
          ),
        ),
        icon:
            const Icon(
          Icons
              .delete_outline_rounded,
          size: 17,
        ),
        label:
            const Text(
          'Elimina impegno personale',
          style:
              TextStyle(
            fontSize: 12.5,
            fontWeight:
                FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// TILE DATA INCARICO
// ==========================================================

class _AssignmentDateTile
    extends StatelessWidget {
  final Assignment assignment;

  const _AssignmentDateTile({
    required this.assignment,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final start =
        assignment.date;

    final end =
        assignment.endDate;

    final hasInterval =
        end != null &&
        !_sameDay(
          start,
          end,
        );

    return Container(
      width: 72,
      height: 92,
      decoration:
          BoxDecoration(
        color:
            AppColors.tile,
        borderRadius:
            BorderRadius.circular(
          20,
        ),
        boxShadow: [
          BoxShadow(
            color:
                Colors.white
                    .withValues(
              alpha: 0.16,
            ),
            offset:
                const Offset(
              0,
              -1,
            ),
            blurRadius:
                0,
          ),
        ],
      ),
      child: hasInterval
          ? _IntervalDateTileContent(
              start: start,
              end: end,
            )
          : Column(
              mainAxisAlignment:
                  MainAxisAlignment
                      .center,
              children: [
                Text(
                  _shortMonth(
                    start,
                  ),
                  style:
                      const TextStyle(
                    fontSize: 11,
                    height: 1,
                    fontWeight:
                        FontWeight
                            .w700,
                    letterSpacing:
                        1.55,
                    color:
                        AppColors
                            .tileSecondary,
                  ),
                ),

                const SizedBox(
                  height: 6,
                ),

                Text(
                  '${start.day}',
                  style:
                      const TextStyle(
                    fontSize: 38,
                    height: 0.95,
                    fontWeight:
                        FontWeight
                            .w800,
                    letterSpacing:
                        -1,
                    color:
                        AppColors
                            .tileText,
                  ),
                ),

                const SizedBox(
                  height: 7,
                ),

                Text(
                  _shortWeekday(
                    start,
                  ),
                  style:
                      const TextStyle(
                    fontSize: 11,
                    height: 1,
                    fontWeight:
                        FontWeight
                            .w700,
                    letterSpacing:
                        1.55,
                    color:
                        AppColors
                            .tileSecondary,
                  ),
                ),
              ],
            ),
    );
  }
}

// ==========================================================
// TILE DATA PERSONALE
// ==========================================================

class _PersonalDateTile
    extends StatelessWidget {
  final DateTime date;

  const _PersonalDateTile({
    required this.date,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      width: 72,
      height: 92,
      decoration:
          BoxDecoration(
        color:
            _personalTileColor(context),
        borderRadius:
            BorderRadius.circular(
          20,
        ),
        border:
            Border.all(
          color:
              _accentColor(context).withValues(alpha: 0.18),
        ),
      ),
      child: Column(
        mainAxisAlignment:
            MainAxisAlignment.center,
        children: [
          Text(
            _shortMonth(
              date,
            ),
            style:
                TextStyle(
              fontSize: 11,
              height: 1,
              fontWeight:
                  FontWeight.w700,
              letterSpacing: 1.55,
              color:
                  _accentColor(context),
            ),
          ),

          const SizedBox(
            height: 6,
          ),

          Text(
            '${date.day}',
            style:
                TextStyle(
              fontSize: 38,
              height: 0.95,
              fontWeight:
                  FontWeight.w800,
              letterSpacing: -1,
              color:
                  _primaryTextColor(context),
            ),
          ),

          const SizedBox(
            height: 7,
          ),

          Text(
            _shortWeekday(
              date,
            ),
            style:
                TextStyle(
              fontSize: 11,
              height: 1,
              fontWeight:
                  FontWeight.w700,
              letterSpacing: 1.55,
              color:
                  _secondaryTextColor(context),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================================
// INTERVALLO
// ==========================================================

class _IntervalDateTileContent
    extends StatelessWidget {
  final DateTime start;
  final DateTime end;

  const _IntervalDateTileContent({
    required this.start,
    required this.end,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final sameMonth =
        start.year == end.year &&
        start.month == end.month;

    if (sameMonth) {
      return Column(
        mainAxisAlignment:
            MainAxisAlignment.center,
        children: [
          Text(
            _shortMonth(
              start,
            ),
            style:
                const TextStyle(
              fontSize: 10,
              height: 1,
              fontWeight:
                  FontWeight.w700,
              letterSpacing: 1.35,
              color:
                  AppColors
                      .tileSecondary,
            ),
          ),

          const SizedBox(
            height: 8,
          ),

          FittedBox(
            fit:
                BoxFit.scaleDown,
            child: Text(
              '${start.day}–${end.day}',
              style:
                  const TextStyle(
                fontSize: 28,
                height: 0.95,
                fontWeight:
                    FontWeight.w800,
                letterSpacing: -0.8,
                color:
                    AppColors
                        .tileText,
              ),
            ),
          ),

        ],
      );
    }

    // Anche quando l'intervallo attraversa due mesi (26 OTT - 1 NOV),
    // i giorni devono rimanere leggibili come quelli di un singolo mese.
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _LargeRangeDay(day: start.day, month: _shortMonth(start)),
        const SizedBox(height: 1),
        const Icon(Icons.keyboard_arrow_down_rounded,
            size: 13, color: AppColors.tileSecondary),
        const SizedBox(height: 1),
        _LargeRangeDay(day: end.day, month: _shortMonth(end)),
      ],
    );
  }
}

// ==========================================================
// INDICAZIONE RUOLO - EFFICACI NEL MINISTERO
// ==========================================================

class _MinistryRoleBanner extends StatelessWidget {
  final Assignment assignment;

  const _MinistryRoleBanner({
    required this.assignment,
  });

  @override
  Widget build(BuildContext context) {
    final roleContext = _ministryRoleContext(assignment);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: _accentColor(context).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _accentColor(context).withValues(alpha: 0.20),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _accentColor(context).withValues(alpha: 0.13),
              shape: BoxShape.circle,
            ),
            child: Icon(
              assignment.isAssistant
                  ? Icons.people_alt_outlined
                  : Icons.person_outline_rounded,
              size: 18,
              color: _accentColor(context),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _ministryRoleLabel(assignment),
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.55,
                    color: _accentColor(context),
                  ),
                ),
                if (roleContext != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    roleContext,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: _secondaryTextColor(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================================
// CONTENUTO INCARICO
// ==========================================================

class _AssignmentContent
    extends StatelessWidget {
  final Assignment assignment;

  const _AssignmentContent({
    required this.assignment,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        if (_isMinistryPartWithAssistant(assignment)) ...[
          _MinistryRoleBanner(
            assignment: assignment,
          ),
          const SizedBox(
            height: 12,
          ),
        ],

        Text(
          assignment.displayTitle,
          style:
              TextStyle(
            fontSize: 23,
            height: 1.10,
            fontWeight:
                FontWeight.w700,
            letterSpacing:
                -0.25,
            color:
                _primaryTextColor(context),
          ),
        ),

        if (assignment
                    .displaySubtitle !=
                null &&
            assignment
                .displaySubtitle!
                .trim()
                .isNotEmpty) ...[
          const SizedBox(
            height: 5,
          ),

          Text(
            assignment
                .displaySubtitle!,
            style: TextStyle(
              fontSize: 15,
              height: 1.25,
              color:
                  _secondaryTextColor(context),
            ),
          ),
        ],

        const SizedBox(
          height: 13,
        ),

        Row(
          children: [
            const _CalendarOutlineIcon(),

            const SizedBox(
              width: 8,
            ),

            Expanded(
              child: Text(
                _periodLabel(
                  assignment,
                ),
                maxLines: 1,
                overflow:
                    TextOverflow
                        .ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.25,
                  fontWeight:
                      FontWeight.w600,
                  color:
                      _primaryTextColor(context).withValues(alpha: 0.80),
                ),
              ),
            ),
          ],
        ),

        if (assignment
            .requiresConfirmation) ...[
          const SizedBox(
            height: 14,
          ),

          _StatusRow(
            status:
                assignment.status,
          ),
        ],
      ],
    );
  }
}

// ==========================================================
// FRECCE
// ==========================================================

class _CarouselArrow
    extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CarouselArrow({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return GestureDetector(
      behavior:
          HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback
            .selectionClick();

        onTap();
      },
      child: Container(
        width: 36,
        height: 36,
        alignment:
            Alignment.center,
        decoration:
            BoxDecoration(
          color:
              _iconSurfaceColor(context),
          shape:
              BoxShape.circle,
          border:
              Border.all(
            color:
                _borderColor(context, darkAlpha: 0.11),
          ),
          boxShadow: [
            BoxShadow(
              color:
                  Colors.black
                      .withValues(
                alpha: 0.20,
              ),
              blurRadius: 9,
              offset:
                  const Offset(
                0,
                2,
              ),
            ),
          ],
        ),
        child: Icon(
          icon,
          size: 17,
          color:
              _accentColor(context),
        ),
      ),
    );
  }
}

// ==========================================================
// INDICATORE CAROUSEL
// ==========================================================

class _CarouselIndicator
    extends StatelessWidget {
  final int currentIndex;
  final int total;

  const _CarouselIndicator({
    required this.currentIndex,
    required this.total,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Row(
      mainAxisAlignment:
          MainAxisAlignment.center,
      children:
          List.generate(
        total,
        (
          index,
        ) {
          final active =
              index ==
                  currentIndex;

          return AnimatedContainer(
            duration:
                const Duration(
              milliseconds: 180,
            ),
            curve:
                Curves.easeOut,
            width:
                active
                    ? 18
                    : 6,
            height: 6,
            margin:
                const EdgeInsets
                    .symmetric(
              horizontal: 3,
            ),
            decoration:
                BoxDecoration(
              color:
                  active
                      ? AppColors
                          .confirmedDot
                      : _borderColor(context, darkAlpha: 0.18),
              borderRadius:
                  BorderRadius.circular(
                999,
              ),
            ),
          );
        },
      ),
    );
  }
}

// ==========================================================
// STATO
// ==========================================================

class _StatusRow
    extends StatelessWidget {
  final AssignmentStatus status;

  const _StatusRow({
    required this.status,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    late String label;
    late Color color;

    switch (status) {
      case AssignmentStatus.pending:
        label =
            'Da confermare';

        color =
            _isDarkTheme(context) ? AppColors.pending : const Color(0xFF5B5560);

        break;

      case AssignmentStatus.confirmed:
        label =
            'Disponibilità confermata';

        color =
            _isDarkTheme(context) ? AppColors.confirmedDot : AppColors.purple;

        break;

      case AssignmentStatus.unavailable:
        label =
            'Non disponibile';

        color =
            AppColors.unavailable;

        break;
    }

    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration:
              BoxDecoration(
            color: color,
            shape:
                BoxShape.circle,
          ),
        ),

        const SizedBox(
          width: 10,
        ),

        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              height: 1.2,
              color:
                  _primaryTextColor(context).withValues(alpha: 0.91),
            ),
          ),
        ),
      ],
    );
  }
}

// ==========================================================
// CONFERMA NON RICHIESTA
// ==========================================================

class _NoConfirmationNotice
    extends StatelessWidget {
  final String message;

  const _NoConfirmationNotice({
    required this.message,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      width:
          double.infinity,
      padding:
          const EdgeInsets
              .symmetric(
        horizontal: 14,
        vertical: 13,
      ),
      decoration:
          BoxDecoration(
        color:
            _iconSurfaceColor(context),
        borderRadius:
            BorderRadius.circular(
          16,
        ),
        border:
            Border.all(
          color:
              _borderColor(context, darkAlpha: 0.10),
        ),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Icon(
            Icons
                .info_outline_rounded,
            size: 19,
            color:
                _accentColor(context),
          ),

          const SizedBox(
            width: 10,
          ),

          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                fontWeight:
                    FontWeight.w500,
                color:
                    _secondaryTextColor(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================================
// HEADER PROSSIMI
// ==========================================================

class _UpcomingHeader
    extends StatelessWidget {
  final int total;
  final VoidCallback? onViewAll;

  const _UpcomingHeader({
    required this.total,
    required this.onViewAll,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.center,
      children: [
        const Expanded(
          child: Text(
            'I tuoi prossimi impegni',
            maxLines: 1,
            overflow:
                TextOverflow
                    .ellipsis,
            style: TextStyle(
              fontSize: 21,
              height: 1.1,
              fontWeight:
                  FontWeight.w700,
              letterSpacing:
                  -0.30,
            ),
          ),
        ),

        const SizedBox(
          width: 10,
        ),

        _UpcomingCount(
          count: total,
        ),

        if (onViewAll != null) ...[
          const SizedBox(
            width: 9,
          ),

          GestureDetector(
            behavior:
                HitTestBehavior.opaque,
            onTap:
                onViewAll,
            child:
                Padding(
              padding:
                  const EdgeInsets.symmetric(
                vertical: 7,
              ),
              child: Row(
                mainAxisSize:
                    MainAxisSize.min,
                children: [
                  Text(
                    'Visualizza tutti',
                    style:
                        TextStyle(
                      fontSize: 14,
                      color:
                          _accentColor(context),
                    ),
                  ),

                  const SizedBox(
                    width: 5,
                  ),

                  Icon(
                    CupertinoIcons
                        .chevron_right,
                    size: 13,
                    color:
                        _accentColor(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _UpcomingCount
    extends StatelessWidget {
  final int count;

  const _UpcomingCount({
    required this.count,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      constraints:
          const BoxConstraints(
        minWidth: 27,
      ),
      height: 24,
      padding:
          const EdgeInsets
              .symmetric(
        horizontal: 8,
      ),
      alignment:
          Alignment.center,
      decoration:
          BoxDecoration(
        color:
            _countBackground(context),
        borderRadius:
            BorderRadius.circular(
          999,
        ),
      ),
      child: Text(
        '$count',
        style:
            TextStyle(
          fontSize: 12,
          height: 1,
          fontWeight:
              FontWeight.w700,
          color: _countTextColor(context),
        ),
      ),
    );
  }
}

// ==========================================================
// RIGA PROSSIMO ELEMENTO
// ==========================================================

class _UpcomingItemRow
    extends StatelessWidget {
  final _HomeItem item;

  final VoidCallback?
      onTapAssignment;

  final VoidCallback?
      onDeletePersonal;

  const _UpcomingItemRow({
    required this.item,
    required this.onTapAssignment,
    required this.onDeletePersonal,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    if (item.isPersonal) {
      return _UpcomingPersonalRow(
        event:
            item.personalEvent!,
        onDelete:
            onDeletePersonal!,
      );
    }

    return _UpcomingAssignmentRow(
      assignment:
          item.assignment!,
      onTap:
          onTapAssignment!,
    );
  }
}

// ==========================================================
// RIGA INCARICO CONGREGAZIONE
// ==========================================================

class _UpcomingAssignmentRow
    extends StatelessWidget {
  final Assignment assignment;
  final VoidCallback onTap;

  const _UpcomingAssignmentRow({
    required this.assignment,
    required this.onTap,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final confirmed =
        assignment.status ==
            AssignmentStatus.confirmed;

    return GestureDetector(
      behavior:
          HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback
            .selectionClick();

        onTap();
      },
      child: Container(
        constraints:
            const BoxConstraints(
          minHeight: 72,
        ),
        padding:
            const EdgeInsets
                .symmetric(
          vertical: 14,
        ),
        decoration:
            BoxDecoration(
          border: Border(
            bottom:
                BorderSide(
              color:
                  _borderColor(context, darkAlpha: 0.10),
            ),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 52,
              child:
                  _UpcomingDateLabel(
                date:
                    assignment.date,
                endDate:
                    assignment.endDate,
              ),
            ),

            const SizedBox(
              width: 15,
            ),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                children: [
                  Text(
                    assignment
                        .displayTitle,
                    maxLines: 1,
                    overflow:
                        TextOverflow
                            .ellipsis,
                    style:
                        const TextStyle(
                      fontSize: 18,
                      fontWeight:
                          FontWeight.w600,
                    ),
                  ),

                  if (_isMinistryPartWithAssistant(assignment)) ...[
                    const SizedBox(
                      height: 4,
                    ),

                    Text(
                      _compactMinistryRoleText(assignment),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: _accentColor(context),
                      ),
                    ),
                  ],

                  const SizedBox(
                    height: 5,
                  ),

                  Text(
                    _periodLabel(
                      assignment,
                    ),
                    style:
                        TextStyle(
                      fontSize: 14,
                      color:
                          _secondaryTextColor(context),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(
              width: 10,
            ),

            Icon(
              CupertinoIcons
                  .chevron_right,
              size: 17,
              color:
                  assignment
                              .requiresConfirmation &&
                          confirmed
                      ? _accentColor(context)
                      : _secondaryTextColor(context).withValues(alpha: 0.65),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================================
// RIGA IMPEGNO PERSONALE
// ==========================================================

class _UpcomingPersonalRow
    extends StatelessWidget {
  final PersonalEvent event;
  final VoidCallback onDelete;

  const _UpcomingPersonalRow({
    required this.event,
    required this.onDelete,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      constraints:
          const BoxConstraints(
        minHeight: 78,
      ),
      padding:
          const EdgeInsets
              .symmetric(
        vertical: 13,
      ),
      decoration:
          BoxDecoration(
        border: Border(
          bottom:
              BorderSide(
            color:
                _borderColor(context, darkAlpha: 0.10),
          ),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child:
                _UpcomingDateLabel(
              date:
                  event.date,
            ),
          ),

          const SizedBox(
            width: 15,
          ),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  event.name,
                  maxLines: 1,
                  overflow:
                      TextOverflow
                          .ellipsis,
                  style:
                      const TextStyle(
                    fontSize: 18,
                    fontWeight:
                        FontWeight.w600,
                  ),
                ),

                const SizedBox(
                  height: 4,
                ),

                Text(
                  'Impegno personale',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight:
                        FontWeight.w600,
                    color:
                        _accentColor(context),
                  ),
                ),

                if (event.assignment !=
                        null &&
                    event.assignment!
                        .trim()
                        .isNotEmpty) ...[
                  const SizedBox(
                    height: 4,
                  ),

                  Text(
                    event.assignment!,
                    maxLines: 1,
                    overflow:
                        TextOverflow
                            .ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color:
                          _secondaryTextColor(context),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(
            width: 6,
          ),

          IconButton(
            tooltip:
                'Elimina impegno personale',
            onPressed:
                onDelete,
            icon: const Icon(
              Icons
                  .delete_outline_rounded,
              size: 20,
              color: Color(
                0xFFD48A8A,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================================
// DATA PICCOLA ELENCHI
// ==========================================================

class _UpcomingDateLabel
    extends StatelessWidget {
  final DateTime date;
  final DateTime? endDate;

  const _UpcomingDateLabel({
    required this.date,
    this.endDate,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final hasInterval =
        endDate != null &&
        !_sameDay(
          date,
          endDate!,
        );

    if (!hasInterval) {
      return Column(
        mainAxisAlignment:
            MainAxisAlignment.center,
        children: [
          Text(
            '${date.day}',
            style:
                const TextStyle(
              fontSize: 25,
              height: 1,
              fontWeight:
                  FontWeight.w700,
            ),
          ),

          const SizedBox(
            height: 5,
          ),

          Text(
            _shortMonth(
              date,
            ),
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1.2,
              color:
                  _secondaryTextColor(context),
            ),
          ),
        ],
      );
    }

    if (date.month ==
            endDate!.month &&
        date.year ==
            endDate!.year) {
      return Column(
        mainAxisAlignment:
            MainAxisAlignment.center,
        children: [
          FittedBox(
            child: Text(
              '${date.day}–${endDate!.day}',
              style:
                  const TextStyle(
                fontSize: 18,
                fontWeight:
                    FontWeight.w700,
              ),
            ),
          ),

          const SizedBox(
            height: 5,
          ),

          Text(
            _shortMonth(
              date,
            ),
            style: TextStyle(
              fontSize: 10,
              color:
                  _secondaryTextColor(context),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisAlignment:
          MainAxisAlignment.center,
      children: [
        Text(
          '${date.day} ${_shortMonth(date)}',
          style:
              const TextStyle(
            fontSize: 10,
            fontWeight:
                FontWeight.w700,
          ),
        ),

        const SizedBox(
          height: 4,
        ),

        Text(
          '${endDate!.day} ${_shortMonth(endDate!)}',
          style: TextStyle(
            fontSize: 10,
            color:
                _secondaryTextColor(context),
          ),
        ),
      ],
    );
  }
}

// ==========================================================
// NESSUN IMPEGNO
// ==========================================================

class _NoAssignmentCard
    extends StatelessWidget {
  const _NoAssignmentCard();

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      width:
          double.infinity,
      padding:
          const EdgeInsets
              .symmetric(
        horizontal: 18,
        vertical: 22,
      ),
      decoration:
          BoxDecoration(
        color:
            _surfaceColor(context),
        borderRadius:
            BorderRadius.circular(
          22,
        ),
        border:
            Border.all(
          color:
              _borderColor(context),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration:
                BoxDecoration(
              color:
                  _iconSurfaceColor(context),
              borderRadius:
                  BorderRadius.circular(
                13,
              ),
            ),
            child:
                Icon(
              CupertinoIcons
                  .check_mark,
              size: 19,
              color:
                  _accentColor(context),
            ),
          ),

          const SizedBox(
            width: 13,
          ),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tutto libero',
                  style:
                      TextStyle(
                    fontSize: 16,
                    fontWeight:
                        FontWeight.w600,
                  ),
                ),

                const SizedBox(
                  height: 4,
                ),

                Text(
                  'Non hai impegni in programma.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color:
                        _secondaryTextColor(context),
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

class _NoUpcoming
    extends StatelessWidget {
  const _NoUpcoming();

  @override
  Widget build(
    BuildContext context,
  ) {
    return Padding(
      padding:
          const EdgeInsets
              .symmetric(
        vertical: 20,
      ),
      child: Text(
        'Nessun altro impegno in programma.',
        style: TextStyle(
          fontSize: 14,
          color:
              _secondaryTextColor(context),
        ),
      ),
    );
  }
}

// ==========================================================
// TUTTI GLI IMPEGNI
// ==========================================================

class _AllCommitmentsScreen
    extends StatefulWidget {
  const _AllCommitmentsScreen();

  @override
  State<_AllCommitmentsScreen>
      createState() =>
          _AllCommitmentsScreenState();
}

class _AllCommitmentsScreenState
    extends State<
        _AllCommitmentsScreen> {
  Timer? _midnightTimer;

  @override
  void initState() {
    super.initState();

    _scheduleMidnightRefresh();
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();

    final now =
        DateTime.now();

    final nextMidnight =
        DateTime(
      now.year,
      now.month,
      now.day + 1,
    );

    _midnightTimer =
        Timer(
      nextMidnight.difference(
            now,
          ) +
          const Duration(
            seconds: 1,
          ),
      () {
        if (!mounted) {
          return;
        }

        setState(
          () {},
        );

        _scheduleMidnightRefresh();
      },
    );
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();

    super.dispose();
  }

  List<_HomeItem> _items(
    AppState state,
  ) {
    final now =
        DateTime.now();

    final result =
        <_HomeItem>[];

    for (final assignment
        in state.upcomingAssignments) {
      if (!_assignmentExpired(
        assignment,
        now,
      )) {
        result.add(
          _HomeItem.assignment(
            assignment,
          ),
        );
      }
    }

    for (final event
        in state.upcomingPersonalEvents) {
      if (!_personalEventExpired(
        event,
        now,
      )) {
        result.add(
          _HomeItem.personal(
            event,
          ),
        );
      }
    }

    result.sort(
      (
        a,
        b,
      ) {
        final dateComparison =
            a
                .relevantDate(
                  now,
                )
                .compareTo(
                  b.relevantDate(
                    now,
                  ),
                );

        if (dateComparison != 0) {
          return dateComparison;
        }

        if (a.isPersonal != b.isPersonal) {
          return a.isPersonal ? 1 : -1;
        }

        if (a.assignment != null &&
            b.assignment != null) {
          return a.assignment!.time.compareTo(
            b.assignment!.time,
          );
        }

        return 0;
      },
    );

    return result;
  }

  Future<void> _delete(
    PersonalEvent event,
  ) async {
    final removed =
        await _deletePersonalEvent(
      context,
      event,
    );

    if (mounted &&
        removed) {
      setState(
        () {},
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

    final items =
        _items(
      state,
    );

    return Scaffold(
      backgroundColor:
          _pageBackground(context),
      body: SafeArea(
        child:
            SingleChildScrollView(
          physics:
              const BouncingScrollPhysics(),
          padding:
              const EdgeInsets
                  .fromLTRB(
            22,
            18,
            22,
            30,
          ),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              CupertinoButton(
                padding:
                    EdgeInsets.zero,
                onPressed: () {
                  Navigator.pop(
                    context,
                  );
                },
                child:
                    Row(
                  mainAxisSize:
                      MainAxisSize.min,
                  children: [
                    Icon(
                      CupertinoIcons
                          .chevron_left,
                      size: 17,
                      color:
                          _accentColor(context),
                    ),

                    const SizedBox(
                      width: 3,
                    ),

                    Text(
                      'Indietro',
                      style:
                          TextStyle(
                        color:
                            _accentColor(context),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(
                height: 16,
              ),

              const Text(
                'Tutti gli impegni',
                style: TextStyle(
                  fontSize: 27,
                  fontWeight:
                      FontWeight.w700,
                ),
              ),

              const SizedBox(
                height: 10,
              ),

              if (items.isEmpty)
                const _NoUpcoming()
              else
                for (final item
                    in items)
                  _UpcomingItemRow(
                    item: item,
                    onTapAssignment:
                        item.assignment ==
                                null
                            ? null
                            : () {
                                Navigator.of(
                                  context,
                                ).push(
                                  CupertinoPageRoute(
                                    builder:
                                        (_) =>
                                            AssignmentDetailScreen(
                                      assignmentId:
                                          item.assignment!
                                              .id,
                                    ),
                                  ),
                                );
                              },
                    onDeletePersonal:
                        item.personalEvent ==
                                null
                            ? null
                            : () {
                                _delete(
                                  item.personalEvent!,
                                );
                              },
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// ICONA CALENDARIO
// ==========================================================

class _CalendarOutlineIcon
    extends StatelessWidget {
  const _CalendarOutlineIcon();

  @override
  Widget build(
    BuildContext context,
  ) {
    return SizedBox(
      width: 18,
      height: 18,
      child:
          CustomPaint(
        painter:
            _CalendarPainter(
          color: _primaryTextColor(context).withValues(alpha: 0.78),
        ),
      ),
    );
  }
}

class _CalendarPainter
    extends CustomPainter {
  final Color color;

  const _CalendarPainter({
    required this.color,
  });

  @override
  void paint(
    Canvas canvas,
    Size size,
  ) {
    final paint =
        Paint()
          ..color = color
          ..style =
              PaintingStyle.stroke
          ..strokeWidth =
              1.5
          ..strokeCap =
              StrokeCap.round
          ..strokeJoin =
              StrokeJoin.round;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(
          1.5,
          3.75,
          15,
          12.75,
        ),
        const Radius.circular(
          1.5,
        ),
      ),
      paint,
    );

    canvas.drawLine(
      const Offset(
        6,
        2.25,
      ),
      const Offset(
        6,
        5.25,
      ),
      paint,
    );

    canvas.drawLine(
      const Offset(
        12,
        2.25,
      ),
      const Offset(
        12,
        5.25,
      ),
      paint,
    );

    canvas.drawLine(
      const Offset(
        1.5,
        7.5,
      ),
      const Offset(
        16.5,
        7.5,
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(
    covariant _CalendarPainter
        oldDelegate,
  ) {
    return oldDelegate.color != color;
  }
}

/// Giorno grande con sigla mese, usato nei turni tra due mesi.
class _LargeRangeDay extends StatelessWidget {
  final int day;
  final String month;
  const _LargeRangeDay({required this.day, required this.month});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$day', style: const TextStyle(
          fontSize: 27, height: 1, fontWeight: FontWeight.w800,
          letterSpacing: -0.7, color: AppColors.tileText,
        )),
        const SizedBox(width: 2),
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text(month, style: const TextStyle(
            fontSize: 9, height: 1, fontWeight: FontWeight.w800,
            color: AppColors.tileSecondary,
          )),
        ),
      ],
    );
  }
}
