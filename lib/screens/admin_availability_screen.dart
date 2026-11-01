import 'package:flutter/material.dart';



import 'package:supabase_flutter/supabase_flutter.dart';







import '../theme/app_colors.dart';





bool _isDarkTheme(BuildContext context) =>

    Theme.of(context).brightness == Brightness.dark;



Color _pageBackground(BuildContext context) =>

    Theme.of(context).scaffoldBackgroundColor;



Color _surfaceColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.surface : Colors.white;



Color _surfaceAltColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.surfaceAlt : const Color(0xFFF4EFF6);



Color _responsesHeaderColor(BuildContext context) =>

    _isDarkTheme(context) ? const Color(0xFF272329) : const Color(0xFFF4EFF6);



Color _infoSurfaceColor(BuildContext context) =>

    _isDarkTheme(context) ? const Color(0xFF29252D) : const Color(0xFFF5EFF8);



Color _iconSurfaceColor(BuildContext context) =>

    _isDarkTheme(context) ? const Color(0xFF302938) : const Color(0xFFF0EAF3);



Color _secondaryTextColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF6E6872);



Color _accentColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;



Color _dividerColor(BuildContext context) =>

    _isDarkTheme(context) ? const Color(0xFF343434) : const Color(0xFFE1DCE4);



Color _borderColor(BuildContext context, {double darkAlpha = 0.08}) =>

    _isDarkTheme(context)

        ? Colors.white.withValues(alpha: darkAlpha)

        : Colors.black.withValues(alpha: 0.08);







const _adminMonths = [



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







String _adminDate(



  DateTime date,



) {



  return '${date.day} '



      '${_adminMonths[date.month - 1]} '



      '${date.year}';



}







String _adminPeriod(



  Map<String, dynamic> row,



) {



  final start =



      DateTime.tryParse(



    row['start_date']



            ?.toString() ??



        '',



  );







  final end =



      DateTime.tryParse(



    row['end_date']



            ?.toString() ??



        '',



  );







  if (



    start == null ||



    end == null



  ) {



    return 'Periodo non disponibile';



  }







  if (



    start.year ==



            end.year &&



        start.month ==



            end.month &&



        start.day ==



            end.day



  ) {



    return _adminDate(



      start,



    );



  }







  if (



    start.year ==



            end.year &&



        start.month ==



            end.month



  ) {



    return '${start.day}–${end.day} '



        '${_adminMonths[start.month - 1]} '



        '${start.year}';



  }







  return '${_adminDate(start)} – ${_adminDate(end)}';



}







String _formatAssignmentDate(



  String? value,



) {



  if (



    value == null ||



    value.isEmpty



  ) {



    return 'Data non disponibile';



  }







  final date =



      DateTime.tryParse(



    value,



  );







  if (



    date ==



    null



  ) {



    return value;



  }







  return _adminDate(



    date,



  );



}







String _formatTime(



  String? value,



) {



  if (



    value == null ||



    value.isEmpty



  ) {



    return '';



  }







  final match =



      RegExp(



    r'^(\d{1,2}):(\d{2})',



  ).firstMatch(



    value,



  );







  if (



    match ==



    null



  ) {



    return value;



  }







  return '${match.group(1)!.padLeft(2, '0')}:${match.group(2)}';



}







class AdminAvailabilityScreen



    extends StatefulWidget {



  const AdminAvailabilityScreen({



    super.key,



  });







  @override



  State<AdminAvailabilityScreen>



      createState() =>



          _AdminAvailabilityScreenState();



}







class _AdminAvailabilityScreenState



    extends State<



        AdminAvailabilityScreen> {



  final SupabaseClient



      _client =



      Supabase.instance.client;







  bool _loading =



      true;







  String? _error;







  String _responseFilter =



      'all';







  List<Map<String, dynamic>>



      _unavailability = [];







  List<Map<String, dynamic>>



      _assignmentResponses = [];







  @override



  void initState() {



    super.initState();







    _load();



  }







  Future<void> _load() async {



    if (mounted) {



      setState(



        () {



          _loading =



              true;







          _error =



              null;



        },



      );



    }







    try {



      final results =



          await Future.wait<



              dynamic>([



        _client.rpc(



          'admin_member_unavailability_v1',



        ),







        _client.rpc(



          'admin_assignment_responses_v2',



        ),



      ]);







      final unavailabilityRows =



          List<



              Map<



                String,



                dynamic



              >



            >.from(



        (results[0]



                as List)



            .map(



          (



            item,



          ) =>



              Map<



                String,



                dynamic



              >.from(



                item



                    as Map,



              ),



        ),



      );







      final responseRows =



          List<



              Map<



                String,



                dynamic



              >



            >.from(



        (results[1]



                as List)



            .map(



          (



            item,



          ) =>



              Map<



                String,



                dynamic



              >.from(



                item



                    as Map,



              ),



        ),



      );







      if (!mounted) {



        return;



      }







      setState(



        () {



          _unavailability =



              unavailabilityRows;







          _assignmentResponses =



              responseRows;







          _loading =



              false;



        },



      );



    } on PostgrestException catch (error) {



      if (!mounted) {



        return;



      }







      setState(



        () {



          _loading =



              false;







          _error =



              error.message;



        },



      );



    } catch (error) {



      if (!mounted) {



        return;



      }







      setState(



        () {



          _loading =



              false;







          _error =



              error



                  .toString()



                  .replaceFirst(



                    'Exception: ',



                    '',



                  );



        },



      );



    }



  }







  List<Map<String, dynamic>>



      get _filteredResponses {



    if (



      _responseFilter ==



      'all'



    ) {



      return _assignmentResponses;



    }







    return _assignmentResponses.where(



      (



        assignment,



      ) {



        final primary =



            assignment[



                    'primary_status']



                ?.toString();







        final assistant =



            assignment[



                    'assistant_status']



                ?.toString();







        return primary ==



                _responseFilter ||



            assistant ==



                _responseFilter;



      },



    ).toList();



  }







  @override



  Widget build(



    BuildContext context,



  ) {



    return DefaultTabController(



      length:



          2,







      child:



          Scaffold(



        backgroundColor:



            _pageBackground(context),







        appBar:



            AppBar(



          backgroundColor:



              AppColors.purple,







          foregroundColor:



              Colors.white,







          title:



              const Text(



            'Disponibilità e risposte',



            style:



                TextStyle(



              fontWeight:



                  FontWeight



                      .w700,



            ),



          ),







          actions: [



            IconButton(



              onPressed:



                  _loading



                      ? null



                      : _load,







              tooltip:



                  'Aggiorna',







              icon:



                  const Icon(



                Icons



                    .refresh_rounded,



              ),



            ),



          ],







          bottom:



              TabBar(



            indicatorColor:



                _accentColor(context),







            labelColor:



                Colors.white,







            unselectedLabelColor:



                const Color(



              0xFFD0C8D3,



            ),







            tabs: [



              Tab(



                text:



                    'Indisponibilità',



              ),



              Tab(



                text:



                    'Risposte incarichi',



              ),



            ],



          ),



        ),







        body:



            _body(),



      ),



    );



  }







  Widget _body() {



    if (_loading) {



      return Center(



        child:



            CircularProgressIndicator(



          color:



              _accentColor(context),



        ),



      );



    }







    if (



      _error !=



      null



    ) {



      return Center(



        child:



            Padding(



          padding:



              const EdgeInsets.all(



            24,



          ),







          child:



              Column(



            mainAxisSize:



                MainAxisSize



                    .min,







            children: [



              Icon(



                Icons



                    .error_outline_rounded,



                size:



                    42,



                color:



                    _accentColor(context),



              ),







              const SizedBox(



                height:



                    12,



              ),







              Text(



                _error!,



                textAlign:



                    TextAlign.center,



                style:



                    TextStyle(



                  color:



                      _secondaryTextColor(context),



                  height:



                      1.4,



                ),



              ),







              const SizedBox(



                height:



                    14,



              ),







              FilledButton.icon(



                onPressed:



                    _load,







                style:



                    FilledButton.styleFrom(



                  backgroundColor:



                      AppColors



                          .buttonPurple,



                ),







                icon:



                    const Icon(



                  Icons



                      .refresh_rounded,



                ),







                label:



                    const Text(



                  'Riprova',



                ),



              ),



            ],



          ),



        ),



      );



    }







    return TabBarView(



      children: [



        _UnavailabilityTab(



          rows:



              _unavailability,



          onRefresh:



              _load,



        ),







        _responsesTab(),



      ],



    );



  }







  Widget _responsesTab() {



    final rows =



        _filteredResponses;







    return Column(



      children: [



        Container(



          width:



              double.infinity,







          color:



              _responsesHeaderColor(context),







          padding:



              const EdgeInsets



                  .fromLTRB(



            16,



            13,



            16,



            13,



          ),







          child:



              Row(



            crossAxisAlignment:



                CrossAxisAlignment



                    .start,







            children: [



              Icon(



                Icons



                    .assignment_outlined,



                size:



                    19,



                color:



                    _accentColor(context),



              ),







              const SizedBox(



                width:



                    10,



              ),







              Expanded(



                child:



                    Text(



                  'Qui vedi soltanto le risposte relative a incarichi già assegnati. '



                  'Le indisponibilità comunicate in anticipo sono nella prima scheda.',



                  style:



                      TextStyle(



                    fontSize:



                        12,



                    height:



                        1.4,



                    color:



                        _secondaryTextColor(context),



                  ),



                ),



              ),



            ],



          ),



        ),







        SizedBox(



          height:



              58,







          child:



              ListView(



            scrollDirection:



                Axis.horizontal,







            padding:



                const EdgeInsets



                    .fromLTRB(



              14,



              10,



              14,



              6,



            ),







            children: [



              _filterChip(



                value:



                    'all',



                label:



                    'Tutti',



              ),







              _filterChip(



                value:



                    'pending',



                label:



                    'Da confermare',



              ),







              _filterChip(



                value:



                    'confirmed',



                label:



                    'Confermati',



              ),







              _filterChip(



                value:



                    'unavailable',



                label:



                    'Non disponibili',



              ),



            ],



          ),



        ),







        Expanded(



          child:



              RefreshIndicator(



            color:



                _accentColor(context),







            backgroundColor:



                _surfaceColor(context),







            onRefresh:



                _load,







            child:



                rows.isEmpty



                    ? ListView(



                        physics:



                            const AlwaysScrollableScrollPhysics(),







                        padding:



                            const EdgeInsets.all(



                          24,



                        ),







                        children:



                            const [



                          _EmptyAdminCard(



                            icon:



                                Icons



                                    .assignment_turned_in_outlined,



                            title:



                                'Nessuna risposta in questa categoria',



                            subtitle:



                                'Quando ci saranno incarichi corrispondenti, compariranno qui.',



                          ),



                        ],



                      )



                    : ListView.separated(



                        physics:



                            const AlwaysScrollableScrollPhysics(



                          parent:



                              BouncingScrollPhysics(),



                        ),







                        padding:



                            const EdgeInsets



                                .fromLTRB(



                          14,



                          8,



                          14,



                          28,



                        ),







                        itemCount:



                            rows.length,







                        separatorBuilder:



                            (



                          _,



                          _,



                        ) =>



                                const SizedBox(



                          height:



                              11,



                        ),







                        itemBuilder:



                            (



                          context,



                          index,



                        ) {



                          return _AssignmentResponseCard(



                            assignment:



                                rows[



                                    index],



                          );



                        },



                      ),



          ),



        ),



      ],



    );



  }







  Widget _filterChip({



    required String value,



    required String label,



  }) {



    final selected =



        _responseFilter ==



        value;







    return Padding(



      padding:



          const EdgeInsets.only(



        right:



            8,



      ),







      child:



          ChoiceChip(



        selected:



            selected,







        label:



            Text(



          label,



        ),







        onSelected:



            (_) {



          setState(



            () {



              _responseFilter =



                  value;



            },



          );



        },







        selectedColor:



            AppColors



                .buttonPurple,







        backgroundColor:



            _surfaceColor(context),







        labelStyle:



            TextStyle(



          color:



              selected



                  ? Colors.white



                  : _secondaryTextColor(context),







          fontWeight:



              selected



                  ? FontWeight



                      .w700



                  : FontWeight



                      .w500,



        ),







        side:



            BorderSide(



          color:



              selected



                  ? AppColors



                      .buttonPurple



                  : _borderColor(context),



        ),



      ),



    );



  }



}







class _UnavailabilityTab



    extends StatelessWidget {



  final List<Map<String, dynamic>>



      rows;







  final Future<void> Function()



      onRefresh;







  const _UnavailabilityTab({



    required this.rows,



    required this.onRefresh,



  });







  @override



  Widget build(



    BuildContext context,



  ) {



    return RefreshIndicator(



      color:



          _accentColor(context),







      backgroundColor:



          _surfaceColor(context),







      onRefresh:



          onRefresh,







      child:



          ListView(



        physics:



            const AlwaysScrollableScrollPhysics(



          parent:



              BouncingScrollPhysics(),



        ),







        padding:



            const EdgeInsets



                .fromLTRB(



          14,



          14,



          14,



          28,



        ),







        children: [



          Container(



            padding:



                const EdgeInsets.all(



              14,



            ),







            decoration:



                BoxDecoration(



              color:



                  _infoSurfaceColor(context),







              borderRadius:



                  BorderRadius.circular(



                17,



              ),



            ),







            child:



                Row(



              crossAxisAlignment:



                  CrossAxisAlignment



                      .start,







              children: [



                Icon(



                  Icons



                      .event_busy_outlined,



                  size:



                      20,



                  color:



                      _accentColor(context),



                ),







                const SizedBox(



                  width:



                      10,



                ),







                Expanded(



                  child:



                      Text(



                    'Questi periodi sono stati comunicati prima dell’assegnazione '



                    'e servono a evitare nuovi incarichi nelle date indicate.',



                    style:



                        TextStyle(



                      fontSize:



                          12,



                      height:



                          1.4,



                      color:



                          _secondaryTextColor(context),



                    ),



                  ),



                ),



              ],



            ),



          ),







          const SizedBox(



            height:



                16,



          ),







          Row(



            children: [



              const Expanded(



                child:



                    Text(



                  'Indisponibilità future',



                  style:



                      TextStyle(



                    fontSize:



                        18,



                    fontWeight:



                        FontWeight



                            .w800,



                  ),



                ),



              ),







              Container(



                constraints:



                    const BoxConstraints(



                  minWidth:



                      28,



                ),







                height:



                    26,







                alignment:



                    Alignment.center,







                padding:



                    const EdgeInsets



                        .symmetric(



                  horizontal:



                      8,



                ),







                decoration:



                    BoxDecoration(



                  color:



                      _iconSurfaceColor(context),







                  borderRadius:



                      BorderRadius.circular(



                    999,



                  ),



                ),







                child:



                    Text(



                  '${rows.length}',



                  style:



                      TextStyle(



                    fontSize:



                        12,



                    fontWeight:



                        FontWeight



                            .w700,



                    color:



                        _accentColor(context),



                  ),



                ),



              ),



            ],



          ),







          const SizedBox(



            height:



                10,



          ),







          if (



            rows.isEmpty



          )



            _EmptyAdminCard(



              icon:



                  Icons



                      .event_available_outlined,



              title:



                  'Nessuna indisponibilità futura',



              subtitle:



                  'Al momento nessuno ha comunicato periodi di indisponibilità.',



            )



          else



            ...rows.map(



              (



                row,



              ) =>



                  Padding(



                padding:



                    const EdgeInsets.only(



                  bottom:



                      10,



                ),







                child:



                    _MemberUnavailabilityCard(



                  row:



                      row,



                ),



              ),



            ),



        ],



      ),



    );



  }



}







class _MemberUnavailabilityCard



    extends StatelessWidget {



  final Map<String, dynamic>



      row;







  const _MemberUnavailabilityCard({



    required this.row,



  });







  @override



  Widget build(



    BuildContext context,



  ) {



    final firstName =



        row['first_name']



                ?.toString() ??



            '';







    final lastName =



        row['last_name']



                ?.toString() ??



            '';







    final name =



        '$lastName $firstName'



            .trim();







    final group =



        row['service_group'];







    final note =



        row['note']



                ?.toString()



                .trim() ??



            '';







    return Container(



      padding:



          const EdgeInsets.all(



        15,



      ),







      decoration:



          BoxDecoration(



        color:



            _surfaceColor(context),







        borderRadius:



            BorderRadius.circular(



          18,



        ),







        border:



            Border.all(



          color:



              _borderColor(context),



        ),



      ),







      child:



          Row(



        crossAxisAlignment:



            CrossAxisAlignment



                .start,







        children: [



          Container(



            width:



                42,



            height:



                42,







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



              Icons



                  .person_off_outlined,



              color:



                  _accentColor(context),



              size:



                  21,



            ),



          ),







          const SizedBox(



            width:



                11,



          ),







          Expanded(



            child:



                Column(



              crossAxisAlignment:



                  CrossAxisAlignment



                      .start,







              children: [



                Text(



                  name.isEmpty



                      ? 'Membro'



                      : name,







                  style:



                      const TextStyle(



                    fontSize:



                        15,



                    fontWeight:



                        FontWeight



                            .w800,



                  ),



                ),







                const SizedBox(



                  height:



                      5,



                ),







                Text(



                  _adminPeriod(



                    row,



                  ),







                  style:



                      TextStyle(



                    fontSize:



                        13,



                    color:



                        _accentColor(context),



                    fontWeight:



                        FontWeight



                            .w600,



                  ),



                ),







                if (



                  group !=



                  null



                ) ...[



                  const SizedBox(



                    height:



                        4,



                  ),







                  Text(



                    'Gruppo $group',



                    style:



                        TextStyle(



                      fontSize:



                          11,



                      color:



                          _secondaryTextColor(context),



                    ),



                  ),



                ],







                if (



                  note.isNotEmpty



                ) ...[



                  const SizedBox(



                    height:



                        9,



                  ),







                  Text(



                    note,



                    style:



                        TextStyle(



                      fontSize:



                          12,



                      height:



                          1.4,



                      color:



                          _secondaryTextColor(context),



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







class _AssignmentResponseCard



    extends StatelessWidget {



  final Map<String, dynamic>



      assignment;







  const _AssignmentResponseCard({



    required this.assignment,



  });







  @override



  Widget build(



    BuildContext context,



  ) {



    final type =



        assignment[



                    'assignment_type']



                ?.toString() ??



            'Incarico';







    final title =



        assignment['title']



                ?.toString()



                .trim() ??



            '';







    final date =



        _formatAssignmentDate(



      assignment[



              'assignment_date']



          ?.toString(),



    );







    final time =



        _formatTime(



      assignment[



              'start_time']



          ?.toString(),



    );







    return Container(



      padding:



          const EdgeInsets.all(



        15,



      ),







      decoration:



          BoxDecoration(



        color:



            _surfaceColor(context),







        borderRadius:



            BorderRadius.circular(



          18,



        ),







        border:



            Border.all(



          color:



              _borderColor(context),



        ),



      ),







      child:



          Column(



        crossAxisAlignment:



            CrossAxisAlignment



                .start,







        children: [



          Text(



            type,



            style:



                const TextStyle(



              fontSize:



                  16,



              fontWeight:



                  FontWeight



                      .w800,



            ),



          ),







          if (



            title.isNotEmpty



          ) ...[



            const SizedBox(



              height:



                  4,



            ),







            Text(



              title,



              style:



                  TextStyle(



                fontSize:



                    12,



                color:



                    _secondaryTextColor(context),



              ),



            ),



          ],







          const SizedBox(



            height:



                9,



          ),







          Row(



            children: [



              Icon(



                Icons



                    .calendar_today_outlined,



                size:



                    15,



                color:



                    _secondaryTextColor(context),



              ),







              const SizedBox(



                width:



                    6,



              ),







              Expanded(



                child:



                    Text(



                  time.isEmpty



                      ? date



                      : '$date · $time',







                  style:



                      TextStyle(



                    fontSize:



                        12,



                    color:



                        _secondaryTextColor(context),



                  ),



                ),



              ),



            ],



          ),







          const SizedBox(



            height:



                14,



          ),







          _PersonResponse(



            role:



                'Incaricato',







            name:



                assignment[



                            'primary_name']



                        ?.toString() ??



                    '—',







            status:



                assignment[



                            'primary_status']



                        ?.toString() ??



                    'pending',







            note:



                assignment[



                        'primary_note']



                    ?.toString(),



          ),







          if (



            assignment[



                    'assistant_member_id'] !=



                null



          ) ...[



            Divider(



              height:



                  25,



              color:



                  _dividerColor(context),



            ),







            _PersonResponse(



              role:



                  'Assistente',







              name:



                  assignment[



                              'assistant_name']



                          ?.toString() ??



                      '—',







              status:



                  assignment[



                              'assistant_status']



                          ?.toString() ??



                      'pending',







              note:



                  assignment[



                          'assistant_note']



                      ?.toString(),



            ),



          ],



        ],



      ),



    );



  }



}







class _PersonResponse



    extends StatelessWidget {



  final String role;







  final String name;







  final String status;







  final String? note;







  const _PersonResponse({



    required this.role,



    required this.name,



    required this.status,



    this.note,



  });







  @override



  Widget build(



    BuildContext context,



  ) {



    final label =



        switch (status) {



      'confirmed' =>



        'Confermato',







      'unavailable' =>



        'Non disponibile',







      _ =>



        'Da confermare',



    };







    final icon =



        switch (status) {



      'confirmed' =>



        Icons



            .check_circle_outline_rounded,







      'unavailable' =>



        Icons



            .cancel_outlined,







      _ =>



        Icons



            .schedule_rounded,



    };







    final color =



        switch (status) {



      'confirmed' =>



        AppColors.confirmed,







      'unavailable' =>



        AppColors.unavailable,







      _ =>



        _accentColor(context),



    };







    final cleanNote =



        note?.trim() ??



            '';







    return Row(



      crossAxisAlignment:



          CrossAxisAlignment



              .start,







      children: [



        Icon(



          icon,



          size:



              21,



          color:



              color,



        ),







        const SizedBox(



          width:



              10,



        ),







        Expanded(



          child:



              Column(



            crossAxisAlignment:



                CrossAxisAlignment



                    .start,







            children: [



              Text(



                role,



                style:



                    TextStyle(



                  fontSize:



                      10,



                  letterSpacing:



                      0.5,



                  color:



                      _secondaryTextColor(context),



                  fontWeight:



                      FontWeight



                          .w700,



                ),



              ),







              const SizedBox(



                height:



                    3,



              ),







              Text(



                name,



                style:



                    const TextStyle(



                  fontSize:



                      14,



                  fontWeight:



                      FontWeight



                          .w700,



                ),



              ),







              const SizedBox(



                height:



                    4,



              ),







              Text(



                label,



                style:



                    TextStyle(



                  fontSize:



                      12,



                  color:



                      color,



                  fontWeight:



                      FontWeight



                          .w700,



                ),



              ),







              if (



                cleanNote.isNotEmpty



              ) ...[



                const SizedBox(



                  height:



                      7,



                ),







                Container(



                  width:



                      double.infinity,







                  padding:



                      const EdgeInsets.all(



                    10,



                  ),







                  decoration:



                      BoxDecoration(



                    color:



                        _surfaceAltColor(context),







                    borderRadius:



                        BorderRadius.circular(



                      12,



                    ),



                  ),







                  child:



                      Text(



                    cleanNote,



                    style:



                        TextStyle(



                      fontSize:



                          12,



                      height:



                          1.4,



                      color:



                          _secondaryTextColor(context),



                    ),



                  ),



                ),



              ],



            ],



          ),



        ),



      ],



    );



  }



}







class _EmptyAdminCard



    extends StatelessWidget {



  final IconData icon;







  final String title;







  final String subtitle;







  const _EmptyAdminCard({



    required this.icon,



    required this.title,



    required this.subtitle,



  });







  @override



  Widget build(



    BuildContext context,



  ) {



    return Container(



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



          18,



        ),







        border:



            Border.all(



          color:



              _borderColor(context),



        ),



      ),







      child:



          Column(



        children: [



          Icon(



            icon,



            size:



                34,



            color:



                _accentColor(context),



          ),







          const SizedBox(



            height:



                10,



          ),







          Text(



            title,



            textAlign:



                TextAlign.center,



            style:



                const TextStyle(



              fontSize:



                  15,



              fontWeight:



                  FontWeight



                      .w700,



            ),



          ),







          const SizedBox(



            height:



                5,



          ),







          Text(



            subtitle,



            textAlign:



                TextAlign.center,



            style:



                TextStyle(



              fontSize:



                  12,



              height:



                  1.4,



              color:



                  _secondaryTextColor(context),



            ),



          ),



        ],



      ),



    );



  }



}
