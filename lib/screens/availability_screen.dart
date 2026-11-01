import 'package:flutter/material.dart';







import '../models/assignment.dart';



import '../models/unavailability_period.dart';



import '../state/app_state.dart';



import '../theme/app_colors.dart';



import '../widgets/common.dart';





bool _isDarkTheme(BuildContext context) =>

    Theme.of(context).brightness == Brightness.dark;



Color _pageBackground(BuildContext context) =>

    Theme.of(context).scaffoldBackgroundColor;



Color _surfaceColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.surface : Colors.white;



Color _surfaceAltColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.surfaceAlt : const Color(0xFFF3EFF5);



Color _infoSurfaceColor(BuildContext context) =>

    _isDarkTheme(context) ? const Color(0xFF29252D) : const Color(0xFFF5EFF8);



Color _primaryTextColor(BuildContext context) =>

    _isDarkTheme(context) ? Colors.white : const Color(0xFF241F27);



Color _secondaryTextColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF6E6872);



Color _accentColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;



Color _countBackground(BuildContext context) =>

    _isDarkTheme(context) ? const Color(0xFF302938) : const Color(0xFFECE3F1);



Color _selectedModeSurface(BuildContext context) =>

    _isDarkTheme(context) ? const Color(0xFF342B3A) : const Color(0xFFF0E8F4);



Color _borderColor(BuildContext context, {double darkAlpha = 0.09}) =>

    _isDarkTheme(context)

        ? Colors.white.withValues(alpha: darkAlpha)

        : Colors.black.withValues(alpha: 0.08);







const _availabilityMonths = [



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







const _availabilityWeekdays = [



  'Lunedì',



  'Martedì',



  'Mercoledì',



  'Giovedì',



  'Venerdì',



  'Sabato',



  'Domenica',



];







DateTime _availabilityDayOnly(DateTime value) {



  return DateTime(



    value.year,



    value.month,



    value.day,



  );



}







String _availabilityDate(DateTime date) {



  return '${_availabilityWeekdays[date.weekday - 1]} '



      '${date.day} '



      '${_availabilityMonths[date.month - 1]} '



      '${date.year}';



}







String _availabilityPeriodLabel(



  UnavailabilityPeriod period,



) {



  if (period.isSingleDay) {



    return _availabilityDate(



      period.startDate,



    );



  }







  if (period.startDate.year == period.endDate.year &&



      period.startDate.month == period.endDate.month) {



    return '${period.startDate.day}–'



        '${period.endDate.day} '



        '${_availabilityMonths[period.startDate.month - 1]} '



        '${period.startDate.year}';



  }







  return '${period.startDate.day} '



      '${_availabilityMonths[period.startDate.month - 1]} '



      '– ${period.endDate.day} '



      '${_availabilityMonths[period.endDate.month - 1]} '



      '${period.endDate.year}';



}







String _assignmentShortLabel(



  Assignment assignment,



) {



  final date = assignment.date;







  return '${assignment.displayTitle} · '



      '${date.day} '



      '${_availabilityMonths[date.month - 1]}';



}







class AvailabilityScreen extends StatefulWidget {



  const AvailabilityScreen({



    super.key,



  });







  @override



  State<AvailabilityScreen> createState() => _AvailabilityScreenState();



}







class _AvailabilityScreenState extends State<AvailabilityScreen> {



  bool _initialLoading = true;







  @override



  void initState() {



    super.initState();







    WidgetsBinding.instance.addPostFrameCallback(



      (_) {



        if (!mounted) {



          return;



        }







        _loadInitialData();



      },



    );



  }







  Future<void> _loadInitialData() async {



    final state = AppScope.of(



      context,



    );







    try {



      await state.loadMyUnavailability();







      if (state.assignments.isEmpty) {



        await state.loadMyAssignments(



          silent: true,



        );



      }



    } finally {



      if (mounted) {



        setState(



          () {



            _initialLoading = false;



          },



        );



      }



    }



  }







  Future<void> _refresh() async {



    final state = AppScope.of(



      context,



    );







    await Future.wait([



      state.loadMyUnavailability(



        silent: true,



      ),



      state.loadMyAssignments(



        silent: true,



      ),



    ]);



  }







  Future<void> _openEditor({



    UnavailabilityPeriod? period,



  }) async {



    await showModalBottomSheet<void>(



      context: context,



      isScrollControlled: true,



      backgroundColor: _surfaceColor(context),



      useSafeArea: true,



      builder: (_) => _UnavailabilityEditorSheet(



        period: period,



      ),



    );



  }







  Future<void> _deletePeriod(



    UnavailabilityPeriod period,



  ) async {



    final confirm = await showDialog<bool>(



      context: context,



      builder: (dialogContext) => AlertDialog(



        backgroundColor: _surfaceColor(context),



        title: Text(



          'Eliminare l’indisponibilità?',



        ),



        content: Text(



          'Verrà rimosso il periodo ${_availabilityPeriodLabel(period)}.',



          style: TextStyle(



            color: _secondaryTextColor(context),



          ),



        ),



        actions: [



          TextButton(



            onPressed: () => Navigator.pop(



              dialogContext,



              false,



            ),



            child: const Text(



              'Annulla',



            ),



          ),



          FilledButton(



            onPressed: () => Navigator.pop(



              dialogContext,



              true,



            ),



            style: FilledButton.styleFrom(



              backgroundColor: AppColors.buttonPurple,



            ),



            child: const Text(



              'Elimina',



            ),



          ),



        ],



      ),



    );







    if (confirm != true || !mounted) {



      return;



    }







    try {



      await AppScope.of(



        context,



      ).deleteUnavailability(



        period.id,



      );







      if (!mounted) {



        return;



      }







      ScaffoldMessenger.of(



        context,



      ).showSnackBar(



        const SnackBar(



          content: Text(



            'Indisponibilità eliminata.',



          ),



        ),



      );



    } catch (error) {



      if (!mounted) {



        return;



      }







      showFriendlyErrorSnackBar(

        context,

        error,

        fallback:

            'Non è stato possibile eliminare l’indisponibilità. Riprova.',

      );



    }



  }







  @override



  Widget build(



    BuildContext context,



  ) {



    final state = AppScope.of(



      context,



    );







    final periods = state.upcomingUnavailabilityPeriods;







    final activeToday = state.activeUnavailabilityToday;







    return Scaffold(



      backgroundColor: _pageBackground(context),



      body: SafeArea(



        bottom: false,



        child: Column(



          children: [



            Container(



              width: double.infinity,



              color: AppColors.purple,



              padding: const EdgeInsets.fromLTRB(



                22,



                26,



                22,



                24,



              ),



              child: const Column(



                crossAxisAlignment: CrossAxisAlignment.start,



                children: [



                  Row(



                    children: [



                      Icon(



                        Icons.event_busy_outlined,



                        size: 28,



                        color: Colors.white,



                      ),



                      SizedBox(



                        width: 10,



                      ),



                      Text(



                        'Disponibilità',



                        style: TextStyle(



                          fontSize: 30,



                          fontWeight: FontWeight.w800,



                          letterSpacing: -0.6,



                        ),



                      ),



                    ],



                  ),



                  SizedBox(



                    height: 8,



                  ),



                  Text(



                    'Comunica in anticipo quando non puoi ricevere nuovi incarichi.',



                    style: TextStyle(



                      fontSize: 14,



                      height: 1.35,



                      color: Color(



                        0xFFD8D0DC,



                      ),



                    ),



                  ),



                ],



              ),



            ),



            Expanded(



              child: RefreshIndicator(



                color: _accentColor(context),



                backgroundColor: _surfaceColor(context),



                onRefresh: _refresh,



                child: ListView(



                  physics: const AlwaysScrollableScrollPhysics(



                    parent: BouncingScrollPhysics(),



                  ),



                  padding: const EdgeInsets.fromLTRB(



                    18,



                    18,



                    18,



                    30,



                  ),



                  children: [



                    _TodayAvailabilityCard(



                      activePeriod: activeToday,



                    ),



                    const SizedBox(



                      height: 14,



                    ),



                    const _AssignmentSeparationCard(),



                    const SizedBox(



                      height: 22,



                    ),



                    SizedBox(



                      height: 54,



                      child: FilledButton.icon(



                        onPressed: () => _openEditor(),



                        style: FilledButton.styleFrom(



                          backgroundColor: AppColors.buttonPurple,



                          foregroundColor: Colors.white,



                          shape: RoundedRectangleBorder(



                            borderRadius: BorderRadius.circular(



                              17,



                            ),



                          ),



                        ),



                        icon: const Icon(



                          Icons.add_rounded,



                        ),



                        label: const Text(



                          'Aggiungi indisponibilità',



                          style: TextStyle(



                            fontSize: 16,



                            fontWeight: FontWeight.w700,



                          ),



                        ),



                      ),



                    ),



                    const SizedBox(



                      height: 26,



                    ),



                    Row(



                      children: [



                        const Expanded(



                          child: Text(



                            'Prossimi periodi',



                            style: TextStyle(



                              fontSize: 20,



                              fontWeight: FontWeight.w800,



                            ),



                          ),



                        ),



                        Container(



                          constraints: const BoxConstraints(



                            minWidth: 28,



                          ),



                          height: 26,



                          padding: const EdgeInsets.symmetric(



                            horizontal: 8,



                          ),



                          alignment: Alignment.center,



                          decoration: BoxDecoration(



                            color: _countBackground(context),



                            borderRadius: BorderRadius.circular(



                              999,



                            ),



                          ),



                          child: Text(



                            '${periods.length}',



                            style: TextStyle(



                              fontSize: 12,



                              fontWeight: FontWeight.w700,



                              color: _accentColor(context),



                            ),



                          ),



                        ),



                      ],



                    ),



                    const SizedBox(



                      height: 11,



                    ),



                    if (_initialLoading && periods.isEmpty)



                      Padding(



                        padding: EdgeInsets.only(



                          top: 26,



                        ),



                        child: Center(



                          child: CircularProgressIndicator(



                            color: _accentColor(context),



                          ),



                        ),



                      )



                    else if (state.unavailabilityError != null &&



                        periods.isEmpty)



                      _AvailabilityErrorCard(



                        message:

                            'Non è stato possibile caricare le indisponibilità. Riprova.',



                        onRetry: () async {



                          setState(



                            () {



                              _initialLoading = true;



                            },



                          );







                          await _loadInitialData();



                        },



                      )



                    else if (periods.isEmpty)



                      const _NoUnavailabilityCard()



                    else



                      ...periods.map(



                        (period) => Padding(



                          padding: const EdgeInsets.only(



                            bottom: 11,



                          ),



                          child: _UnavailabilityCard(



                            period: period,



                            onEdit: () => _openEditor(



                              period: period,



                            ),



                            onDelete: () => _deletePeriod(



                              period,



                            ),



                          ),



                        ),



                      ),



                  ],



                ),



              ),



            ),



          ],



        ),



      ),



    );



  }



}







class _TodayAvailabilityCard extends StatelessWidget {



  final UnavailabilityPeriod? activePeriod;







  const _TodayAvailabilityCard({



    required this.activePeriod,



  });







  @override



  Widget build(



    BuildContext context,



  ) {



    final unavailable = activePeriod != null;







    return AppCard(



      child: Row(



        crossAxisAlignment: CrossAxisAlignment.start,



        children: [



          Container(



            width: 46,



            height: 46,



            decoration: BoxDecoration(



              color: unavailable



                  ? AppColors.unavailable.withValues(



                      alpha: 0.12,



                    )



                  : _accentColor(context).withValues(alpha: 0.10),



              borderRadius: BorderRadius.circular(



                15,



              ),



            ),



            child: Icon(



              unavailable



                  ? Icons.event_busy_outlined



                  : Icons.event_available_outlined,



              color: unavailable



                  ? AppColors.unavailable



                  : _accentColor(context),



            ),



          ),



          const SizedBox(



            width: 13,



          ),



          Expanded(



            child: Column(



              crossAxisAlignment: CrossAxisAlignment.start,



              children: [



                Text(



                  unavailable



                      ? 'Oggi hai indicato che non sei disponibile'



                      : 'Oggi risulti disponibile',



                  style: const TextStyle(



                    fontSize: 16,



                    height: 1.25,



                    fontWeight: FontWeight.w800,



                  ),



                ),



                const SizedBox(



                  height: 5,



                ),



                Text(



                  unavailable



                      ? 'Periodo: ${_availabilityPeriodLabel(activePeriod!)}'



                      : 'Non hai segnalato indisponibilità per oggi.',



                  style: TextStyle(



                    fontSize: 12,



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







class _AssignmentSeparationCard extends StatelessWidget {



  const _AssignmentSeparationCard();







  @override



  Widget build(



    BuildContext context,



  ) {



    return Container(



      width: double.infinity,



      padding: const EdgeInsets.all(



        15,



      ),



      decoration: BoxDecoration(



        color: _infoSurfaceColor(context),



        borderRadius: BorderRadius.circular(



          18,



        ),



        border: Border.all(



          color: _accentColor(context).withValues(alpha: 0.14),



        ),



      ),



      child: Row(



        crossAxisAlignment: CrossAxisAlignment.start,



        children: [



          Icon(



            Icons.info_outline_rounded,



            size: 20,



            color: _accentColor(context),



          ),



          SizedBox(



            width: 11,



          ),



          Expanded(



            child: Column(



              crossAxisAlignment: CrossAxisAlignment.start,



              children: [



                Text(



                  'Questa sezione serve prima dell’assegnazione',



                  style: TextStyle(



                    fontSize: 14,



                    fontWeight: FontWeight.w700,



                  ),



                ),



                SizedBox(



                  height: 4,



                ),



                Text(



                  'Se hai già ricevuto un incarico e non puoi svolgerlo, '



                  'apri quell’incarico dalla Home e usa “Non posso”. '



                  'Le indisponibilità inserite qui non modificano incarichi già assegnati.',



                  style: TextStyle(



                    fontSize: 12,



                    height: 1.45,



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







class _UnavailabilityCard extends StatelessWidget {



  final UnavailabilityPeriod period;







  final VoidCallback onEdit;







  final VoidCallback onDelete;







  const _UnavailabilityCard({



    required this.period,



    required this.onEdit,



    required this.onDelete,



  });







  @override



  Widget build(



    BuildContext context,



  ) {



    final today = _availabilityDayOnly(



      DateTime.now(),



    );







    final active = period.contains(



      today,



    );







    return AppCard(



      padding: const EdgeInsets.fromLTRB(



        15,



        14,



        10,



        14,



      ),



      child: Row(



        crossAxisAlignment: CrossAxisAlignment.start,



        children: [



          Container(



            width: 44,



            height: 44,



            decoration: BoxDecoration(



              color: _countBackground(context),



              borderRadius: BorderRadius.circular(



                14,



              ),



            ),



            child: Icon(



              active



                  ? Icons.do_not_disturb_on_outlined



                  : Icons.date_range_outlined,



              color: _accentColor(context),



            ),



          ),



          const SizedBox(



            width: 12,



          ),



          Expanded(



            child: Column(



              crossAxisAlignment: CrossAxisAlignment.start,



              children: [



                Row(



                  children: [



                    Expanded(



                      child: Text(



                        period.isSingleDay



                            ? 'Non disponibile'



                            : 'Non disponibile per un periodo',



                        style: const TextStyle(



                          fontSize: 15,



                          fontWeight: FontWeight.w800,



                        ),



                      ),



                    ),



                    if (active)



                      Container(



                        padding: const EdgeInsets.symmetric(



                          horizontal: 8,



                          vertical: 4,



                        ),



                        decoration: BoxDecoration(



                          color: _accentColor(context).withValues(alpha: 0.10),



                          borderRadius: BorderRadius.circular(



                            999,



                          ),



                        ),



                        child: Text(



                          'IN CORSO',



                          style: TextStyle(



                            fontSize: 9,



                            fontWeight: FontWeight.w800,



                            letterSpacing: 0.5,



                            color: _accentColor(context),



                          ),



                        ),



                      ),



                  ],



                ),



                const SizedBox(



                  height: 5,



                ),



                Text(



                  _availabilityPeriodLabel(



                    period,



                  ),



                  style: TextStyle(



                    fontSize: 13,



                    color: _secondaryTextColor(context),



                  ),



                ),



                if (period.note != null && period.note!.trim().isNotEmpty) ...[



                  const SizedBox(



                    height: 8,



                  ),



                  Text(



                    period.note!,



                    style: TextStyle(



                      fontSize: 12,



                      height: 1.4,



                      color: _secondaryTextColor(context),



                    ),



                  ),



                ],



              ],



            ),



          ),



          PopupMenuButton<String>(



            color: _surfaceColor(context),



            icon: Icon(



              Icons.more_horiz_rounded,



              color: _secondaryTextColor(context),



            ),



            onSelected: (value) {



              if (value == 'edit') {



                onEdit();



              } else if (value == 'delete') {



                onDelete();



              }



            },



            itemBuilder: (_) => const [



              PopupMenuItem(



                value: 'edit',



                child: Row(



                  children: [



                    Icon(



                      Icons.edit_outlined,



                      size: 19,



                    ),



                    SizedBox(



                      width: 10,



                    ),



                    Text(



                      'Modifica',



                    ),



                  ],



                ),



              ),



              PopupMenuItem(



                value: 'delete',



                child: Row(



                  children: [



                    Icon(



                      Icons.delete_outline_rounded,



                      size: 19,



                    ),



                    SizedBox(



                      width: 10,



                    ),



                    Text(



                      'Elimina',



                    ),



                  ],



                ),



              ),



            ],



          ),



        ],



      ),



    );



  }



}







class _UnavailabilityEditorSheet extends StatefulWidget {



  final UnavailabilityPeriod? period;







  const _UnavailabilityEditorSheet({



    this.period,



  });







  @override



  State<_UnavailabilityEditorSheet> createState() =>



      _UnavailabilityEditorSheetState();



}







class _UnavailabilityEditorSheetState



    extends State<_UnavailabilityEditorSheet> {



  late DateTime _startDate;







  late DateTime _endDate;







  late bool _singleDay;







  late TextEditingController _noteController;







  bool _saving = false;







  String? _error;







  @override



  void initState() {



    super.initState();







    final today = _availabilityDayOnly(



      DateTime.now(),



    );







    _startDate = widget.period?.startDate ?? today;







    _endDate = widget.period?.endDate ?? today;







    _singleDay = widget.period?.isSingleDay ?? true;







    _noteController = TextEditingController(



      text: widget.period?.note ?? '',



    );



  }







  @override



  void dispose() {



    _noteController.dispose();







    super.dispose();



  }







  Future<void> _pickStartDate() async {



    final today = _availabilityDayOnly(



      DateTime.now(),



    );







    final earliest =



        widget.period != null && widget.period!.startDate.isBefore(today)



            ? widget.period!.startDate



            : today;







    final selected = await showDatePicker(



      context: context,



      initialDate: _startDate.isBefore(earliest) ? earliest : _startDate,



      firstDate: earliest,



      lastDate: DateTime(



        today.year + 3,



        12,



        31,



      ),



    );







    if (selected == null || !mounted) {



      return;



    }







    setState(



      () {



        _startDate = _availabilityDayOnly(



          selected,



        );







        if (_singleDay || _endDate.isBefore(_startDate)) {



          _endDate = _startDate;



        }



      },



    );



  }







  Future<void> _pickEndDate() async {



    final selected = await showDatePicker(



      context: context,



      initialDate: _endDate.isBefore(_startDate) ? _startDate : _endDate,



      firstDate: _startDate,



      lastDate: DateTime(



        DateTime.now().year + 3,



        12,



        31,



      ),



    );







    if (selected == null || !mounted) {



      return;



    }







    setState(



      () {



        _endDate = _availabilityDayOnly(



          selected,



        );



      },



    );



  }







  Future<void> _save() async {



    if (_saving) {



      return;



    }







    final state = AppScope.of(



      context,



    );







    final effectiveEndDate = _singleDay ? _startDate : _endDate;







    final overlaps = state.assignmentsOverlappingPeriod(



      _startDate,



      effectiveEndDate,



    );







    if (overlaps.isNotEmpty) {



      final continueSaving = await _confirmExistingAssignments(



        overlaps,



      );







      if (continueSaving != true || !mounted) {



        return;



      }



    }







    setState(



      () {



        _saving = true;



        _error = null;



      },



    );







    try {



      await state.saveUnavailability(



        id: widget.period?.id,



        startDate: _startDate,



        endDate: effectiveEndDate,



        note: _noteController.text.trim(),



      );







      if (!mounted) {



        return;



      }







      final messenger = ScaffoldMessenger.of(



        context,



      );







      Navigator.pop(



        context,



      );







      messenger.showSnackBar(



        SnackBar(



          content: Text(



            widget.period == null



                ? 'Indisponibilità aggiunta.'



                : 'Indisponibilità aggiornata.',



          ),



        ),



      );



    } catch (error) {



      if (!mounted) {



        return;



      }







      setState(



        () {



          _saving = false;







          _error = friendlyErrorMessage(

            error,

            fallback:

                'Non è stato possibile salvare l’indisponibilità. Riprova.',

          );



        },



      );



    }



  }







  Future<bool?> _confirmExistingAssignments(



    List<Assignment> assignments,



  ) {



    final preview = assignments.take(



      3,



    ).toList();







    return showDialog<bool>(



      context: context,



      builder: (dialogContext) => AlertDialog(



        backgroundColor: _surfaceColor(context),



        title: const Text(



          'Hai già un incarico in questo periodo',



        ),



        content: Column(



          mainAxisSize: MainAxisSize.min,



          crossAxisAlignment: CrossAxisAlignment.start,



          children: [



            Text(



              'Salvare questa indisponibilità non modifica gli incarichi già assegnati. '



              'Per rinunciare a uno di questi devi aprirlo dalla Home e scegliere “Non posso”.',



              style: TextStyle(



                color: _secondaryTextColor(context),



                height: 1.45,



              ),



            ),



            const SizedBox(



              height: 14,



            ),



            ...preview.map(



              (assignment) => Padding(



                padding: const EdgeInsets.only(



                  bottom: 6,



                ),



                child: Row(



                  crossAxisAlignment: CrossAxisAlignment.start,



                  children: [



                    Icon(



                      Icons.assignment_outlined,



                      size: 17,



                      color: _accentColor(context),



                    ),



                    const SizedBox(



                      width: 8,



                    ),



                    Expanded(



                      child: Text(



                        _assignmentShortLabel(



                          assignment,



                        ),



                        style: const TextStyle(



                          fontSize: 12,



                        ),



                      ),



                    ),



                  ],



                ),



              ),



            ),



            if (assignments.length > 3)



              Text(



                '+ altri ${assignments.length - 3}',



                style: TextStyle(



                  fontSize: 12,



                  color: _secondaryTextColor(context),



                ),



              ),



          ],



        ),



        actions: [



          TextButton(



            onPressed: () => Navigator.pop(



              dialogContext,



              false,



            ),



            child: const Text(



              'Annulla',



            ),



          ),



          FilledButton(



            onPressed: () => Navigator.pop(



              dialogContext,



              true,



            ),



            style: FilledButton.styleFrom(



              backgroundColor: AppColors.buttonPurple,



            ),



            child: const Text(



              'Salva comunque',



            ),



          ),



        ],



      ),



    );



  }







  @override



  Widget build(



    BuildContext context,



  ) {



    final bottomInset = MediaQuery.of(



      context,



    ).viewInsets.bottom;







    return Padding(



      padding: EdgeInsets.fromLTRB(



        18,



        10,



        18,



        18 + bottomInset,



      ),



      child: SingleChildScrollView(



        child: Column(



          mainAxisSize: MainAxisSize.min,



          crossAxisAlignment: CrossAxisAlignment.start,



          children: [



            Row(



              children: [



                Expanded(



                  child: Text(



                    widget.period == null



                        ? 'Nuova indisponibilità'



                        : 'Modifica indisponibilità',



                    style: const TextStyle(



                      fontSize: 22,



                      fontWeight: FontWeight.w800,



                    ),



                  ),



                ),



                IconButton(



                  onPressed: _saving



                      ? null



                      : () => Navigator.pop(



                            context,



                          ),



                  icon: const Icon(



                    Icons.close_rounded,



                  ),



                ),



              ],



            ),



            const SizedBox(



              height: 4,



            ),



            Text(



              'Sei considerato disponibile per impostazione predefinita. '



              'Qui devi aggiungere soltanto i giorni in cui non puoi ricevere nuovi incarichi.',



              style: TextStyle(



                fontSize: 13,



                height: 1.45,



                color: _secondaryTextColor(context),



              ),



            ),



            const SizedBox(



              height: 18,



            ),



            Row(



              children: [



                Expanded(



                  child: _ModeButton(



                    label: 'Un giorno',



                    icon: Icons.today_outlined,



                    selected: _singleDay,



                    onTap: () {



                      setState(



                        () {



                          _singleDay = true;



                          _endDate = _startDate;



                        },



                      );



                    },



                  ),



                ),



                const SizedBox(



                  width: 9,



                ),



                Expanded(



                  child: _ModeButton(



                    label: 'Più giorni',



                    icon: Icons.date_range_outlined,



                    selected: !_singleDay,



                    onTap: () {



                      setState(



                        () {



                          _singleDay = false;







                          if (_endDate.isBefore(_startDate)) {



                            _endDate = _startDate;



                          }



                        },



                      );



                    },



                  ),



                ),



              ],



            ),



            const SizedBox(



              height: 18,



            ),



            const FieldLabel(



              'Data',



            ),



            _DateSelector(



              label: _availabilityDate(



                _startDate,



              ),



              icon: Icons.calendar_today_outlined,



              onTap: _pickStartDate,



            ),



            if (!_singleDay) ...[



              const SizedBox(



                height: 14,



              ),



              const FieldLabel(



                'Fino al',



              ),



              _DateSelector(



                label: _availabilityDate(



                  _endDate,



                ),



                icon: Icons.event_outlined,



                onTap: _pickEndDate,



              ),



            ],



            const SizedBox(



              height: 17,



            ),



            const FieldLabel(



              'Nota facoltativa',



            ),



            TextField(



              controller: _noteController,



              maxLines: 3,



              textCapitalization: TextCapitalization.sentences,



              decoration: darkFieldDecoration(



                hint: 'Es. fuori città, lavoro, visita…',



              ),



            ),



            const SizedBox(



              height: 14,



            ),



            Container(



              padding: const EdgeInsets.all(



                13,



              ),



              decoration: BoxDecoration(



                color: _infoSurfaceColor(context),



                borderRadius: BorderRadius.circular(



                  15,



                ),



              ),



              child: Row(



                crossAxisAlignment: CrossAxisAlignment.start,



                children: [



                  Icon(



                    Icons.assignment_late_outlined,



                    size: 18,



                    color: _accentColor(context),



                  ),



                  SizedBox(



                    width: 9,



                  ),



                  Expanded(



                    child: Text(



                      'Questa scelta vale per nuovi incarichi. '



                      'Non conferma, rifiuta o modifica incarichi che ti sono già stati assegnati.',



                      style: TextStyle(



                        fontSize: 12,



                        height: 1.4,



                        color: _secondaryTextColor(context),



                      ),



                    ),



                  ),



                ],



              ),



            ),



            if (_error != null) ...[



              const SizedBox(



                height: 12,



              ),



              Text(



                _error!,



                style: TextStyle(



                  fontSize: 12,



                  color: _accentColor(context),



                ),



              ),



            ],



            const SizedBox(



              height: 20,



            ),



            SizedBox(



              width: double.infinity,



              height: 54,



              child: FilledButton(



                onPressed: _saving ? null : _save,



                style: FilledButton.styleFrom(



                  backgroundColor: AppColors.buttonPurple,



                  foregroundColor: Colors.white,



                  shape: RoundedRectangleBorder(



                    borderRadius: BorderRadius.circular(



                      17,



                    ),



                  ),



                ),



                child: _saving



                    ? const SizedBox(



                        width: 21,



                        height: 21,



                        child: CircularProgressIndicator(



                          strokeWidth: 2,



                          color: Colors.white,



                        ),



                      )



                    : Text(



                        widget.period == null



                            ? 'Salva indisponibilità'



                            : 'Salva modifiche',



                        style: const TextStyle(



                          fontSize: 16,



                          fontWeight: FontWeight.w700,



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







class _ModeButton extends StatelessWidget {



  final String label;







  final IconData icon;







  final bool selected;







  final VoidCallback onTap;







  const _ModeButton({



    required this.label,



    required this.icon,



    required this.selected,



    required this.onTap,



  });







  @override



  Widget build(



    BuildContext context,



  ) {



    return InkWell(



      onTap: onTap,



      borderRadius: BorderRadius.circular(



        15,



      ),



      child: AnimatedContainer(



        duration: const Duration(



          milliseconds: 160,



        ),



        padding: const EdgeInsets.symmetric(



          horizontal: 12,



          vertical: 13,



        ),



        decoration: BoxDecoration(



          color: selected



              ? _selectedModeSurface(context)

              : _surfaceAltColor(context),



          borderRadius: BorderRadius.circular(



            15,



          ),



          border: Border.all(



            color: selected



                ? _accentColor(context).withValues(alpha: 0.40)



                : _borderColor(context, darkAlpha: 0.08),



          ),



        ),



        child: Row(



          mainAxisAlignment: MainAxisAlignment.center,



          children: [



            Icon(



              icon,



              size: 19,



              color: selected



                  ? _accentColor(context)

                  : _secondaryTextColor(context),



            ),



            const SizedBox(



              width: 8,



            ),



            Text(



              label,



              style: TextStyle(



                fontSize: 13,



                fontWeight: FontWeight.w700,



                color: selected ? _primaryTextColor(context) : _secondaryTextColor(context),



              ),



            ),



          ],



        ),



      ),



    );



  }



}







class _DateSelector extends StatelessWidget {



  final String label;







  final IconData icon;







  final VoidCallback onTap;







  const _DateSelector({



    required this.label,



    required this.icon,



    required this.onTap,



  });







  @override



  Widget build(



    BuildContext context,



  ) {



    return InkWell(



      onTap: onTap,



      borderRadius: BorderRadius.circular(



        15,



      ),



      child: Container(



        padding: const EdgeInsets.symmetric(



          horizontal: 14,



          vertical: 15,



        ),



        decoration: BoxDecoration(



          color: _surfaceAltColor(context),



          borderRadius: BorderRadius.circular(



            15,



          ),



          border: Border.all(



            color: _borderColor(context),



          ),



        ),



        child: Row(



          children: [



            Icon(



              icon,



              size: 20,



              color: _accentColor(context),



            ),



            const SizedBox(



              width: 11,



            ),



            Expanded(



              child: Text(



                label,



                style: TextStyle(



                  fontSize: 14,



                  fontWeight: FontWeight.w600,



                ),



              ),



            ),



            Icon(



              Icons.chevron_right_rounded,



              color: _secondaryTextColor(context),



            ),



          ],



        ),



      ),



    );



  }



}







class _NoUnavailabilityCard extends StatelessWidget {



  const _NoUnavailabilityCard();







  @override



  Widget build(



    BuildContext context,



  ) {



    return AppCard(



      child: Column(



        children: [



          _EmptyAvailabilityIcon(),



          SizedBox(



            height: 12,



          ),



          Text(



            'Nessuna indisponibilità futura',



            textAlign: TextAlign.center,



            style: TextStyle(



              fontSize: 15,



              fontWeight: FontWeight.w700,



            ),



          ),



          SizedBox(



            height: 5,



          ),



          Text(



            'Finché non aggiungi un periodo, risulti disponibile per ricevere nuovi incarichi.',



            textAlign: TextAlign.center,



            style: TextStyle(



              fontSize: 12,



              height: 1.4,



              color: _secondaryTextColor(context),



            ),



          ),



        ],



      ),



    );



  }



}







class _EmptyAvailabilityIcon extends StatelessWidget {



  const _EmptyAvailabilityIcon();







  @override



  Widget build(



    BuildContext context,



  ) {



    return Container(



      width: 48,



      height: 48,



      decoration: BoxDecoration(



        color: _countBackground(context),



        borderRadius: BorderRadius.circular(



          15,



        ),



      ),



      child: Icon(



        Icons.event_available_outlined,



        color: _accentColor(context),



      ),



    );



  }



}







class _AvailabilityErrorCard extends StatelessWidget {



  final String message;







  final VoidCallback onRetry;







  const _AvailabilityErrorCard({



    required this.message,



    required this.onRetry,



  });







  @override



  Widget build(



    BuildContext context,



  ) {



    return AppCard(



      child: Column(



        crossAxisAlignment: CrossAxisAlignment.start,



        children: [



          const Text(



            'Impossibile caricare le indisponibilità',



            style: TextStyle(



              fontSize: 15,



              fontWeight: FontWeight.w700,



            ),



          ),



          const SizedBox(



            height: 6,



          ),



          Text(



            message,



            style: TextStyle(



              fontSize: 12,



              height: 1.4,



              color: _secondaryTextColor(context),



            ),



          ),



          const SizedBox(



            height: 10,



          ),



          TextButton.icon(



            onPressed: onRetry,



            icon: const Icon(



              Icons.refresh_rounded,



            ),



            label: const Text(



              'Riprova',



            ),



          ),



        ],



      ),



    );



  }



}
