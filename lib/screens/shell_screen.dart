import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../services/push_notification_service.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../utils/date_labels.dart';
import '../widgets/common.dart';
import '../widgets/reminders.dart';
import 'assignment_detail_screen.dart';
import 'calendar_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'supabase_admin_screen.dart';

bool _isDarkTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _shellBackground(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor;

Color _navigationBackground(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.navigation : Colors.white;

Color _navigationBorder(BuildContext context) => _isDarkTheme(context)
    ? Colors.white.withValues(alpha: 0.08)
    : const Color(0xFFD9CFDE);

Color _navigationSelected(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.confirmed : AppColors.purple;

Color _navigationUnselected(BuildContext context) => _isDarkTheme(context)
    ? Colors.white.withValues(alpha: 0.65)
    : const Color(0xFF726B76);

class ShellScreen extends StatefulWidget {
  final int initialIndex;

  const ShellScreen({super.key, this.initialIndex = 0});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> with WidgetsBindingObserver {
  // 0 = Home, 1 = Calendario, 2 = Profilo.
  late int _index = widget.initialIndex.clamp(0, 2);

  // Serve per ricreare il Calendario ogni volta che viene aperto,
  // così torna automaticamente sulla data odierna.
  int _calendarSession = 0;

  /// Il giorno in cui si è aperta (o ripresa) l'app.
  DateTime _day = DateTime.now();

  bool _welcoming = false;

  /// Senza connessione si riprova da soli, finché Remind è aperta.
  Timer? _retryTimer;
  bool _inForeground = true;

  /// Con Remind aperta a lungo gli incarichi si aggiornano da soli.
  late final Timer _refreshTimer;

  final PushNotificationService _push = PushNotificationService.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _push.openedPush.addListener(_openTappedPush);
    _push.received.addListener(_refreshWhileOpen);
    _refreshTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => _refreshWhileOpen(),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _openTappedPush();
      await _welcome();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _retryWhileOffline();
  }

  @override
  void dispose() {
    _push.openedPush.removeListener(_openTappedPush);
    _push.received.removeListener(_refreshWhileOpen);
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer.cancel();
    _retryTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasInForeground = _inForeground;
    _inForeground = state == AppLifecycleState.resumed;
    _retryWhileOffline();
    if (_inForeground) {
      _refreshAfterResume();
    } else if (wasInForeground) {
      AppScope.of(context).followTestPush(inForeground: false);
    }
  }

  /// Passata la mezzanotte, Home e Calendario ripartono da oggi.
  void _startNewDay() {
    final now = DateTime.now();
    if (daysUntil(now, _day) != 0) {
      setState(() {
        _day = now;
        _calendarSession++;
      });
    }
  }

  /// Ogni cinque minuti, e quando arriva un avviso: un incarico appena
  /// aggiunto o cambiato si vede senza chiudere e riaprire Remind.
  Future<void> _refreshWhileOpen() async {
    if (!mounted || !_inForeground) return;

    _startNewDay();
    final state = AppScope.of(context);
    // Senza connessione ci pensa già l'altro timer.
    if (state.offlineSince != null) return;
    if (_index == 2) unawaited(state.loadNextReminder());
    await state.loadMyAssignments(silent: true);
    await state.loadPersonalEvents(silent: true);
  }

  Future<void> _refreshAfterResume({bool backOnline = false}) async {
    if (!mounted) return;

    _startNewDay();

    final state = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    unawaited(state.followTestPush(inForeground: true));
    await state.loadCurrentUserData();
    if (_index == 2) {
      unawaited(state.loadNextReminder());
    }
    final reminder = await state.enableBlockedReminder();
    if (reminder == PushUpdateResult.updated) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Avvisi attivati. Puoi cambiarli nel Profilo.'),
          ),
        );
    } else if (reminder != null) {
      showReminderProblem(messenger, state, reminder);
    }
    // Se la rete torna mentre si usa un'altra pagina, il riepilogo aspetta:
    // non deve aprirsi sopra a chi sta salvando qualcosa.
    if (backOnline && (!mounted || ModalRoute.of(context)?.isCurrent != true)) {
      return;
    }
    await _welcome();
  }

  bool _wasOffline = false;

  void _retryWhileOffline() {
    final offline = AppScope.of(context).offlineSince != null;
    final backOnline = _wasOffline && !offline;
    _wasOffline = offline;
    if (backOnline && _inForeground) {
      // La connessione è tornata con Remind aperto: come alla riapertura,
      // si ricarica tutto e si mostrano i nuovi incarichi.
      unawaited(
        Future<void>.microtask(() => _refreshAfterResume(backOnline: true)),
      );
    }
    if (!offline || !_inForeground) {
      _retryTimer?.cancel();
      _retryTimer = null;
      return;
    }
    _retryTimer ??= Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) {
        AppScope.of(context).loadCurrentUserData();
      }
    });
  }

  // ==========================================================
  // AVVISO TOCCATO
  // ==========================================================

  /// La pagina aperta toccando un avviso è ancora davanti: il riepilogo e
  /// la proposta degli avvisi aspettano che si torni indietro.
  bool _showingTapped = false;

  /// Toccando un avviso si apre quello di cui parla.
  Future<void> _openTappedPush() async {
    final data = _push.openedPush.value;
    if (data == null || !mounted) return;
    _push.openedPush.value = null;

    final state = AppScope.of(context);
    switch (data['reminder_type']) {
      case 'registration' when state.isResponsible:
        return _openFromTap(
          const SupabaseAdminScreen(section: AdminSection.registrations),
        );
      case 'unavailability' when state.isResponsible:
        return _openFromTap(
          const SupabaseAdminScreen(section: AdminSection.answers),
        );
      case 'test':
        return _backToPage(2);
    }

    final id = data['assignment_id'] ?? '';
    if (id.isNotEmpty && state.assignmentById(id) == null) {
      // Appena aggiunto: non è ancora tra quelli scaricati.
      await state.loadMyAssignments(silent: true);
      if (state.assignmentById(id) == null && state.offlineSince == null) {
        // Riaprendo Remind si sta già ricaricando tutto: vale quella risposta.
        await state.loadCurrentUserData();
      }
      if (!mounted) return;
    }
    if (id.isEmpty || state.assignmentById(id) == null) {
      // Più incarichi insieme, uno annullato o un impegno personale: si
      // vedono nella Home.
      return _backToPage(0);
    }
    state.markAssignmentOpened(id);
    await _openFromTap(AssignmentDetailScreen(assignmentId: id));
  }

  Future<void> _openFromTap(Widget page) async {
    _showingTapped = true;
    unawaited(
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => page)).whenComplete(() {
        _showingTapped = false;
        _welcome();
      }),
    );
  }

  void _backToPage(int index) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    _selectPage(index);
  }

  // ==========================================================
  // ALL'APERTURA
  // ==========================================================

  /// Prima i nuovi incarichi, poi (una volta sola) la proposta degli
  /// avvisi: mai due fogli insieme.
  Future<void> _welcome() async {
    if (!mounted || _welcoming || _showingTapped) return;

    _welcoming = true;
    try {
      await _showNewAssignments();
      await _offerReminders();
    } catch (_) {
      // Un riepilogo mancato non ferma l'app: torna alla prossima apertura.
    } finally {
      _welcoming = false;
    }
  }

  Future<void> _showNewAssignments() async {
    final state = AppScope.of(context);
    while (true) {
      final notices = state.pendingNewAssignmentNotices;
      if (notices.isEmpty || !mounted) return;

      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _NewAssignmentsDigestSheet(notices: notices),
      );

      state.markNewAssignmentsShown(notices);
    }
  }

  Future<void> _offerReminders() async {
    if (!mounted) return;

    final state = AppScope.of(context);
    // Senza connessione non si potrebbero accendere.
    if (state.offlineSince != null || !await state.shouldOfferReminders()) {
      return;
    }
    // Solo dalla schermata principale, mai sopra un'altra pagina.
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;

    await showReminderOffer(context);
    // Se accenderli non è riuscito, la proposta tornerà.
    if (!state.reminderOfferPostponed) {
      await state.markRemindersOffered();
    }
  }

  void _selectPage(int index) {
    final openingCalendar = index == 1;

    if (_index != index || openingCalendar) {
      setState(() {
        _index = index;

        // Il Calendario viene ricreato: parte sempre dal giorno corrente.
        if (openingCalendar) {
          _calendarSession++;
        }
      });
    }

    final state = AppScope.of(context);
    if (index == 2) {
      state.loadNextReminder();
    } else {
      state.loadMyAssignments(silent: true);
      state.loadPersonalEvents(silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomeScreen(),

      CalendarScreen(key: ValueKey<int>(_calendarSession)),

      const ProfileScreen(),
    ];

    return PopScope(
      // Da Calendario e Profilo il tasto indietro torna alla Home; dalla
      // Home mette Remind da parte.
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _selectPage(0);
        }
      },
      child: Scaffold(
        backgroundColor: _shellBackground(context),

        body: HeaderSafeArea(
          bottom: false,

          child: IndexedStack(index: _index, children: pages),
        ),

        extendBody: true,
        bottomNavigationBar: ClipRect(
          child: BackdropFilter(
            // Barra traslucida: il contenuto scorre sotto, sfocato,
            // come nelle app di sistema.
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _navigationBackground(context).withValues(alpha: 0.84),
                border: Border(
                  top: BorderSide(
                    color: _navigationBorder(context),
                    width: 0.6,
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 60,
                  child: Row(
                    children: [
                      // ==================================================

                      // HOME

                      // ==================================================
                      Expanded(
                        child: _NavItem(
                          kind: _NavIconKind.home,

                          label: 'Home',

                          selected: _index == 0,

                          onTap: () {
                            _selectPage(0);
                          },
                        ),
                      ),

                      // ==================================================

                      // CALENDARIO

                      // ==================================================
                      Expanded(
                        child: _NavItem(
                          kind: _NavIconKind.calendar,

                          label: 'Calendario',

                          selected: _index == 1,

                          onTap: () {
                            _selectPage(1);
                          },
                        ),
                      ),

                      // ==================================================

                      // PROFILO

                      // ==================================================
                      Expanded(
                        child: _NavItem(
                          kind: _NavIconKind.person,

                          label: 'Profilo',

                          selected: _index == 2,

                          onTap: () {
                            _selectPage(2);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// RIEPILOGO NUOVI INCARICHI
// ==========================================================

class _NewAssignmentsDigestSheet extends StatelessWidget {
  final List<NewAssignmentNotice> notices;

  const _NewAssignmentsDigestSheet({required this.notices});

  static const _months = <String>[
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

  String _dateLabel(DateTime date) {
    return '${date.day} ${_months[date.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final dark = _isDarkTheme(context);
    final surface = dark ? AppColors.surface : Colors.white;
    final primaryText = dark ? Colors.white : const Color(0xFF241F27);
    final secondaryText = dark
        ? AppColors.textSecondary
        : const Color(0xFF726B76);
    final divider = dark
        ? Colors.white.withValues(alpha: 0.09)
        : const Color(0xFFDED5E2);

    final count = notices.length;
    final heading = count == 1
        ? 'Hai un nuovo incarico'
        : 'Hai $count nuovi incarichi';

    final state = AppScope.of(context);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      // Il colore arriva fino al bordo, sotto i tasti del telefono.
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 11),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: secondaryText.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 14, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.purple.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.notifications_active_outlined,
                      color: AppColors.lightPurple,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          heading,
                          style: TextStyle(
                            color: primaryText,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.25,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          count == 1
                              ? 'È stato aggiunto mentre non stavi usando '
                                    'Remind.'
                              : 'Sono stati aggiunti mentre non stavi usando '
                                    'Remind.',
                          style: TextStyle(
                            color: secondaryText,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Chiudi',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: secondaryText),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 8),
                itemCount: notices.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: divider),
                itemBuilder: (context, index) {
                  final notice = notices[index];
                  // Come nelle schede: "Parte n. 8 · Vita cristiana",
                  // sotto il nome della parte, poi giorno, ora e luogo.
                  // Se è già stato scaricato, con tutti i dati (con chi,
                  // la settimana dei servizi, il giorno se è spostato).
                  final assignment =
                      state.assignmentById(notice.id) ?? notice.asAssignment;
                  final title = assignment.displayTitle;
                  final detail = assignment.displaySubtitle?.trim() ?? '';
                  final meta = <String>[
                    if (assignment.isCleaning)
                      assignment.weekRangeLabel
                    else if (assignment.isMultiDay)
                      assignment.weekLabel
                    else
                      _dateLabel(assignment.date),
                    if (assignment.timeRange.isNotEmpty) assignment.timeRange,
                    if (assignment.placeBesideTime case final String place)
                      place,
                  ].join(' · ');

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(top: 7),
                          decoration: const BoxDecoration(
                            color: AppColors.lightPurple,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              HeadingText(
                                title,
                                style: TextStyle(
                                  color: primaryText,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (detail.isNotEmpty &&
                                  detail != title &&
                                  !meta.startsWith(detail)) ...[
                                const SizedBox(height: 3),
                                Text(
                                  detail,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: secondaryText,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 5),
                              Text(
                                meta,
                                style: TextStyle(
                                  color: secondaryText,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.buttonPurple,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Ho capito',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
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

// TIPI DI ICONA

// ==========================================================

enum _NavIconKind { home, calendar, person }

// ==========================================================

// ELEMENTO BARRA DI NAVIGAZIONE

// ==========================================================

class _NavItem extends StatelessWidget {
  final _NavIconKind kind;

  final String label;

  final bool selected;

  final VoidCallback onTap;

  const _NavItem({
    required this.kind,

    required this.label,

    required this.selected,

    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? _navigationSelected(context)
        : _navigationUnselected(context);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,

        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            CustomPaint(
              size: const Size.square(24),

              painter: _NavIconPainter(
                kind: kind,
                color: color,
                filled: selected,
              ),
            ),

            const SizedBox(height: 4),

            Text(
              label,

              maxLines: 1,

              overflow: TextOverflow.fade,

              softWrap: false,

              style: TextStyle(
                fontSize: 12,

                height: 1,

                color: color,

                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================================

// ICONE PERSONALIZZATE

// ==========================================================

class _NavIconPainter extends CustomPainter {
  final _NavIconKind kind;
  final Color color;
  final bool filled;

  _NavIconPainter({
    required this.kind,
    required this.color,
    this.filled = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Versione piena dell'icona per la scheda selezionata.
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (kind) {
      // ======================================================

      // HOME

      // ======================================================

      case _NavIconKind.home:
        if (filled) {
          final body = Path()
            ..moveTo(5.5 * scale, 9.4 * scale)
            ..lineTo(12 * scale, 4.2 * scale)
            ..lineTo(18.5 * scale, 9.4 * scale)
            ..lineTo(18.5 * scale, 21 * scale)
            ..lineTo(5.5 * scale, 21 * scale)
            ..close();
          canvas.drawPath(body, fill);
        }
        final roof = Path()
          ..moveTo(3 * scale, 10.5 * scale)
          ..lineTo(12 * scale, 3 * scale)
          ..lineTo(21 * scale, 10.5 * scale);

        canvas.drawPath(roof, paint);

        final house = Path()
          ..moveTo(5.5 * scale, 9.5 * scale)
          ..lineTo(5.5 * scale, 21 * scale)
          ..lineTo(18.5 * scale, 21 * scale)
          ..lineTo(18.5 * scale, 9.5 * scale);

        canvas.drawPath(house, paint);

        break;

      // ======================================================

      // CALENDARIO

      // ======================================================

      case _NavIconKind.calendar:
        if (filled) {
          canvas.drawRRect(
            RRect.fromRectAndCorners(
              Rect.fromLTWH(3 * scale, 5 * scale, 18 * scale, 5 * scale),
              topLeft: Radius.circular(2 * scale),
              topRight: Radius.circular(2 * scale),
            ),
            fill,
          );
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(3 * scale, 5 * scale, 18 * scale, 16 * scale),

            Radius.circular(2 * scale),
          ),

          paint,
        );

        canvas.drawLine(
          Offset(8 * scale, 3 * scale),

          Offset(8 * scale, 7 * scale),

          paint,
        );

        canvas.drawLine(
          Offset(16 * scale, 3 * scale),

          Offset(16 * scale, 7 * scale),

          paint,
        );

        canvas.drawLine(
          Offset(3 * scale, 10 * scale),

          Offset(21 * scale, 10 * scale),

          paint,
        );

        break;

      // ======================================================

      // PROFILO

      // ======================================================

      case _NavIconKind.person:
        if (filled) {
          canvas.drawCircle(Offset(12 * scale, 8 * scale), 4 * scale, fill);
          final body = Path()
            ..moveTo(4.5 * scale, 21 * scale)
            ..cubicTo(
              5.2 * scale,
              16.4 * scale,
              8.2 * scale,
              13.5 * scale,
              12 * scale,
              13.5 * scale,
            )
            ..cubicTo(
              15.8 * scale,
              13.5 * scale,
              18.8 * scale,
              16.4 * scale,
              19.5 * scale,
              21 * scale,
            )
            ..close();
          canvas.drawPath(body, fill);
        }
        canvas.drawCircle(Offset(12 * scale, 8 * scale), 4 * scale, paint);

        final shoulders = Path()
          ..moveTo(4.5 * scale, 21 * scale)
          ..cubicTo(
            5.2 * scale,

            16.4 * scale,

            8.2 * scale,

            13.5 * scale,

            12 * scale,

            13.5 * scale,
          )
          ..cubicTo(
            15.8 * scale,

            13.5 * scale,

            18.8 * scale,

            16.4 * scale,

            19.5 * scale,

            21 * scale,
          );

        canvas.drawPath(shoulders, paint);

        break;
    }
  }

  @override
  bool shouldRepaint(covariant _NavIconPainter oldDelegate) {
    return oldDelegate.kind != kind ||
        oldDelegate.color != color ||
        oldDelegate.filled != filled;
  }
}
