import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/assignment.dart';
import '../services/push_notification_service.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/month_calendar.dart';
import '../widgets/reminders.dart';
import '../widgets/unavailable_dialog.dart';
import 'calendar_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'shell_screen.dart';

// ==========================================================
// TUTORIAL INIZIALE
//
// Sei passi brevi. Si va avanti SOLO toccando "Continua" (o
// scorrendo): niente si muove da solo. I primi quattro passi
// restano sulla stessa Home, e a ogni tocco la "telecamera" si
// sposta: prossimo incarico, incarichi in arrivo, i due tasti,
// cosa succede con "Non posso". Poi calendario e promemoria.
//
// Le anteprime sono le schermate VERE dell'app con dati di
// esempio, rimpicciolite quanto serve perché niente venga
// tagliato, anche sui telefoni più bassi.
// ==========================================================

/// La pagina che segue l'accesso: la guida, la prima volta che una
/// persona entra da questo telefono; poi sempre la Home.
Future<Widget> screenAfterLogin(AppState state) async =>
    await state.shouldShowGuide()
    ? const TutorialScreen()
    : const ShellScreen();

class TutorialScreen extends StatefulWidget {
  /// Aperta di nuovo dal Profilo: alla fine si torna indietro.
  final bool replay;

  const TutorialScreen({super.key, this.replay = false});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  final _DemoAppState _demo = _DemoAppState();

  int _step = 0;

  /// Spostamento del dito durante uno swipe orizzontale.
  double _dragDistance = 0;

  static const List<_TutorialStep> _steps = [
    _TutorialStep(
      section: _PreviewSection.home,
      spot: _Spot.nextAssignment,
      title: 'Il tuo prossimo incarico',
      description:
          'In cima alla Home trovi il prossimo incarico, con il giorno, l’ora e la tua risposta.',
    ),
    _TutorialStep(
      section: _PreviewSection.home,
      spot: _Spot.upcoming,
      title: 'Gli incarichi in arrivo',
      description:
          'Più in basso ci sono tutti gli altri. Tocca un incarico per vederne i dettagli.',
    ),
    _TutorialStep(
      section: _PreviewSection.home,
      spot: _Spot.answerButtons,
      title: 'Ci sarai?',
      description:
          'Tocca «Conferma» se ci sarai, oppure «Non posso» se hai un imprevisto.',
    ),
    _TutorialStep(
      section: _PreviewSection.home,
      spot: _Spot.unavailableDialog,
      tapFirst: _Spot.cannotButton,
      title: 'Se tocchi «Non posso»',
      description:
          'Il responsabile viene avvisato subito e può organizzare una sostituzione. Se vuoi, gli lasci una nota.',
    ),
    _TutorialStep(
      section: _PreviewSection.calendar,
      spot: _Spot.calendarMonth,
      title: 'Il tuo calendario',
      description:
          'Tutto il mese a colpo d’occhio. Tocca un giorno per vedere cosa hai in programma.',
    ),
    _TutorialStep(
      section: _PreviewSection.profile,
      spot: _Spot.notifications,
      title: 'I promemoria',
      description:
          'Remind ti avvisa prima di ogni incarico e quando ne ricevi uno nuovo. Scegli tu quando: puoi cambiare o spegnere gli avvisi in qualsiasi momento.',
    ),
  ];

  bool get _isLastStep => _step == _steps.length - 1;

  /// Dissolvenza "una dopo l'altra": l'elemento che esce sparisce nella
  /// prima metà, quello che entra arriva nella seconda, ingrandendosi
  /// appena. Niente immagini sovrapposte.
  static Widget _fadeThrough(Widget child, Animation<double> animation) {
    final fade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.5, 1, curve: Curves.easeOut),
    );
    final scale = Tween<double>(begin: 0.965, end: 1).animate(
      CurvedAnimation(
        parent: animation,
        curve: const Interval(0.5, 1, curve: Curves.easeOutCubic),
      ),
    );
    return FadeTransition(
      opacity: fade,
      child: ScaleTransition(scale: scale, child: child),
    );
  }

  static Widget _textFadeThrough(Widget child, Animation<double> animation) {
    final fade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.45, 1, curve: Curves.easeOut),
    );
    final slide = Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: animation,
            curve: const Interval(0.45, 1, curve: Curves.easeOutCubic),
          ),
        );
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: child),
    );
  }

  static Widget _topAlignedLayout(
    Widget? currentChild,
    List<Widget> previousChildren,
  ) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [...previousChildren, ?currentChild],
    );
  }

  @override
  void dispose() {
    _demo.dispose();
    super.dispose();
  }

  void _finishTutorial() {
    if (widget.replay) {
      // Si chiude proprio la guida, anche se intanto si è aperto un foglio
      // sopra (i nuovi incarichi).
      final navigator = Navigator.of(context);
      final guide = ModalRoute.of(context);
      if (guide != null && !guide.isCurrent) {
        navigator.removeRoute(guide);
      } else {
        navigator.pop();
      }
      return;
    }

    // La guida non si apre più da sola; e chi è arrivato in fondo ha già
    // visto la proposta degli avvisi.
    final state = AppScope.of(context);
    unawaited(state.markGuideSeen().catchError((_) {}));
    if (_activationFailed) {
      state.offerRemindersNextTime();
    } else if (_isLastStep) {
      unawaited(state.markRemindersOffered().catchError((_) {}));
    }

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const ShellScreen()),
      (route) => false,
    );
  }

  /// All'ultimo passo si possono accendere subito gli avvisi (il
  /// giorno prima), se il telefono li supporta e sono ancora spenti.
  bool get _offersReminders {
    final state = AppScope.of(context);
    return _isLastStep &&
        state.notificationsSupported &&
        !state.anyNotificationOn;
  }

  bool _enabling = false;

  /// Il telefono non ha dato in tempo quello che serve per gli avvisi
  /// (rete lenta, primo avvio): si può riprovare subito.
  bool _activationFailed = false;

  Future<void> _next() async {
    if (_enabling) {
      return;
    }
    HapticFeedback.selectionClick();

    if (_isLastStep) {
      if (_offersReminders) {
        final state = AppScope.of(context);
        // Senza permesso si entra lo stesso, e il motivo resta visibile
        // nella pagina dopo.
        final messenger = ScaffoldMessenger.of(context);
        setState(() {
          _enabling = true;
          _activationFailed = false;
        });
        final result = await state.enableReminders();
        if (!mounted) {
          return;
        }
        if (result == PushUpdateResult.failed) {
          setState(() {
            _enabling = false;
            _activationFailed = true;
          });
          return;
        }
        showReminderProblem(messenger, state, result);
        setState(() => _enabling = false);
      }
      _finishTutorial();
      return;
    }

    setState(() {
      _step++;
    });
  }

  void _back() {
    if (_step == 0 || _enabling) {
      return;
    }

    HapticFeedback.selectionClick();
    setState(() {
      _step--;
      _activationFailed = false;
    });
  }

  static TextStyle _titleStyle(bool compact) => TextStyle(
    fontFamily: 'Roboto',
    fontSize: compact ? 22 : 26,
    height: 1.15,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
  );

  static TextStyle _descriptionStyle(bool compact) => TextStyle(
    fontFamily: 'Roboto',
    fontSize: compact ? 15 : 16,
    height: 1.42,
  );

  /// Spazio per titolo e descrizione: quanto serve al passo con il
  /// testo più lungo, così la finestra non cambia misura.
  double _textAreaHeight(BuildContext context, double width, bool compact) {
    final scaler = MediaQuery.textScalerOf(context);

    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        textScaler: scaler,
      )..layout(maxWidth: width);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    var title = 0.0;
    var description = 0.0;
    for (final step in _steps) {
      title = math.max(title, measure(step.title, _titleStyle(compact)));
      description = math.max(
        description,
        measure(step.description, _descriptionStyle(compact)),
      );
    }

    return (compact ? 16 : 24) + title + (compact ? 8 : 10) + description + 12;
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = primaryTextColorOf(context);
    final secondaryText = secondaryTextColorOf(context);

    final current = _steps[_step];
    final sectionSteps = _steps
        .where((step) => step.section == current.section)
        .toList();
    final indexInSection = sectionSteps.indexOf(current);

    // Il tasto Indietro del telefono torna al passo prima, come quello in
    // alto; dal primo passo si esce.
    return PopScope(
      canPop: _step == 0 && !_enabling,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _back();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemBarsStyle(context, lightStatusIcons: dark),
        child: Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxHeight < 700;
                final topBar = compact ? 40.0 : 48.0;
                final bottomArea = compact ? 88.0 : 98.0;
                final textWidth = math.min(360.0, constraints.maxWidth - 56);
                final textArea = _textAreaHeight(context, textWidth, compact);

                final windowHeight =
                    (constraints.maxHeight - topBar - textArea - bottomArea)
                        .clamp(170.0, 560.0);

                // La schermata del telefono (390 punti di larghezza) viene
                // rimpicciolita quanto serve perché nella finestra si
                // vedano sempre almeno [_SpotlightWindowState.minVisible]
                // punti in altezza: così niente viene tagliato.
                final maxWidth = (constraints.maxWidth - 40).clamp(
                  240.0,
                  440.0,
                );
                final scale = math.min(
                  maxWidth / _SpotlightWindowState.screen.width,
                  windowHeight / _SpotlightWindowState.minVisible,
                );
                final windowWidth = _SpotlightWindowState.screen.width * scale;

                return Column(
                  children: [
                    SizedBox(
                      height: topBar,
                      child: Row(
                        children: [
                          // Per tornare al passo precedente (anche con uno
                          // swipe verso destra).
                          AnimatedOpacity(
                            duration: const Duration(milliseconds: 180),
                            opacity: _step == 0 ? 0 : 1,
                            child: IgnorePointer(
                              ignoring: _step == 0,
                              child: TextButton.icon(
                                onPressed: _back,
                                style: TextButton.styleFrom(
                                  foregroundColor: accentColorOf(context),
                                  padding: const EdgeInsets.only(
                                    left: 12,
                                    right: 16,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.chevron_left_rounded,
                                  size: 24,
                                ),
                                label: const Text(
                                  'Indietro',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const Spacer(),
                          AnimatedOpacity(
                            duration: const Duration(milliseconds: 180),
                            opacity: _isLastStep && !_offersReminders ? 0 : 1,
                            child: IgnorePointer(
                              ignoring:
                                  _enabling ||
                                  (_isLastStep && !_offersReminders),
                              child: TextButton(
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  _finishTutorial();
                                },
                                style: TextButton.styleFrom(
                                  foregroundColor: accentColorOf(context),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                ),
                                child: Text(
                                  _isLastStep ? 'Più tardi' : 'Salta',
                                  style: TextStyle(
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
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        // Swipe verso sinistra: avanti. Verso destra:
                        // indietro. Basta un movimento breve.
                        onHorizontalDragStart: (_) => _dragDistance = 0,
                        onHorizontalDragUpdate: (details) =>
                            _dragDistance += details.delta.dx,
                        onHorizontalDragEnd: (details) {
                          final velocity = details.primaryVelocity ?? 0;
                          if (_dragDistance < -40 || velocity < -200) {
                            // All'ultimo passo decide solo il pulsante.
                            if (!_isLastStep) {
                              _next();
                            }
                          } else if (_dragDistance > 40 || velocity > 200) {
                            _back();
                          }
                          _dragDistance = 0;
                        },
                        child: Column(
                          children: [
                            SizedBox(
                              height: windowHeight,
                              child: Center(
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 520),
                                  transitionBuilder: _fadeThrough,
                                  child: _SpotlightWindow(
                                    key: ValueKey(current.section),
                                    demo: _demo,
                                    section: current.section,
                                    steps: sectionSteps,
                                    index: indexInSection,
                                    width: windowWidth,
                                    height: windowHeight,
                                    scale: scale,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: SingleChildScrollView(
                                physics: const ClampingScrollPhysics(),
                                padding: EdgeInsets.fromLTRB(
                                  28,
                                  compact ? 16 : 24,
                                  28,
                                  8,
                                ),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 420),
                                  transitionBuilder: _textFadeThrough,
                                  layoutBuilder: _topAlignedLayout,
                                  child: Column(
                                    key: ValueKey(_step),
                                    children: [
                                      Text(
                                        current.title,
                                        textAlign: TextAlign.center,
                                        style: _titleStyle(
                                          compact,
                                        ).copyWith(color: primaryText),
                                      ),
                                      SizedBox(height: compact ? 8 : 10),
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: textWidth,
                                        ),
                                        child: Semantics(
                                          liveRegion: _activationFailed,
                                          child: Text(
                                            _activationFailed
                                                ? 'Non è stato possibile attivare gli avvisi. '
                                                      'Controlla la connessione e riprova.'
                                                : current.description,
                                            textAlign: TextAlign.center,
                                            style: _descriptionStyle(compact)
                                                .copyWith(
                                                  color: _activationFailed
                                                      ? destructiveColorOf(
                                                          context,
                                                        )
                                                      : secondaryText,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        4,
                        20,
                        compact ? 10 : 14,
                      ),
                      child: Column(
                        children: [
                          _PageDots(
                            count: _steps.length,
                            current: _step,
                            color: primaryText,
                          ),
                          SizedBox(height: compact ? 14 : 18),
                          PrimaryButton(
                            text: !_isLastStep
                                ? 'Continua'
                                : _enabling || _offersReminders
                                ? _activationFailed
                                      ? 'Riprova'
                                      : 'Attiva gli avvisi'
                                : widget.replay
                                ? 'Ho capito'
                                : 'Entra in Remind',
                            loading: _enabling,
                            onPressed: _next,
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// FINESTRA CON LA SCHERMATA E IL PUNTO ILLUMINATO
// ==========================================================

enum _PreviewSection { home, calendar, profile }

/// I punti che il tutorial sa illuminare.
enum _Spot {
  nextAssignment,
  upcoming,
  answerButtons,
  cannotButton,
  unavailableDialog,
  calendarMonth,
  notifications,
}

/// Un passo del tutorial: quale schermata e cosa illuminare.
class _TutorialStep {
  final _PreviewSection section;
  final _Spot spot;
  final String title;
  final String description;

  /// Prima di arrivare al punto, mostra un dito che tocca questo.
  final _Spot? tapFirst;

  const _TutorialStep({
    required this.section,
    required this.spot,
    required this.title,
    required this.description,
    this.tapFirst,
  });
}

/// Dove deve andare la "telecamera": il punto da illuminare.
class _Target {
  final _Spot spot;

  const _Target(this.spot);
}

/// Dove sta il punto da illuminare.
class _SpotRects {
  final Rect hole;
  final double radius;

  const _SpotRects(this.hole, {this.radius = 18});
}

/// Inquadratura: dove comincia la parte visibile e il punto illuminato.
class _Shot {
  final double top;
  final Rect hole;
  final double radius;

  const _Shot({required this.top, required this.hole, required this.radius});

  static _Shot lerp(_Shot a, _Shot b, double t) {
    return _Shot(
      top: lerpDouble(a.top, b.top, t)!,
      hole: Rect.lerp(a.hole, b.hole, t)!,
      radius: lerpDouble(a.radius, b.radius, t)!,
    );
  }
}

class _SpotlightWindow extends StatefulWidget {
  final AppState demo;
  final _PreviewSection section;

  /// I passi che si svolgono su questa schermata.
  final List<_TutorialStep> steps;

  /// Il passo da mostrare adesso.
  final int index;

  final double width;
  final double height;
  final double scale;

  const _SpotlightWindow({
    super.key,
    required this.demo,
    required this.section,
    required this.steps,
    required this.index,
    required this.width,
    required this.height,
    required this.scale,
  });

  @override
  State<_SpotlightWindow> createState() => _SpotlightWindowState();
}

class _SpotlightWindowState extends State<_SpotlightWindow>
    with TickerProviderStateMixin {
  /// Le schermate vengono disegnate come su un telefono da 390 × 844
  /// e poi rimpicciolite per stare nella finestra.
  static const Size screen = Size(390, 844);

  /// Altezza (in punti del telefono) che la finestra mostra sempre:
  /// basta per il passo più alto, il mese del calendario con il suo
  /// fumetto.
  static const double minVisible = 440;

  /// Al posto di un punto che non si trova (la schermata è cambiata):
  /// tutta la schermata, senza penombra. Meglio una finestra senza luce
  /// che una finestra vuota.
  static const _SpotRects _noSpot = _SpotRects(
    Rect.fromLTWH(0, 0, 390, 844),
    radius: 0,
  );

  static final RegExp _monthTitle = RegExp(r'^[A-Z][a-zàèéìòù]+ \d{4}$');

  final GlobalKey _screenKey = GlobalKey();

  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );

  late final AnimationController _tap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  Map<_Spot, _SpotRects>? _rects;
  int _attempts = 0;
  late _Target _from;
  late _Target _to;

  /// Cresce a ogni cambio di passo: una sequenza (tocco e poi
  /// finestra) si interrompe se nel frattempo si è andati avanti.
  int _sequence = 0;

  bool get _hasDialog =>
      widget.steps.any((step) => step.spot == _Spot.unavailableDialog);

  bool get _reduceMotion => MediaQuery.of(context).disableAnimations;

  _Target _targetOf(_TutorialStep step) => _Target(step.spot);

  @override
  void initState() {
    super.initState();

    _from = _to = _targetOf(widget.steps[widget.index]);
    _move.value = 1;

    _reveal.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted && !_reduceMotion) {
        _pulse.repeat();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void didUpdateWidget(covariant _SpotlightWindow oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.index != widget.index) {
      _show(widget.index, forward: widget.index > oldWidget.index);
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    _move.dispose();
    _pulse.dispose();
    _tap.dispose();
    super.dispose();
  }

  /// Porta la telecamera sul passo [index]. Andando avanti verso la
  /// finestra "Non posso", prima si vede il dito che tocca il tasto.
  void _show(int index, {required bool forward}) {
    final step = widget.steps[index];
    final token = ++_sequence;

    if (_rects == null) {
      setState(() {
        _from = _to = _targetOf(step);
      });
      return;
    }

    if (forward && step.tapFirst != null && !_reduceMotion) {
      _tapThenShow(step, token);
    } else {
      _goTo(_targetOf(step));
    }
  }

  Future<void> _goTo(_Target target) async {
    // Più strada c'è da fare, più tempo: la telecamera scivola sempre
    // alla stessa andatura, senza scatti.
    if (_rects != null) {
      final a = _shotFor(_to);
      final b = _shotFor(target);
      final distance =
          (a.top - b.top).abs() +
          (a.hole.center - b.hole.center).distance * 0.5;
      _move.duration = Duration(
        milliseconds: (600 + distance * 0.8).clamp(600, 980).round(),
      );
    }

    setState(() {
      _from = _to;
      _to = target;
    });

    if (_reduceMotion) {
      _move.value = 1;
      return;
    }

    try {
      await _move.forward(from: 0).orCancel;
    } on TickerCanceled {
      // Il passo è cambiato di nuovo: va bene così.
    }
  }

  Future<void> _tapThenShow(_TutorialStep step, int token) async {
    await _goTo(_Target(step.tapFirst!));
    if (!mounted || token != _sequence) {
      return;
    }

    try {
      await _tap.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted || token != _sequence) {
      return;
    }

    await _goTo(_targetOf(step));
  }

  void _measure() {
    if (!mounted) {
      return;
    }

    // Qualche fotogramma per trovare tutti i punti; poi si accontenta
    // di quelli trovati.
    final rects = _findRects(lenient: _attempts >= 12);

    if (rects == null) {
      if (_attempts++ < 40) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
        WidgetsBinding.instance.scheduleFrame();
      }
      return;
    }

    setState(() {
      _rects = rects;
    });

    if (_reduceMotion) {
      _reveal.value = 1;
      return;
    }

    // Se il punto sta più in basso, la telecamera parte dall'inizio
    // della schermata e scende piano: serve un po' più di tempo.
    _reveal.duration = Duration(
      milliseconds: _shotFor(_to).top > 0 ? 1350 : 1000,
    );
    _reveal.forward(from: 0);
  }

  Element? _ancestorWhere(Element? start, bool Function(Widget) test) {
    if (start == null) {
      return null;
    }

    Element? found;
    start.visitAncestorElements((ancestor) {
      if (test(ancestor.widget)) {
        found = ancestor;
        return false;
      }
      return true;
    });
    return found;
  }

  Element? _descendantWhere(Element? start, bool Function(Widget) test) {
    Element? found;

    void visit(Element element) {
      if (found != null) {
        return;
      }
      if (test(element.widget)) {
        found = element;
        return;
      }
      element.visitChildren(visit);
    }

    start?.visitChildren(visit);
    return found;
  }

  /// Cerca nella schermata i punti da illuminare e ne calcola la
  /// posizione (nelle misure del telefono da 390 × 844).
  Map<_Spot, _SpotRects>? _findRects({bool lenient = false}) {
    final rootContext = _screenKey.currentContext;
    final rootBox = rootContext?.findRenderObject();
    if (rootContext is! Element || rootBox is! RenderBox || !rootBox.hasSize) {
      return null;
    }

    final texts = <String, Element>{};
    final pressables = <Element>[];
    Element? monthTitle;
    Element? grid;
    Element? dialog;

    void visit(Element element) {
      final widget = element.widget;
      if (widget is Text && widget.data != null) {
        texts.putIfAbsent(widget.data!, () => element);
        if (monthTitle == null && _monthTitle.hasMatch(widget.data!)) {
          monthTitle = element;
        }
      } else if (widget is MonthCalendar) {
        grid ??= element;
      } else if (widget is Pressable) {
        pressables.add(element);
      } else if (widget is UnavailableDialog) {
        dialog ??= element;
      }
      element.visitChildren(visit);
    }

    rootContext.visitChildren(visit);

    Rect? rectOf(Element? element) {
      final box = element?.renderObject;
      if (box is! RenderBox || !box.hasSize || !box.attached) {
        return null;
      }
      return box.localToGlobal(Offset.zero, ancestor: rootBox) & box.size;
    }

    Rect? button(String label) {
      return rectOf(
        _ancestorWhere(texts[label], (w) => w is ButtonStyleButton),
      );
    }

    Rect? row(String title) {
      return rectOf(_ancestorWhere(texts[title], (w) => w is Pressable));
    }

    _SpotRects? measure(_Spot spot) {
      switch (spot) {
        case _Spot.nextAssignment:
          final title = rectOf(
            texts['Prossimo impegno'] ?? texts['Prossimi impegni'],
          );
          final confirm = button('Conferma');
          final cannot = button('Non posso');
          if (title == null || confirm == null || cannot == null) {
            return null;
          }
          final buttons = confirm.expandToInclude(cannot);
          return _SpotRects(
            Rect.fromLTRB(
              buttons.left - 6,
              title.top - 12,
              buttons.right + 6,
              buttons.top - 6,
            ),
          );

        case _Spot.upcoming:
          final header = rectOf(texts['In arrivo']);
          if (header == null) {
            return null;
          }
          final rows =
              pressables
                  .map(rectOf)
                  .whereType<Rect>()
                  .where((rect) => rect.top > header.bottom)
                  .toList()
                ..sort((a, b) => a.top.compareTo(b.top));
          if (rows.isEmpty) {
            return null;
          }
          final last = rows[math.min(1, rows.length - 1)];
          return _SpotRects(
            Rect.fromLTRB(
              rows.first.left - 6,
              header.top - 12,
              rows.first.right + 6,
              last.bottom + 6,
            ),
          );

        case _Spot.answerButtons:
          final confirm = button('Conferma');
          final cannot = button('Non posso');
          if (confirm == null || cannot == null) {
            return null;
          }
          return _SpotRects(confirm.expandToInclude(cannot).inflate(6));

        case _Spot.cannotButton:
          final cannot = button('Non posso');
          return cannot == null ? null : _SpotRects(cannot.inflate(6));

        case _Spot.unavailableDialog:
          final surface = rectOf(
            _descendantWhere(dialog, (w) => w is Material),
          );
          return surface == null
              ? null
              : _SpotRects(surface.inflate(4), radius: 24);

        case _Spot.calendarMonth:
          final title = rectOf(monthTitle);
          final days = rectOf(grid);
          if (title == null || days == null) {
            return null;
          }
          return _SpotRects(
            Rect.fromLTRB(
              days.left - 12,
              title.top - 16,
              days.right + 12,
              days.bottom + 10,
            ),
          );

        case _Spot.notifications:
          final first = row('7 giorni prima');
          final last = row('Nuovi incarichi');
          if (first == null || last == null) {
            return null;
          }
          return _SpotRects(
            Rect.fromLTRB(
              first.left - 4,
              first.top - 4,
              last.right + 4,
              last.bottom + 4,
            ),
          );
      }
    }

    final spots = <_Spot>{
      for (final step in widget.steps) ...[
        step.spot,
        if (step.tapFirst != null) step.tapFirst!,
      ],
    };

    final result = <_Spot, _SpotRects>{};
    for (final spot in spots) {
      var rects = measure(spot);
      if (rects == null && lenient) {
        debugPrint('Tutorial: punto non trovato ($spot)');
        rects = _noSpot;
      }
      if (rects == null) {
        return null;
      }
      result[spot] = rects;
    }
    return result;
  }

  /// Inquadratura di un obiettivo: il punto sta al centro della
  /// finestra.
  _Shot _shotFor(_Target target) {
    final rects = _rects![target.spot]!;
    final hole = rects.hole;
    final frame = hole;

    final visible = widget.height / widget.scale;
    // Se il punto si vede già dall'inizio della schermata, la
    // telecamera resta ferma: si illumina e basta.
    final top = identical(rects, _noSpot) || frame.bottom + 16 <= visible
        ? 0.0
        : (frame.center.dy - visible / 2)
              .clamp(0.0, math.max(0.0, screen.height - visible))
              .toDouble();

    return _Shot(top: top, hole: hole, radius: rects.radius);
  }

  double _dialogOpacity() {
    double openAt(_Target target) =>
        target.spot == _Spot.unavailableDialog ? 1 : 0;

    final t = Curves.easeInOut.transform(_move.value);
    return lerpDouble(openAt(_from), openAt(_to), t)!;
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = accentColorOf(context);
    final scale = widget.scale;

    final preview = RepaintBoundary(
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: KeyedSubtree(
            key: _screenKey,
            child: SizedBox.fromSize(
              size: screen,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: _LiveScreen(
                        demo: widget.demo,
                        section: widget.section,
                      ),
                    ),
                  ),
                  // La finestra che compare toccando "Non posso": è
                  // quella vera, solo non si può usare.
                  if (_hasDialog)
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _move,
                        builder: (context, child) =>
                            Opacity(opacity: _dialogOpacity(), child: child),
                        child: RepaintBoundary(
                          child: _PreviewMedia(
                            child: Stack(
                              children: [
                                const Positioned.fill(
                                  child: ColoredBox(color: Color(0x73000000)),
                                ),
                                Positioned.fill(child: UnavailableDialog()),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // Finché i punti non sono misurati la schermata resta nascosta:
    // compare già inquadrata, con una dissolvenza, senza scatti.
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: AnimatedOpacity(
        opacity: _rects == null ? 0 : 1,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26 * scale / 0.9),
          child: AnimatedBuilder(
            animation: Listenable.merge([_reveal, _move, _pulse, _tap]),
            child: preview,
            builder: (context, child) {
              // All'inizio si vede la schermata, poi la "telecamera" va
              // sul primo punto mentre il resto va in penombra.
              final t = const Interval(
                0.3,
                0.92,
                curve: Curves.easeInOutCubic,
              ).transform(_reveal.value);
              final c = Curves.easeInOutCubic.transform(_move.value);
              final moving = _move.value < 1 && !identical(_from, _to);
              final dim = Colors.black.withValues(
                alpha: (dark ? 0.64 : 0.5) * t,
              );

              _Shot? from;
              _Shot? to;
              var shot = const _Shot(top: 0, hole: Rect.zero, radius: 18);

              if (_rects != null) {
                to = _shotFor(_to);
                from = identical(_from, _to) ? to : _shotFor(_from);
                var current = _Shot.lerp(from, to, c);
                // All'apertura la schermata si vede dall'inizio: se il punto
                // è più in basso, la telecamera ci scende piano mentre
                // arriva la luce. Se si vede già, resta ferma.
                if (identical(_from, _to) && _reveal.value < 1 && to.top > 0) {
                  final pan = const Interval(
                    0.12,
                    0.96,
                    curve: Curves.easeInOutCubic,
                  ).transform(_reveal.value);
                  current = _Shot(
                    top: to.top * pan,
                    hole: current.hole,
                    radius: current.radius,
                  );
                }
                shot = current;
              }

              final pulse = _pulse.value;
              final ringFade = moving ? 1 - 0.85 * math.sin(math.pi * c) : 1.0;

              return OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: 0,
                maxWidth: double.infinity,
                minHeight: 0,
                maxHeight: double.infinity,
                child: Transform(
                  transform: Matrix4.diagonal3Values(scale, scale, 1)
                    ..setTranslationRaw(0, -shot.top * scale, 0),
                  child: SizedBox.fromSize(
                    size: screen,
                    child: Stack(
                      children: [
                        child!,
                        if (from != null && to != null) ...[
                          Positioned.fill(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _SpotlightPainter(
                                  hole: shot.hole,
                                  radius: shot.radius,
                                  dim: dim,
                                  ring: accent.withValues(
                                    alpha: t * ringFade * (0.9 - 0.75 * pulse),
                                  ),
                                  ringSpread: 3 + 7 * pulse,
                                  tap: _tap.isAnimating ? _tap.value : null,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Penombra su tutta la schermata tranne il punto da conoscere, con
/// un contorno che si allarga piano piano (come un invito a toccare)
/// e, quando serve, il cerchio di un dito che tocca.
class _SpotlightPainter extends CustomPainter {
  final Rect hole;
  final double radius;
  final Color dim;
  final Color ring;
  final double ringSpread;
  final double? tap;

  const _SpotlightPainter({
    required this.hole,
    required this.radius,
    required this.dim,
    required this.ring,
    required this.ringSpread,
    required this.tap,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(hole, Radius.circular(radius));

    final shade = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(rrect);
    canvas.drawPath(shade, Paint()..color = dim);

    canvas.drawRRect(
      rrect.inflate(ringSpread),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = ring,
    );

    final tap = this.tap;
    if (tap != null) {
      final center = hole.center;
      final fade = 1 - tap;
      canvas.drawCircle(
        center,
        14 + 30 * tap,
        Paint()..color = Colors.white.withValues(alpha: 0.32 * fade),
      );
      canvas.drawCircle(
        center,
        13,
        Paint()..color = Colors.white.withValues(alpha: 0.6 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.hole != hole ||
        oldDelegate.radius != radius ||
        oldDelegate.dim != dim ||
        oldDelegate.ring != ring ||
        oldDelegate.ringSpread != ringSpread ||
        oldDelegate.tap != tap;
  }
}

/// Misure di un telefono da 390 × 844 per le anteprime.
class _PreviewMedia extends StatelessWidget {
  final Widget child;

  const _PreviewMedia({required this.child});

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        size: _SpotlightWindowState.screen,
        padding: const EdgeInsets.only(top: 47, bottom: 34),
        viewPadding: const EdgeInsets.only(top: 47, bottom: 34),
        viewInsets: EdgeInsets.zero,
        textScaler: TextScaler.noScaling,
      ),
      child: child,
    );
  }
}

/// Una schermata dell'app con i dati di esempio. Non è interattiva:
/// serve solo a mostrare com'è fatta.
class _LiveScreen extends StatelessWidget {
  final AppState demo;
  final _PreviewSection section;

  const _LiveScreen({required this.demo, required this.section});

  @override
  Widget build(BuildContext context) {
    final Widget page = switch (section) {
      _PreviewSection.home => const HomeScreen(),
      _PreviewSection.calendar => const CalendarScreen(),
      _PreviewSection.profile => const ProfileScreen(),
    };

    return _PreviewMedia(
      child: AppScope(
        notifier: demo,
        child: PrimaryScrollController.none(
          child: Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: HeaderSafeArea(bottom: false, child: page),
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// DATI DI ESEMPIO
//
// Uno stato separato da quello vero: non legge e non scrive
// nulla sul server.
// ==========================================================

/// Gli incarichi finti del tutorial, con date vere rispetto a [now].
///
/// Il prossimo, da confermare, è il primo mercoledì dopo oggi: è lui il
/// «Prossimo impegno» con i tasti «Conferma» e «Non posso». Quelli già
/// confermati stanno nei mercoledì passati, mai oggi: se cadessero oggi
/// sarebbero loro il prossimo impegno e il tutorial non troverebbe i
/// tasti da illuminare. I servizi della settimana vanno da lunedì a
/// domenica.
@visibleForTesting
List<Assignment> tutorialDemoAssignments(DateTime now) {
  DateTime day(DateTime from, int offset) =>
      DateTime(from.year, from.month, from.day + offset);

  final today = DateTime(now.year, now.month, now.day);
  var midweek = day(today, 1);
  while (midweek.weekday != DateTime.wednesday) {
    midweek = day(midweek, 1);
  }
  var lastMidweek = day(today, -1);
  while (lastMidweek.weekday != DateTime.wednesday) {
    lastMidweek = day(lastMidweek, -1);
  }

  return [
    Assignment(
      id: 'demo-1',
      type: 'Preghiera iniziale',
      date: midweek,
      time: '19:15',
      durationMinutes: 0,
      location: 'Sala del Regno',
    ),
    Assignment(
      id: 'demo-2',
      type: 'Microfonista',
      title: 'Mic. 1 Bagni',
      date: day(midweek, 5),
      endDate: day(midweek, 11),
      time: '',
      durationMinutes: 0,
    ),
    Assignment(
      id: 'demo-3',
      type: 'Iniziare una conversazione',
      title: '4. Iniziare una conversazione',
      date: day(midweek, 14),
      time: '19:46',
      durationMinutes: 3,
      assistantName: 'Giulia Neri',
    ),
    Assignment(
      id: 'demo-4',
      type: 'Preghiera finale',
      date: day(midweek, 21),
      time: '20:54',
      durationMinutes: 0,
      status: AssignmentStatus.confirmed,
    ),
    Assignment(
      id: 'demo-5',
      type: 'Preghiera iniziale',
      date: lastMidweek,
      time: '19:15',
      durationMinutes: 0,
      status: AssignmentStatus.confirmed,
    ),
    Assignment(
      id: 'demo-6',
      type: 'Gemme spirituali',
      title: '2. Gemme spirituali',
      date: day(lastMidweek, -7),
      time: '19:31',
      durationMinutes: 10,
      status: AssignmentStatus.confirmed,
    ),
  ];
}

class _DemoAppState extends AppState {
  _DemoAppState() {
    name = 'Mario';
    surname = 'Rossi';
    notify1Day = true;
    notifySameDay = true;
    notifyChanges = true;

    assignments.addAll(tutorialDemoAssignments(DateTime.now()));
  }

  @override
  Future<bool> loadCurrentUserData() async => true;

  @override
  Future<void> loadMyAssignments({bool silent = false}) async {}

  @override
  Future<void> loadPersonalEvents({bool silent = false}) async {}

  @override
  Future<void> loadMyUnavailability({bool silent = false}) async {}

  @override
  Future<void> loadNewAssignmentDigest({bool silent = false}) async {}
}

// ==========================================================
// ELEMENTI DEL TUTORIAL
// ==========================================================

/// Indicatore dei passi essenziale: il puntino attivo è pieno, gli
/// altri sono attenuati.
class _PageDots extends StatelessWidget {
  final int count;
  final int current;
  final Color color;

  const _PageDots({
    required this.count,
    required this.current,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Passo ${current + 1} di $count',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(count, (index) {
          final selected = index == current;

          return AnimatedContainer(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 4.5),
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: selected ? color : color.withValues(alpha: 0.24),
              shape: BoxShape.circle,
            ),
          );
        }),
      ),
    );
  }
}
