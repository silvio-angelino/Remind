import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/assignment.dart';
import '../models/personal_event.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../widgets/assignment_answer.dart';
import '../widgets/role_subtitle.dart';
import '../widgets/common.dart';

import '../utils/date_labels.dart';
import 'assignment_detail_screen.dart';

bool _isDarkTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _pageBackground(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor;

Color _surfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.surface : const Color(0xFFFFFFFF);

// Il foglio di calendario dell'impegno principale: bianco nel tema
// scuro, lilla chiarissimo nel tema chiaro (sul bianco della scheda
// un foglio bianco non si vedrebbe).
// Riquadro della data: lilla chiaro nel tema chiaro, viola tenue nel
// tema scuro (un riquadro bianco sarebbe il punto più luminoso).
Color _dateTileColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFF3B3245) : AppColors.tile;

Color _dateTileTextColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFFF1E6F8) : AppColors.tileText;

Color _dateTileSecondaryColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.tileSecondary;

Color _primaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? Colors.white : const Color(0xFF241F27);

Color _secondaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF726B76);

Color _accentColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;

BoxDecoration _elevatedCardDecoration(
  BuildContext context, {
  double radius = kCardRadius,
}) {
  return cardDecoration(context, radius: radius);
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

String _prettyDate(DateTime date) {
  return '${_weekdays[date.weekday - 1]} '
      '${date.day} '
      '${_months[date.month - 1]}';
}

String _shortMonth(DateTime date) {
  return _months[date.month - 1].substring(0, 3).toUpperCase();
}

String _shortWeekday(DateTime date) {
  return _weekdays[date.weekday - 1].substring(0, 3).toUpperCase();
}

bool _sameDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

DateTime _dayOnly(DateTime date) {
  return DateTime(date.year, date.month, date.day);
}

bool _assignmentExpired(Assignment assignment, DateTime now) {
  final today = _dayOnly(now);

  final lastDay = _dayOnly(assignment.endDate ?? assignment.date);

  return lastDay.isBefore(today);
}

bool _personalEventExpired(PersonalEvent event, DateTime now) {
  return _dayOnly(event.date).isBefore(_dayOnly(now));
}

DateTime _assignmentRelevantDate(Assignment assignment, DateTime now) {
  final today = _dayOnly(now);

  final start = _dayOnly(assignment.date);

  final end = _dayOnly(assignment.endDate ?? assignment.date);

  final activeInterval = !today.isBefore(start) && !today.isAfter(end);

  return activeInterval ? today : start;
}

/// "oggi", "domani" o "quel giorno", per le frasi delle schede.
String _dayWord(DateTime date, DateTime now) {
  final days = daysUntil(date, now);
  if (days == 0) {
    return 'oggi';
  }
  if (days == 1) {
    return 'domani';
  }
  return 'quel giorno';
}

String _capitalized(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// Gli altri impegni dello stesso giorno (o della stessa settimana,
/// per le pulizie), per accorgersi subito delle sovrapposizioni.
String? _alsoThatDayText(Assignment assignment, AppState state, DateTime now) {
  final others = state.otherCommitmentsFor(assignment);
  if (others.isEmpty) {
    return null;
  }

  final end = assignment.endDate;
  final String when;
  if (end != null && !_sameDay(assignment.date, end)) {
    final today = DateTime(now.year, now.month, now.day);
    final first = DateTime(
      assignment.date.year,
      assignment.date.month,
      assignment.date.day,
    );
    final last = DateTime(end.year, end.month, end.day);
    when = !today.isBefore(first) && !today.isAfter(last)
        ? 'Questa settimana'
        : 'Quella settimana';
  } else {
    when = _capitalized(_dayWord(assignment.date, now));
  }

  return others.length == 1
      ? '$when hai anche: ${others.first}'
      : '$when hai anche altri ${others.length} impegni';
}

String _periodLabel(Assignment assignment) {
  final start = assignment.date;

  final end = assignment.endDate;

  if (end == null || _sameDay(start, end)) {
    final time = assignment.timeRange;
    return time.isEmpty ? _prettyDate(start) : '${_prettyDate(start)} · $time';
  }

  // I servizi della settimana, come nella scheda in alto:
  // "Settimana dal 30 novembre al 6 dicembre" (pulizie),
  // "Settimana del 30 novembre" (uscieri, microfoni, audio e video).
  if (assignment.isCleaning) {
    return assignment.weekRangeLabel;
  }
  if (assignment.isWeeklyDuty) {
    return assignment.weekLabel;
  }

  // Gli impegni in arrivo sono tutti entro l'anno: l'anno non serve.
  // Giorno e mese restano sulla stessa riga.
  const nbsp = '\u00A0';
  if (start.year == end.year && start.month == end.month) {
    return '${start.day}–${end.day}$nbsp${_months[start.month - 1]}';
  }
  return '${start.day}$nbsp${_months[start.month - 1]} – '
      '${end.day}$nbsp${_months[end.month - 1]}';
}

// ==========================================================
// IMPEGNI PRINCIPALI
//
// Sono gli impegni del primo giorno utile. I servizi di tutta la
// settimana (pulizie, audio/video, microfonisti, uscieri) stanno
// insieme agli incarichi di quella settimana, ma sempre dopo: prima
// l'incarico del giorno (parte, presidente, preghiera...), poi gli
// impegni personali, per ultimi i servizi della settimana. Per vederli
// si scorre.
// ==========================================================

List<_HomeItem> _mainItemsFor(List<_HomeItem> items, DateTime now) {
  if (items.isEmpty) {
    return [];
  }

  // Servizio di tutta la settimana: pulizie, audio/video, microfoni...
  bool isCleaning(_HomeItem item) => item.assignment?.isMultiDay ?? false;

  bool isHallAssignment(_HomeItem item) =>
      item.assignment != null && !isCleaning(item);

  bool within(DateTime day, Assignment period) {
    final start = _dayOnly(period.date);
    final end = _dayOnly(period.endDate ?? period.date);
    return !day.isBefore(start) && !day.isAfter(end);
  }

  final firstDay = items.first.relevantDate(now);
  final main = items
      .where((item) => _sameDay(item.relevantDate(now), firstDay))
      .toList();

  // Pulizie che comprendono il giorno di un incarico in sala.
  for (final item in items) {
    if (main.contains(item) || !isCleaning(item)) {
      continue;
    }
    final covers = main.any(
      (other) =>
          isHallAssignment(other) &&
          within(other.relevantDate(now), item.assignment!),
    );
    if (covers) {
      main.add(item);
    }
  }

  // Incarichi in sala nella stessa settimana delle pulizie.
  final cleanings = main
      .where(isCleaning)
      .map((item) => item.assignment!)
      .toList();
  if (cleanings.isNotEmpty) {
    for (final item in items) {
      if (main.contains(item) || !isHallAssignment(item)) {
        continue;
      }
      final day = item.relevantDate(now);
      if (cleanings.any((cleaning) => within(day, cleaning))) {
        main.add(item);
      }
    }
  }

  int rank(_HomeItem item) {
    if (isHallAssignment(item)) {
      return 0;
    }
    return item.isPersonal ? 1 : 2;
  }

  main.sort((a, b) {
    final byRank = rank(a).compareTo(rank(b));
    if (byRank != 0) {
      return byRank;
    }
    final byDate = a.relevantDate(now).compareTo(b.relevantDate(now));
    if (byDate != 0) {
      return byDate;
    }
    if (a.assignment != null && b.assignment != null) {
      return a.assignment!.time.compareTo(b.assignment!.time);
    }
    return 0;
  });

  return main;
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

  const _HomeItem.assignment(Assignment value)
    : assignment = value,
      personalEvent = null;

  const _HomeItem.personal(PersonalEvent value)
    : assignment = null,
      personalEvent = value;

  bool get isPersonal => personalEvent != null;

  String get key {
    if (personalEvent != null) {
      return 'personal-${personalEvent!.id}';
    }

    return 'assignment-${assignment!.id}';
  }

  DateTime relevantDate(DateTime now) {
    if (personalEvent != null) {
      return _dayOnly(personalEvent!.date);
    }

    return _assignmentRelevantDate(assignment!, now);
  }
}

/// Tutti gli impegni da oggi in poi, dal più vicino. Nello stesso giorno
/// vengono prima gli incarichi (in ordine di orario), poi gli impegni
/// personali e per ultimi i servizi di tutta la settimana.
List<_HomeItem> _homeItems(AppState state, DateTime now) {
  int rank(_HomeItem item) => item.isPersonal
      ? 1
      : item.assignment!.isMultiDay
      ? 2
      : 0;
  final items = <_HomeItem>[
    for (final assignment in state.upcomingAssignments)
      if (!_assignmentExpired(assignment, now))
        _HomeItem.assignment(assignment),
    for (final event in state.upcomingPersonalEvents)
      if (!_personalEventExpired(event, now)) _HomeItem.personal(event),
  ];

  items.sort((a, b) {
    final byDate = a.relevantDate(now).compareTo(b.relevantDate(now));
    if (byDate != 0) {
      return byDate;
    }
    final byRank = rank(a).compareTo(rank(b));
    if (byRank != 0) {
      return byRank;
    }
    if (a.assignment != null && b.assignment != null) {
      return a.assignment!.time.compareTo(b.assignment!.time);
    }
    return 0;
  });

  return items;
}

// ==========================================================
// ELIMINAZIONE IMPEGNO PERSONALE
// ==========================================================

/// Chiede conferma ed elimina un impegno personale (dalla Home, da
/// «Tutti gli impegni» e dal Calendario). Vero se è stato eliminato.
Future<bool> confirmPersonalEventDeletion(
  BuildContext context,
  PersonalEvent event,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: _surfaceColor(context),
        title: const Text(
          'Eliminare questo impegno?',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        content: Text(
          // Un impegno che si ripete è uno solo: sparisce da tutti i giorni.
          event.repetition.trim().isEmpty || event.repetition == 'Mai'
              ? '“${event.name}” verrà eliminato dai tuoi impegni personali.'
              : '“${event.name}” verrà eliminato, con tutte le sue ripetizioni.',
          style: TextStyle(color: _secondaryTextColor(context), height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            style: FilledButton.styleFrom(
              backgroundColor: kDestructiveButtonColor,
              foregroundColor: Colors.white,
            ),
            child: const Text('Elimina'),
          ),
        ],
      );
    },
  );

  if (confirmed != true || !context.mounted) {
    return false;
  }

  try {
    await AppScope.of(context).deletePersonalEvent(event.id);

    if (!context.mounted) {
      return true;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Impegno personale eliminato.')),
    );

    return true;
  } catch (error) {
    if (!context.mounted) {
      return false;
    }

    showFriendlyErrorSnackBar(
      context,
      error,
      fallback: 'Non è stato possibile eliminare l’impegno. Riprova.',
    );

    return false;
  }
}

// ==========================================================
// HOME
// ==========================================================

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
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

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        return;
      }

      await AppScope.of(context).loadPersonalEvents(silent: true);
    });
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();

    final now = DateTime.now();

    final nextMidnight = DateTime(now.year, now.month, now.day + 1);

    _midnightTimer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      () {
        if (!mounted) {
          return;
        }

        setState(() {
          _currentItem = 0;
        });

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

  void _openAssignment(Assignment assignment) {
    HapticFeedback.selectionClick();

    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => AssignmentDetailScreen(assignmentId: assignment.id),
      ),
    );
  }

  Future<void> _removePersonalEvent(PersonalEvent event) async {
    final removed = await confirmPersonalEventDeletion(context, event);

    if (!mounted || !removed) {
      return;
    }

    setState(() {
      _currentItem = 0;
    });
  }

  Future<void> _refreshHome() async {
    final state = AppScope.of(context);

    try {
      await Future.wait([
        state.loadMyAssignments(silent: true),
        state.loadPersonalEvents(silent: true),
      ]);
    } catch (_) {
      // Restano i dati già mostrati.
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _currentItem = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);

    final now = DateTime.now();

    final items = _homeItems(state, now);

    final mainItems = _mainItemsFor(items, now);

    final mainItemKeys = mainItems.map((item) => item.key).toSet();

    final upcomingItems = items
        .where((item) => !mainItemKeys.contains(item.key))
        .toList();

    final visibleUpcoming = upcomingItems.take(6).toList();

    final showViewAll = upcomingItems.length > 6;

    if (mainItems.length <= 1 && _currentItem != 0) {
      _currentItem = 0;
    }

    if (mainItems.isNotEmpty && _currentItem >= mainItems.length) {
      _currentItem = 0;
    }

    return Scaffold(
      backgroundColor: _pageBackground(context),
      body: Stack(
        children: [
          PullStretchFill(controller: _homeScrollController),
          RefreshIndicator(
            onRefresh: _refreshHome,
            color: AppColors.purple,
            backgroundColor: Colors.white,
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
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: double.infinity,
                        color: AppColors.purple,
                        padding: const EdgeInsets.fromLTRB(24, 30, 24, 28),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (firstNameOf(state.name).isNotEmpty) ...[
                                    Text(
                                      greetingFor(now),
                                      style: TextStyle(
                                        fontSize: 15,
                                        height: 1.2,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.white.withValues(
                                          alpha: 0.85,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                  ],
                                  Text(
                                    firstNameOf(state.name).isEmpty
                                        ? greetingFor(now)
                                        : firstNameOf(state.name),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 31,
                                      height: 1.04,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.6,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  // Senza connessione lo dice qui, al posto della
                                  // congregazione: i dati sono quelli salvati.
                                  Text(
                                    state.offlineSince != null
                                        ? offlineLabel(
                                            state.offlineSince!,
                                            now,
                                            serviceDown: state.serviceDown,
                                          )
                                        : 'Congregazione di ${state.congregation}',
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      height: 1.25,
                                      fontWeight: state.offlineSince == null
                                          ? FontWeight.w400
                                          : FontWeight.w600,
                                      color: Colors.white.withValues(
                                        alpha: state.offlineSince == null
                                            ? 0.82
                                            : 0.92,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(width: 12),

                            _TodayBadge(date: now),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      22,
                      26,
                      22,
                      38 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _MainSectionHeader(
                          count: mainItems.length,
                          index: _currentItem,
                          date: mainItems.isEmpty
                              ? null
                              : mainItems[_currentItem].relevantDate(now),
                          now: now,
                        ),

                        const SizedBox(height: 16),

                        if (mainItems.isEmpty)
                          _NoAssignmentCard(missing: state.assignmentsMissing)
                        else
                          _MainCommitmentCarousel(
                            items: mainItems,
                            index: _currentItem,
                            onIndexChanged: (index) {
                              setState(() {
                                _currentItem = index;
                              });
                            },
                            onOpenAssignment: _openAssignment,
                            onDeletePersonal: _removePersonalEvent,
                          ),

                        // Se gli incarichi non sono arrivati lo dice già la
                        // scheda qui sopra.
                        if (mainItems.isNotEmpty ||
                            !state.assignmentsMissing) ...[
                          const SizedBox(height: 31),

                          _UpcomingHeader(
                            total: upcomingItems.length,
                            onViewAll: showViewAll
                                ? () {
                                    HapticFeedback.selectionClick();

                                    Navigator.of(context).push(
                                      CupertinoPageRoute(
                                        builder: (_) =>
                                            const _AllCommitmentsScreen(),
                                      ),
                                    );
                                  }
                                : null,
                          ),

                          const SizedBox(height: 3),

                          if (upcomingItems.isEmpty)
                            _NoUpcoming(missing: state.assignmentsMissing)
                          else
                            _GroupedList(
                              children: [
                                for (final item in visibleUpcoming)
                                  _UpcomingItemRow(
                                    item: item,
                                    onTapAssignment: item.assignment == null
                                        ? null
                                        : () {
                                            _openAssignment(item.assignment!);
                                          },
                                    onDeletePersonal: item.personalEvent == null
                                        ? null
                                        : () {
                                            _removePersonalEvent(
                                              item.personalEvent!,
                                            );
                                          },
                                  ),
                              ],
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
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
    final weekday = _weekdays[date.weekday - 1].toLowerCase();
    final month = _months[date.month - 1];

    // Piccolo foglio di calendario: giorno della settimana, numero
    // grande e mese.
    return Semantics(
      label: 'Oggi è $weekday ${date.day} $month',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 58),
        padding: const EdgeInsets.fromLTRB(11, 7, 11, 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(kCardRadius),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _shortWeekday(date),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 11.5,
                height: 1.1,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${date.day}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                height: 1.05,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              _shortMonth(date),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 11.5,
                height: 1.1,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================================
// HEADER PROSSIMO IMPEGNO
// ==========================================================

class _MainSectionHeader extends StatelessWidget {
  final int count;
  final int index;
  final DateTime? date;
  final DateTime now;

  const _MainSectionHeader({
    required this.count,
    required this.index,
    required this.date,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final multiple = count > 1;

    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    multiple ? 'Prossimi impegni' : 'Prossimo impegno',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 20,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: _primaryTextColor(context),
                    ),
                  ),
                ),
              ),
              if (multiple) ...[
                const SizedBox(width: 8),
                Semantics(
                  label: 'Impegno ${index + 1} di $count',
                  excludeSemantics: true,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Container(
                      key: ValueKey(index),
                      height: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _accentColor(context).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${index + 1}/$count',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          color: _accentColor(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (date != null)
          Padding(
            padding: const EdgeInsets.only(left: 10),
            child: _RelativeDayPill(
              label: relativeDayLabel(date!, now),
              highlight: daysUntil(date!, now) <= 1,
            ),
          ),
      ],
    );
  }
}

// ==========================================================
// CONTO ALLA ROVESCIA ("Oggi", "Domani", "Tra 3 giorni")
// ==========================================================

class _RelativeDayPill extends StatelessWidget {
  final String label;
  final bool highlight;

  const _RelativeDayPill({required this.label, required this.highlight});

  @override
  Widget build(BuildContext context) {
    // Testo semplice, come la data accanto a un titolo
    // nelle app di sistema: niente capsula colorata.
    return Text(
      label,
      style: TextStyle(
        fontSize: 15,
        fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
        color: _accentColor(context),
      ),
    );
  }
}

// ==========================================================
// AREA PRINCIPALE
// ==========================================================

// Più impegni principali (stesso giorno, oppure incarico e pulizie
// nella stessa settimana): le schede scorrono con il dito, hanno
// tutte la stessa altezza e sotto ci sono puntini e azioni
// dell'impegno visibile.
class _MainCommitmentCarousel extends StatefulWidget {
  final List<_HomeItem> items;
  final int index;
  final ValueChanged<int> onIndexChanged;
  final ValueChanged<Assignment> onOpenAssignment;
  final ValueChanged<PersonalEvent> onDeletePersonal;

  const _MainCommitmentCarousel({
    required this.items,
    required this.index,
    required this.onIndexChanged,
    required this.onOpenAssignment,
    required this.onDeletePersonal,
  });

  @override
  State<_MainCommitmentCarousel> createState() =>
      _MainCommitmentCarouselState();
}

class _MainCommitmentCarouselState extends State<_MainCommitmentCarousel> {
  // Margine laterale della Home: le schede scorrono fino al bordo.
  static const double _sideInset = 22;

  late final PageController _controller = PageController(
    initialPage: widget.index,
  );

  @override
  void didUpdateWidget(covariant _MainCommitmentCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Se la Home riparte dal primo impegno (aggiornamento,
    // eliminazione...), anche le schede tornano alla prima.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) {
        return;
      }
      final page = _controller.page?.round();
      if (page != null && page != widget.index) {
        _controller.jumpToPage(widget.index);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _card(_HomeItem item) {
    if (item.isPersonal) {
      return _PersonalEventMainCard(
        key: ValueKey(item.key),
        event: item.personalEvent!,
      );
    }

    return Pressable(
      key: ValueKey(item.key),
      onTap: () => widget.onOpenAssignment(item.assignment!),
      child: _AssignmentMainCard(assignment: item.assignment!),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final index = widget.index.clamp(0, items.length - 1);
    final item = items[index];
    final multiple = items.length > 1;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!multiple)
          _card(item)
        else
          Stack(
            clipBehavior: Clip.none,
            children: [
              // Copie invisibili: danno alla striscia l'altezza della
              // scheda più alta, così tutte hanno la stessa misura.
              for (final other in items)
                Visibility(
                  visible: false,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: _card(other),
                ),
              Positioned(
                top: 0,
                bottom: 0,
                left: -_sideInset,
                right: -_sideInset,
                child: PageView.builder(
                  controller: _controller,
                  itemCount: items.length,
                  onPageChanged: (page) {
                    HapticFeedback.selectionClick();
                    widget.onIndexChanged(page);
                  },
                  itemBuilder: (context, page) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _sideInset,
                      ),
                      child: _card(items[page]),
                    );
                  },
                ),
              ),
            ],
          ),
        if (multiple) ...[
          const SizedBox(height: 10),
          _CarouselDots(
            count: items.length,
            current: index,
            onSelect: (page) {
              _controller.animateToPage(
                page,
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
              );
            },
          ),
        ],
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: KeyedSubtree(
            key: ValueKey(item.key),
            child: item.isPersonal
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _NoConfirmationNotice(
                        icon: Icons.lock_outline_rounded,
                        message: 'Lo vedi solo tu e non serve confermarlo.',
                      ),
                      const SizedBox(height: 5),
                      _DeletePersonalButton(
                        onTap: () =>
                            widget.onDeletePersonal(item.personalEvent!),
                      ),
                    ],
                  )
                : _AssignmentActions(assignment: item.assignment!),
          ),
        ),
      ],
    );
  }
}

/// Puntini sotto le schede: quello attivo è allungato. Si possono
/// anche toccare per passare a un'altra scheda.
class _CarouselDots extends StatelessWidget {
  final int count;
  final int current;
  final ValueChanged<int> onSelect;

  const _CarouselDots({
    required this.count,
    required this.current,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Impegno ${current + 1} di $count',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(count, (index) {
          final active = index == current;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onSelect(index),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                width: active ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active
                      ? _accentColor(context)
                      : _secondaryTextColor(context).withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ==========================================================
// CARD INCARICO CONGREGAZIONE
// ==========================================================

class _AssignmentMainCard extends StatelessWidget {
  final Assignment assignment;

  const _AssignmentMainCard({required this.assignment});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: _elevatedCardDecoration(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AssignmentDateTile(assignment: assignment),

          const SizedBox(width: 16),

          Expanded(child: _AssignmentContent(assignment: assignment)),
        ],
      ),
    );
  }
}

// ==========================================================
// CARD IMPEGNO PERSONALE
// ==========================================================

class _PersonalEventMainCard extends StatelessWidget {
  final PersonalEvent event;

  const _PersonalEventMainCard({super.key, required this.event});

  /// Incarichi della congregazione nello stesso giorno, per accorgersi
  /// subito delle sovrapposizioni. Restano fuori quelli di più giorni
  /// (le pulizie) e quelli per cui hai già detto che non puoi.
  static List<Assignment> _sameDayAssignments(
    BuildContext context,
    DateTime date,
  ) {
    return AppScope.of(context).assignments.where((assignment) {
      final end = assignment.endDate;
      final multiDay = end != null && !_sameDay(assignment.date, end);
      return !multiDay &&
          assignment.status != AssignmentStatus.unavailable &&
          _sameDay(assignment.date, date);
    }).toList();
  }

  static String _sameDayText(List<Assignment> sameDay, DateTime date) {
    final when = _dayWord(date, DateTime.now());
    final whenCapitalized = _capitalized(when);

    if (sameDay.isEmpty) {
      return 'Nessun incarico $when';
    }
    if (sameDay.length > 1) {
      return '$whenCapitalized hai anche ${sameDay.length} incarichi';
    }

    final assignment = sameDay.first;
    final time = assignment.time.trim();
    final start = time.length >= 5 ? time.substring(0, 5) : time;
    // Come nelle altre schede: "Domani hai anche: Microfonista alle 19:00".
    return start.isEmpty
        ? '$whenCapitalized hai anche: ${assignment.displayTitle}'
        : '$whenCapitalized hai anche: ${assignment.displayTitle} alle $start';
  }

  @override
  Widget build(BuildContext context) {
    final note = event.assignment?.trim() ?? '';
    final repetition = event.repetition.trim();
    final repeats = repetition.isNotEmpty && repetition != 'Mai';
    final sameDay = _sameDayAssignments(context, event.date);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: _elevatedCardDecoration(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PersonalDateTile(date: event.date),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Cosa
                Text(
                  event.name,
                  style: TextStyle(
                    fontSize: 22,
                    height: 1.12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.25,
                    color: _primaryTextColor(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Impegno personale',
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.25,
                    color: _secondaryTextColor(context),
                  ),
                ),
                const SizedBox(height: 12),
                // 2. La tua nota
                if (note.isNotEmpty) ...[
                  _DetailLine(icon: Icons.notes_rounded, text: note),
                  const SizedBox(height: 6),
                ],
                // 3. Se si ripete
                _DetailLine(
                  icon: Icons.repeat_rounded,
                  text: repeats
                      ? 'Si ripete ${repetition.toLowerCase()}'
                      : 'Non si ripete',
                ),
                const SizedBox(height: 6),
                // 4. Si sovrappone a un incarico?
                _DetailLine(
                  icon: sameDay.isEmpty
                      ? Icons.event_available_outlined
                      : Icons.event_note_outlined,
                  text: _sameDayText(sameDay, event.date),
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
// AZIONI INCARICO
// ==========================================================

class _AssignmentActions extends StatelessWidget {
  final Assignment assignment;

  const _AssignmentActions({required this.assignment});

  @override
  Widget build(BuildContext context) {
    if (!assignment.requiresConfirmation) {
      return _NoConfirmationNotice(
        icon: assignment.isCleaning
            ? Icons.cleaning_services_outlined
            : Icons.info_outline_rounded,
        message: assignment.confirmationNotRequiredMessage,
      );
    }

    return AssignmentAnswerButtons(assignment: assignment);
  }
}

// ==========================================================
// ELIMINA IMPEGNO PERSONALE
// ==========================================================

class _DeletePersonalButton extends StatelessWidget {
  final VoidCallback onTap;

  const _DeletePersonalButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.center,
      child: TextButton.icon(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: destructiveColorOf(context),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        ),
        icon: const Icon(Icons.delete_outline_rounded, size: 17),
        label: const Text(
          'Elimina impegno personale',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}

// ==========================================================
// TILE DATA INCARICO
// ==========================================================

class _AssignmentDateTile extends StatelessWidget {
  final Assignment assignment;

  const _AssignmentDateTile({required this.assignment});

  @override
  Widget build(BuildContext context) {
    final start = assignment.date;

    final end = assignment.endDate;

    final hasInterval = end != null && !_sameDay(start, end);

    return Container(
      width: 72,
      height: 92,
      decoration: BoxDecoration(
        color: _dateTileColor(context),
        borderRadius: BorderRadius.circular(kCardRadius),
      ),
      child: hasInterval
          ? _IntervalDateTileContent(start: start, end: end)
          : _DayTileContent(date: start),
    );
  }
}

/// Mese, giorno e giorno della settimana. Con i caratteri molto grandi
/// si stringe tutto insieme, senza uscire dal riquadro.
class _DayTileContent extends StatelessWidget {
  final DateTime date;

  const _DayTileContent({required this.date});

  @override
  Widget build(BuildContext context) {
    final small = TextStyle(
      fontSize: 12,
      height: 1,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.55,
      color: _dateTileSecondaryColor(context),
    );

    return Padding(
      padding: const EdgeInsets.all(6),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_shortMonth(date), style: small),
            const SizedBox(height: 6),
            Text(
              '${date.day}',
              style: TextStyle(
                fontSize: 38,
                height: 0.95,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
                color: _dateTileTextColor(context),
              ),
            ),
            const SizedBox(height: 7),
            Text(_shortWeekday(date), style: small),
          ],
        ),
      ),
    );
  }
}

// ==========================================================
// TILE DATA PERSONALE
// ==========================================================

class _PersonalDateTile extends StatelessWidget {
  final DateTime date;

  const _PersonalDateTile({required this.date});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 92,
      decoration: BoxDecoration(
        color: _dateTileColor(context),
        borderRadius: BorderRadius.circular(kCardRadius),
      ),
      child: _DayTileContent(date: date),
    );
  }
}

// ==========================================================
// INTERVALLO
// ==========================================================

class _IntervalDateTileContent extends StatelessWidget {
  final DateTime start;
  final DateTime end;

  const _IntervalDateTileContent({required this.start, required this.end});

  @override
  Widget build(BuildContext context) {
    final sameMonth = start.year == end.year && start.month == end.month;

    if (sameMonth) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _shortMonth(start),
            style: TextStyle(
              fontSize: 11,
              height: 1,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.35,
              color: _dateTileSecondaryColor(context),
            ),
          ),

          const SizedBox(height: 8),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${start.day}–${end.day}',
                style: TextStyle(
                  fontSize: 25,
                  height: 0.95,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: _dateTileTextColor(context),
                ),
              ),
            ),
          ),
        ],
      );
    }

    // Anche quando l'intervallo attraversa due mesi (26 OTT - 1 NOV),
    // i giorni devono rimanere leggibili come quelli di un singolo mese.
    return Padding(
      padding: const EdgeInsets.all(5),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _LargeRangeDay(day: start.day, month: _shortMonth(start)),
            const SizedBox(height: 1),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 13,
              color: _dateTileSecondaryColor(context),
            ),
            const SizedBox(height: 1),
            _LargeRangeDay(day: end.day, month: _shortMonth(end)),
          ],
        ),
      ),
    );
  }
}

// ==========================================================
// CONTENUTO INCARICO
// ==========================================================

class _AssignmentContent extends StatelessWidget {
  final Assignment assignment;

  const _AssignmentContent({required this.assignment});

  /// Quando: l'ora (con la fine, per gli impegni lunghi) e la durata
  /// delle parti brevi. La data è già nel foglietto a sinistra.
  String? _when() {
    // Pulizie: "Settimana dal 30 novembre al 6 dicembre".
    if (assignment.isCleaning) {
      return assignment.weekRangeLabel;
    }
    // Uscieri: la settimana è già nella descrizione.
    if (assignment.kind == AssignmentKind.attendant && assignment.isMultiDay) {
      return null;
    }
    // Microfonisti, audio/video: "Settimana del 30 novembre".
    if (assignment.isWeeklyDuty) {
      return assignment.weekLabel;
    }
    final time = assignment.timeRange;
    final minutes = assignment.durationMinutes;

    if (time.isNotEmpty) {
      // La durata solo a chi tiene una parte: a chi legge o assiste
      // basta l'ora di inizio.
      return assignment.showsDuration ? '$time · $minutes min' : time;
    }

    final end = assignment.endDate;
    if (end != null && !_sameDay(assignment.date, end)) {
      return 'Per tutta la settimana';
    }
    return assignment.showsDuration ? '$minutes min' : null;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final now = DateTime.now();
    final subtitle = assignment.displaySubtitle?.trim() ?? '';
    final when = _when();
    final place = assignment.placeBesideTime;
    final theme = assignment.talkTheme;
    final speaker = assignment.speaker;
    final companions = assignment.companions;
    final expositors = assignment.expositors;
    final alsoThatDay = _alsoThatDayText(assignment, state, now);
    final weekly = assignment.isCleaning || assignment.isWeeklyDuty;
    // Quanti caratteri di un nome stanno su una riga della scheda.
    final longest = MediaQuery.textScalerOf(context).scale(10) > 11.5 ? 17 : 22;

    // Quando, dove, il discorso da presentare, con chi e cos'altro c'è
    // quel giorno: solo le righe che hanno qualcosa da dire.
    final details = <Widget>[
      if (when != null)
        _DetailLine(
          icon: weekly || assignment.time.trim().isEmpty
              ? Icons.date_range_outlined
              : Icons.schedule_rounded,
          text: when,
        ),
      if (place != null)
        _DetailLine(
          icon: assignment.isOnline
              ? Icons.videocam_outlined
              : Icons.place_outlined,
          text: place,
        ),
      if (theme != null)
        _DetailLine(
          icon: Icons.mic_none_rounded,
          text: '«$theme»',
          maxLines: 3,
        ),
      if (speaker != null)
        _DetailLine(
          icon: Icons.person_outline_rounded,
          text: 'Oratore: ${keepNamesTogether(speaker, longest: longest)}',
        ),
      if (companions != null)
        _DetailLine(
          icon: Icons.people_alt_outlined,
          text: 'Con ${keepNamesTogether(companions, longest: longest)}',
        ),
      if (expositors != null)
        _DetailLine(
          icon: Icons.storefront_outlined,
          text: 'Espositori: $expositors',
        ),
      if (alsoThatDay != null)
        _DetailLine(icon: Icons.event_note_outlined, text: alsoThatDay),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Che cosa
        HeadingText(
          assignment.displayTitle,
          style: TextStyle(
            fontSize: 22,
            height: 1.12,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.25,
            color: _primaryTextColor(context),
          ),
        ),
        // 2. La descrizione: ruolo e con chi, tema, postazione...
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          RoleSubtitle(assignment: assignment, text: subtitle),
        ],
        // 3. I dettagli
        if (details.isNotEmpty) const SizedBox(height: 12),
        for (var i = 0; i < details.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          details[i],
        ],
        // 4. Lo stato della conferma, sempre
        if (assignment.requiresConfirmation) ...[
          SizedBox(height: details.isEmpty ? 12 : 10),
          _StatusRow(status: assignment.status),
        ],
      ],
    );
  }
}

/// Riga di dettaglio con icona piccola (ora e luogo, ripetizione...).
class _DetailLine extends StatelessWidget {
  final IconData icon;
  final String text;
  final int? maxLines;

  const _DetailLine({required this.icon, required this.text, this.maxLines});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 16, color: _secondaryTextColor(context)),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: maxLines,
            overflow: maxLines == null ? null : TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.25,
              fontWeight: FontWeight.w500,
              color: _primaryTextColor(context).withValues(alpha: 0.86),
            ),
          ),
        ),
      ],
    );
  }
}

// ==========================================================
// STATO
// ==========================================================

// Piccola etichetta di stato nelle righe "In arrivo": si vede
// subito cosa è già confermato e cosa aspetta una risposta.
class _RowStatusBadge extends StatelessWidget {
  final AssignmentStatus status;

  const _RowStatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final dark = _isDarkTheme(context);
    final (String label, IconData? icon, Color color) = switch (status) {
      AssignmentStatus.confirmed => (
        'Confermato',
        Icons.check_rounded,
        _accentColor(context),
      ),
      AssignmentStatus.pending => (
        'Da confermare',
        null,
        _secondaryTextColor(context),
      ),
      AssignmentStatus.unavailable => (
        'Non disponibile',
        null,
        dark ? const Color(0xFFE59A9A) : const Color(0xFFB04848),
      ),
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 3),
        ],
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            height: 1.2,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _StatusRow extends StatelessWidget {
  final AssignmentStatus status;

  const _StatusRow({required this.status});

  @override
  Widget build(BuildContext context) {
    final dark = _isDarkTheme(context);

    // Colori di sempre; l'iconcina sostituisce il pallino.
    final (String label, IconData icon, Color color) = switch (status) {
      AssignmentStatus.pending => (
        'Da confermare',
        Icons.schedule_outlined,
        dark ? AppColors.pending : const Color(0xFF5B5560),
      ),
      AssignmentStatus.confirmed => (
        'Disponibilità confermata',
        Icons.check_circle_outline_rounded,
        dark ? AppColors.confirmedDot : AppColors.purple,
      ),
      AssignmentStatus.unavailable => (
        'Non disponibile',
        Icons.do_not_disturb_on_outlined,
        AppColors.unavailable,
      ),
    };

    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              height: 1.2,
              color: _primaryTextColor(context).withValues(alpha: 0.91),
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

class _NoConfirmationNotice extends StatelessWidget {
  final String message;
  final IconData? icon;

  const _NoConfirmationNotice({required this.message, this.icon});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 18, color: _accentColor(context)),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              message,
              textAlign: icon == null ? TextAlign.center : TextAlign.start,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.38,
                color: _secondaryTextColor(context),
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

class _UpcomingHeader extends StatelessWidget {
  final int total;
  final VoidCallback? onViewAll;

  const _UpcomingHeader({required this.total, required this.onViewAll});

  @override
  Widget build(BuildContext context) {
    // Il totale sta accanto al titolo; a destra il collegamento per
    // vederli tutti, quando non stanno tutti nella Home.
    return ConstrainedBox(
      // Sempre alta uguale, anche senza il collegamento.
      constraints: const BoxConstraints(minHeight: 40),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'In arrivo',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 20,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: _primaryTextColor(context),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  label: total == 1
                      ? '1 impegno in arrivo'
                      : '$total impegni in arrivo',
                  excludeSemantics: true,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 26),
                    height: 24,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _accentColor(context).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$total',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: _accentColor(context),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (onViewAll != null)
            SectionLink(label: 'Visualizza tutti', onTap: onViewAll),
        ],
      ),
    );
  }
}

// ==========================================================
// RIGA PROSSIMO ELEMENTO
// ==========================================================

class _UpcomingItemRow extends StatelessWidget {
  final _HomeItem item;

  final VoidCallback? onTapAssignment;

  final VoidCallback? onDeletePersonal;

  const _UpcomingItemRow({
    required this.item,
    required this.onTapAssignment,
    required this.onDeletePersonal,
  });

  @override
  Widget build(BuildContext context) {
    if (item.isPersonal) {
      return _UpcomingPersonalRow(
        event: item.personalEvent!,
        onDelete: onDeletePersonal!,
      );
    }

    return _UpcomingAssignmentRow(
      assignment: item.assignment!,
      onTap: onTapAssignment!,
    );
  }
}

// ==========================================================
// RIGA INCARICO CONGREGAZIONE
// ==========================================================

class _UpcomingAssignmentRow extends StatelessWidget {
  final Assignment assignment;
  final VoidCallback onTap;

  const _UpcomingAssignmentRow({required this.assignment, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final confirmed = assignment.status == AssignmentStatus.confirmed;

    return Pressable(
      highlight: true,
      onTap: () {
        HapticFeedback.selectionClick();

        onTap();
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            SizedBox(
              width: 52,
              child: _UpcomingDateLabel(
                date: assignment.date,
                endDate: assignment.endDate,
              ),
            ),

            const SizedBox(width: 15),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HeadingText(
                    assignment.displayTitle,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  if (assignment.listSubtitle case final String line) ...[
                    const SizedBox(height: 3),
                    RoleSubtitle(
                      assignment: assignment,
                      text: line,
                      fontSize: 13.5,
                      maxLines: 2,
                    ),
                  ],

                  const SizedBox(height: 5),

                  Text(
                    _periodLabel(assignment),
                    style: TextStyle(
                      fontSize: 14,
                      color: _secondaryTextColor(context),
                    ),
                  ),
                  if (assignment.requiresConfirmation) ...[
                    const SizedBox(height: 5),
                    _RowStatusBadge(status: assignment.status),
                  ],
                ],
              ),
            ),

            const SizedBox(width: 10),

            Icon(
              CupertinoIcons.chevron_right,
              size: 17,
              color: assignment.requiresConfirmation && confirmed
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

class _UpcomingPersonalRow extends StatelessWidget {
  final PersonalEvent event;
  final VoidCallback onDelete;

  const _UpcomingPersonalRow({required this.event, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final note = event.assignment?.trim() ?? '';
    final repetition = event.repetition.trim();
    final repeats = repetition.isNotEmpty && repetition != 'Mai';

    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(
        children: [
          SizedBox(width: 52, child: _UpcomingDateLabel(date: event.date)),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Impegno personale',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: _accentColor(context),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _prettyDate(event.date),
                  style: TextStyle(
                    fontSize: 14,
                    color: _secondaryTextColor(context),
                  ),
                ),
                if (note.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  _RowDetailLine(icon: Icons.notes_rounded, text: note),
                ],
                if (repeats) ...[
                  const SizedBox(height: 4),
                  _RowDetailLine(icon: Icons.repeat_rounded, text: repetition),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Elimina impegno personale',
            onPressed: onDelete,
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 20,
              color: destructiveColorOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dettaglio compatto delle righe dell'elenco (nota, ripetizione).
class _RowDetailLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _RowDetailLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final color = _secondaryTextColor(context);

    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, height: 1.2, color: color),
          ),
        ),
      ],
    );
  }
}

// ==========================================================
// DATA PICCOLA ELENCHI
// ==========================================================

class _UpcomingDateLabel extends StatelessWidget {
  final DateTime date;
  final DateTime? endDate;

  const _UpcomingDateLabel({required this.date, this.endDate});

  @override
  Widget build(BuildContext context) {
    final hasInterval = endDate != null && !_sameDay(date, endDate!);

    if (!hasInterval) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${date.day}',
            style: const TextStyle(
              fontSize: 25,
              height: 1,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            _shortMonth(date),
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.2,
              color: _secondaryTextColor(context),
            ),
          ),
        ],
      );
    }

    if (date.month == endDate!.month && date.year == endDate!.year) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            child: Text(
              '${date.day}–${endDate!.day}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),

          const SizedBox(height: 5),

          Text(
            _shortMonth(date),
            style: TextStyle(fontSize: 11, color: _secondaryTextColor(context)),
          ),
        ],
      );
    }

    // Periodo a cavallo di due mesi: stessa forma degli altri
    // ("26–2" grande e "NOV–DIC" sotto), così la colonna resta ordinata.
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(
          child: Text(
            '${date.day}–${endDate!.day}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 5),
        FittedBox(
          child: Text(
            '${_shortMonth(date)}–${_shortMonth(endDate!)}',
            style: TextStyle(fontSize: 11, color: _secondaryTextColor(context)),
          ),
        ),
      ],
    );
  }
}

// ==========================================================
// NESSUN IMPEGNO
// ==========================================================

class _NoAssignmentCard extends StatelessWidget {
  final bool missing;

  const _NoAssignmentCard({required this.missing});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: _elevatedCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            missing ? 'Incarichi non caricati' : 'Tutto libero',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: _primaryTextColor(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            missing
                ? 'Trascina verso il basso per riprovare.'
                : 'Non hai impegni in programma.',
            style: TextStyle(
              fontSize: 14,
              height: 1.35,
              color: _secondaryTextColor(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoUpcoming extends StatelessWidget {
  final bool missing;

  const _NoUpcoming({super.key, required this.missing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Text(
        missing
            ? 'Incarichi non caricati. Trascina verso il basso per riprovare.'
            : 'Nessun altro impegno in programma.',
        style: TextStyle(fontSize: 14, color: _secondaryTextColor(context)),
      ),
    );
  }
}

// ==========================================================
// TUTTI GLI IMPEGNI
// ==========================================================

enum _CommitmentFilter { all, assignments, personal }

class _AllCommitmentsScreen extends StatefulWidget {
  const _AllCommitmentsScreen();

  @override
  State<_AllCommitmentsScreen> createState() => _AllCommitmentsScreenState();
}

class _AllCommitmentsScreenState extends State<_AllCommitmentsScreen> {
  Timer? _midnightTimer;

  final TextEditingController _searchController = TextEditingController();

  String _query = '';

  _CommitmentFilter _filter = _CommitmentFilter.all;

  @override
  void initState() {
    super.initState();

    _scheduleMidnightRefresh();
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();

    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);

    _midnightTimer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      () {
        if (!mounted) {
          return;
        }

        setState(() {});

        _scheduleMidnightRefresh();
      },
    );
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    _searchController.dispose();

    super.dispose();
  }

  bool _passesFilter(_HomeItem item) {
    switch (_filter) {
      case _CommitmentFilter.all:
        return true;
      case _CommitmentFilter.assignments:
        return !item.isPersonal;
      case _CommitmentFilter.personal:
        return item.isPersonal;
    }
  }

  bool _matchesQuery(_HomeItem item) {
    if (_query.trim().isEmpty) {
      return true;
    }

    final assignment = item.assignment;
    if (assignment != null) {
      return matchesSearch(_query, [
        assignment.type,
        assignment.title,
        assignment.location,
        assignment.primaryName,
        assignment.assistantName,
        assignment.note,
        _prettyDate(assignment.date),
      ]);
    }

    final event = item.personalEvent!;
    return matchesSearch(_query, [
      event.name,
      event.assignment,
      _prettyDate(event.date),
    ]);
  }

  Future<void> _refresh() async {
    final state = AppScope.of(context);

    await Future.wait([
      state.loadMyAssignments(silent: true),
      state.loadPersonalEvents(silent: true),
    ]);

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _delete(PersonalEvent event) async {
    final removed = await confirmPersonalEventDeletion(context, event);

    if (mounted && removed) {
      setState(() {});
    }
  }

  void _openAssignment(Assignment assignment) {
    HapticFeedback.selectionClick();

    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => AssignmentDetailScreen(assignmentId: assignment.id),
      ),
    );
  }

  void _setFilter(_CommitmentFilter filter) {
    if (_filter == filter) {
      return;
    }

    HapticFeedback.selectionClick();

    setState(() {
      _filter = filter;
    });
  }

  void _resetSearch() {
    _searchController.clear();
    setState(() {
      _query = '';
      _filter = _CommitmentFilter.all;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final now = DateTime.now();

    final allItems = _homeItems(state, now);
    final assignmentCount = allItems.where((item) => !item.isPersonal).length;
    final personalCount = allItems.length - assignmentCount;

    final items = allItems.where(_passesFilter).where(_matchesQuery).toList();

    // Raggruppiamo per mese, ogni mese in una lista raggruppata.
    final groups = <String, List<Widget>>{};

    for (final item in items) {
      final month = monthHeaderLabel(item.relevantDate(now));

      groups
          .putIfAbsent(month, () => [])
          .add(
            _UpcomingItemRow(
              item: item,
              onTapAssignment: item.assignment == null
                  ? null
                  : () => _openAssignment(item.assignment!),
              onDeletePersonal: item.personalEvent == null
                  ? null
                  : () => _delete(item.personalEvent!),
            ),
          );
    }

    final children = <Widget>[
      for (final entry in groups.entries) ...[
        _MonthHeader(label: entry.key, first: entry.key == groups.keys.first),
        _GroupedList(children: entry.value),
      ],
    ];

    final hasActiveSearch =
        _query.trim().isNotEmpty || _filter != _CommitmentFilter.all;

    return Scaffold(
      backgroundColor: _pageBackground(context),
      body: HeaderSafeArea(
        child: HeaderScrollView(
          onRefresh: _refresh,
          header: PageHeader(
            title: 'Tutti gli impegni',
            onBack: () => Navigator.pop(context),
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CommitmentSearchField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() {
                      _query = value;
                    });
                  },
                  onClear: () {
                    _searchController.clear();
                    setState(() {
                      _query = '';
                    });
                  },
                ),

                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,
                  child: CupertinoSlidingSegmentedControl<_CommitmentFilter>(
                    groupValue: _filter,
                    backgroundColor: _isDarkTheme(context)
                        ? const Color(0xFF2E2D31)
                        : const Color(0xFFEDE8F0),
                    thumbColor: _isDarkTheme(context)
                        ? const Color(0xFF55505C)
                        : Colors.white,
                    padding: const EdgeInsets.all(3),
                    onValueChanged: (value) {
                      if (value != null) {
                        _setFilter(value);
                      }
                    },
                    children: {
                      _CommitmentFilter.all: _SegmentLabel(
                        label: 'Tutti',
                        count: allItems.length,
                      ),
                      _CommitmentFilter.assignments: _SegmentLabel(
                        label: 'Incarichi',
                        count: assignmentCount,
                      ),
                      _CommitmentFilter.personal: _SegmentLabel(
                        label: 'Personali',
                        count: personalCount,
                      ),
                    },
                  ),
                ),

                const SizedBox(height: 6),

                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: items.isEmpty
                      ? (hasActiveSearch
                            ? _NoSearchResults(
                                key: const ValueKey('no-results'),
                                onReset: _resetSearch,
                              )
                            : _NoUpcoming(
                                key: const ValueKey('no-upcoming'),
                                missing: state.assignmentsMissing,
                              ))
                      : Column(
                          key: ValueKey('list-${_filter.name}'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: children,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// RICERCA E FILTRI (TUTTI GLI IMPEGNI)
// ==========================================================

class _CommitmentSearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _CommitmentSearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: TextStyle(color: _primaryTextColor(context), fontSize: 15),
      decoration: InputDecoration(
        hintText: 'Cerca',
        hintStyle: TextStyle(
          color: _secondaryTextColor(context).withValues(alpha: 0.8),
          fontSize: 15,
        ),
        isDense: true,
        filled: true,
        fillColor: _isDarkTheme(context)
            ? const Color(0xFF2E2D31)
            : const Color(0xFFEDE8F0),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 11,
        ),
        prefixIcon: Icon(
          CupertinoIcons.search,
          size: 19,
          color: _secondaryTextColor(context),
        ),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            if (value.text.isEmpty) {
              return const SizedBox.shrink();
            }

            return IconButton(
              tooltip: 'Cancella ricerca',
              onPressed: onClear,
              icon: Icon(
                CupertinoIcons.clear_circled_solid,
                size: 18,
                color: _secondaryTextColor(context),
              ),
            );
          },
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _SegmentLabel extends StatelessWidget {
  final String label;
  final int count;

  const _SegmentLabel({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label, $count',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: _primaryTextColor(context),
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// LISTA RAGGRUPPATA (stile iOS: un unico blocco arrotondato
// con separatori sottili rientrati)
// ==========================================================

class _GroupedList extends StatelessWidget {
  final List<Widget> children;

  const _GroupedList({required this.children});

  @override
  Widget build(BuildContext context) {
    final separator = Padding(
      padding: const EdgeInsets.only(left: 80),
      child: Container(height: 0.7, color: separatorColor(context)),
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: cardDecoration(context),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) separator,
            children[i],
          ],
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final String label;
  final bool first;

  const _MonthHeader({required this.label, required this.first});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, first ? 18 : 26, 16, 8),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.4,
          color: _secondaryTextColor(context),
        ),
      ),
    );
  }
}

class _NoSearchResults extends StatelessWidget {
  final VoidCallback onReset;

  const _NoSearchResults({super.key, required this.onReset});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Center(
        child: Column(
          children: [
            Icon(
              CupertinoIcons.search,
              size: 44,
              color: _secondaryTextColor(context).withValues(alpha: 0.6),
            ),
            const SizedBox(height: 14),
            const Text(
              'Nessun risultato',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Prova con un’altra parola o rimuovi i filtri.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: _secondaryTextColor(context),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: onReset,
              style: TextButton.styleFrom(
                foregroundColor: _accentColor(context),
              ),
              child: const Text('Mostra tutto'),
            ),
          ],
        ),
      ),
    );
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
        Text(
          '$day',
          style: TextStyle(
            fontSize: 27,
            height: 1,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
            color: _dateTileTextColor(context),
          ),
        ),
        const SizedBox(width: 2),
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text(
            month,
            style: TextStyle(
              fontSize: 10.5,
              height: 1,
              fontWeight: FontWeight.w800,
              color: _dateTileSecondaryColor(context),
            ),
          ),
        ),
      ],
    );
  }
}
