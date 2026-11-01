import 'package:flutter/material.dart';



import '../state/app_state.dart';



import '../theme/app_colors.dart';



import 'calendar_screen.dart';



import 'home_screen.dart';



import 'profile_screen.dart';



bool _isDarkTheme(BuildContext context) =>

    Theme.of(context).brightness == Brightness.dark;



Color _shellBackground(BuildContext context) =>

    Theme.of(context).scaffoldBackgroundColor;



Color _navigationBackground(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.navigation : Colors.white;



Color _navigationBorder(BuildContext context) =>

    _isDarkTheme(context)

        ? Colors.white.withValues(alpha: 0.08)

        : const Color(0xFFD9CFDE);



Color _navigationSelected(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.confirmed : AppColors.purple;



Color _navigationUnselected(BuildContext context) =>

    _isDarkTheme(context)

        ? Colors.white.withValues(alpha: 0.65)

        : const Color(0xFF726B76);



class ShellScreen extends StatefulWidget {



  final int initialIndex;



  const ShellScreen({



    super.key,



    this.initialIndex = 0,



  });



  @override



  State<ShellScreen> createState() => _ShellScreenState();



}



class _ShellScreenState extends State<ShellScreen> with WidgetsBindingObserver {



  late int _index;



  // Serve per ricreare il Calendario ogni volta che viene aperto,



  // così torna automaticamente sulla data odierna.



  int _calendarSession = 0;

  bool _newAssignmentsSheetOpen = false;

  @override
  void initState() {



    super.initState();

    WidgetsBinding.instance.addObserver(this);

    // Ora esistono soltanto:



    // 0 = Home



    // 1 = Calendario



    // 2 = Profilo



    //



    // Se qualche vecchio punto dell'app dovesse ancora passare



    // l'indice 3, lo portiamo automaticamente a Profilo.



    if (widget.initialIndex <= 0) {



      _index = 0;



    } else if (widget.initialIndex == 1) {



      _index = 1;



    } else {

      _index = 2;

    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showNewAssignmentDigestIfNeeded();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAfterResume();
    }
  }

  Future<void> _refreshAfterResume() async {
    if (!mounted) return;

    final appState = AppScope.of(context);
    await appState.loadCurrentUserData();

    if (!mounted) return;
    await _showNewAssignmentDigestIfNeeded();
  }

  Future<void> _showNewAssignmentDigestIfNeeded() async {
    if (!mounted || _newAssignmentsSheetOpen) return;

    final state = AppScope.of(context);
    final notices = List<NewAssignmentNotice>.from(
      state.pendingNewAssignmentNotices,
    );

    if (notices.isEmpty) return;

    _newAssignmentsSheetOpen = true;

    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) {
          return _NewAssignmentsDigestSheet(
            notices: notices,
          );
        },
      );

      state.consumeNewAssignmentDigest();
    } finally {
      _newAssignmentsSheetOpen = false;
    }
  }

  void _selectPage(int index) {



    final openingCalendar = index == 1;



    if (_index != index || openingCalendar) {



      setState(() {



        _index = index;



        // Ogni volta che si entra nel Calendario



        // CalendarScreen viene ricreato.



        //



        // In questo modo parte sempre dal giorno corrente.



        if (openingCalendar) {



          _calendarSession++;



        }



      });



    }



    final state = AppScope.of(context);



    // HOME



    if (index == 0) {



      state.loadMyAssignments(



        silent: true,



      );



      state.loadPersonalEvents(



        silent: true,



      );



    }



    // CALENDARIO



    else if (index == 1) {



      state.loadMyAssignments(



        silent: true,



      );



      state.loadPersonalEvents(



        silent: true,



      );



    }



    // PROFILO



    //



    // Non dobbiamo caricare nulla di specifico



    // relativo alla vecchia sezione Disponibilità.



  }



  @override



  Widget build(BuildContext context) {



    final pages = [



      const HomeScreen(),



      CalendarScreen(



        key: ValueKey<int>(



          _calendarSession,



        ),



      ),



      const ProfileScreen(),



    ];



    return Scaffold(



      backgroundColor: _shellBackground(context),



      body: SafeArea(



        bottom: false,



        child: IndexedStack(



          index: _index,



          children: pages,



        ),



      ),



      bottomNavigationBar: SafeArea(



        top: false,



        child: Container(



          height: 70,



          decoration: BoxDecoration(



            color: _navigationBackground(context),



            border: Border(



              top: BorderSide(



                color: _navigationBorder(context),



                width: 1,



              ),



            ),



          ),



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



    );



  }



}



// ==========================================================
// RIEPILOGO NUOVI INCARICHI
// ==========================================================

class _NewAssignmentsDigestSheet extends StatelessWidget {
  final List<NewAssignmentNotice> notices;

  const _NewAssignmentsDigestSheet({
    required this.notices,
  });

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

    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(28),
          ),
        ),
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
                          'Sono stati aggiunti mentre non stavi usando Remind.',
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
                    icon: Icon(
                      Icons.close_rounded,
                      color: secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 8),
                itemCount: notices.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  color: divider,
                ),
                itemBuilder: (context, index) {
                  final notice = notices[index];
                  final title = notice.type.trim().isNotEmpty
                      ? notice.type.trim()
                      : notice.displayTitle;
                  final detail = notice.title?.trim() ?? '';

                  final meta = <String>[
                    _dateLabel(notice.date),
                    if (notice.time.trim().isNotEmpty) notice.time.trim(),
                    if (notice.location?.trim().isNotEmpty == true)
                      notice.location!.trim(),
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
                              Text(
                                title,
                                style: TextStyle(
                                  color: primaryText,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (detail.isNotEmpty && detail != title) ...[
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
                                  fontSize: 12.5,
                                ),
                              ),
                              if (notice.isAssistant) ...[
                                const SizedBox(height: 5),
                                Text(
                                  'Assistente',
                                  style: TextStyle(
                                    color: _navigationSelected(context),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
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
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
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



enum _NavIconKind {



  home,



  calendar,



  person,



}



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



    return InkWell(



      onTap: onTap,



      child: Column(



        mainAxisAlignment: MainAxisAlignment.center,



        children: [



          CustomPaint(



            size: const Size.square(



              24,



            ),



            painter: _NavIconPainter(



              kind: kind,



              color: color,



            ),



          ),



          const SizedBox(



            height: 4,



          ),



          Text(



            label,



            maxLines: 1,



            overflow: TextOverflow.fade,



            softWrap: false,



            style: TextStyle(



              fontSize: 12,



              height: 1,



              color: color,



              fontWeight: FontWeight.w400,



            ),



          ),



        ],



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



  _NavIconPainter({



    required this.kind,



    required this.color,



  });



  @override



  void paint(



    Canvas canvas,



    Size size,



  ) {



    final scale = size.width / 24;



    final paint = Paint()



      ..color = color



      ..style = PaintingStyle.stroke



      ..strokeWidth = 1.8 * scale



      ..strokeCap = StrokeCap.round



      ..strokeJoin = StrokeJoin.round;



    switch (kind) {



      // ======================================================



      // HOME



      // ======================================================



      case _NavIconKind.home:



        final roof = Path()



          ..moveTo(



            3 * scale,



            10.5 * scale,



          )



          ..lineTo(



            12 * scale,



            3 * scale,



          )



          ..lineTo(



            21 * scale,



            10.5 * scale,



          );



        canvas.drawPath(



          roof,



          paint,



        );



        final house = Path()



          ..moveTo(



            5.5 * scale,



            9.5 * scale,



          )



          ..lineTo(



            5.5 * scale,



            21 * scale,



          )



          ..lineTo(



            18.5 * scale,



            21 * scale,



          )



          ..lineTo(



            18.5 * scale,



            9.5 * scale,



          );



        canvas.drawPath(



          house,



          paint,



        );



        break;



      // ======================================================



      // CALENDARIO



      // ======================================================



      case _NavIconKind.calendar:



        canvas.drawRRect(



          RRect.fromRectAndRadius(



            Rect.fromLTWH(



              3 * scale,



              5 * scale,



              18 * scale,



              16 * scale,



            ),



            Radius.circular(



              2 * scale,



            ),



          ),



          paint,



        );



        canvas.drawLine(



          Offset(



            8 * scale,



            3 * scale,



          ),



          Offset(



            8 * scale,



            7 * scale,



          ),



          paint,



        );



        canvas.drawLine(



          Offset(



            16 * scale,



            3 * scale,



          ),



          Offset(



            16 * scale,



            7 * scale,



          ),



          paint,



        );



        canvas.drawLine(



          Offset(



            3 * scale,



            10 * scale,



          ),



          Offset(



            21 * scale,



            10 * scale,



          ),



          paint,



        );



        break;



      // ======================================================



      // PROFILO



      // ======================================================



      case _NavIconKind.person:



        canvas.drawCircle(



          Offset(



            12 * scale,



            8 * scale,



          ),



          4 * scale,



          paint,



        );



        final shoulders = Path()



          ..moveTo(



            4.5 * scale,



            21 * scale,



          )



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



        canvas.drawPath(



          shoulders,



          paint,



        );



        break;



    }



  }



  @override



  bool shouldRepaint(



    covariant _NavIconPainter oldDelegate,



  ) {



    return oldDelegate.kind != kind ||



        oldDelegate.color != color;



  }



}
