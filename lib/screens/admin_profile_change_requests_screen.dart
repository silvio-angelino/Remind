import 'package:flutter/material.dart';

import 'package:supabase_flutter/supabase_flutter.dart';



import '../theme/app_colors.dart';
import '../widgets/common.dart';


bool _isDarkTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _pageBackground(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor;

Color _surfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.surface : Colors.white;

Color _surfaceAltColor(BuildContext context) => _isDarkTheme(context)
    ? AppColors.surfaceAlt
    : const Color(0xFFF3EFF5);

Color _secondaryTextColor(BuildContext context) => _isDarkTheme(context)
    ? AppColors.textSecondary
    : const Color(0xFF6E6872);

Color _accentColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;

Color _borderColor(BuildContext context) => _isDarkTheme(context)
    ? Colors.white.withValues(alpha: 0.07)
    : Colors.black.withValues(alpha: 0.08);




class AdminProfileChangeRequestsScreen extends StatefulWidget {

  const AdminProfileChangeRequestsScreen({

    super.key,

  });



  @override

  State<AdminProfileChangeRequestsScreen> createState() =>

      _AdminProfileChangeRequestsScreenState();

}



class _AdminProfileChangeRequestsScreenState

    extends State<AdminProfileChangeRequestsScreen> {

  final SupabaseClient _client =

      Supabase.instance.client;



  bool _loading = true;

  String? _error;

  String? _workingRequestId;



  List<Map<String, dynamic>> _requests = [];



  @override

  void initState() {

    super.initState();

    _load();

  }



  Future<void> _load() async {

    if (mounted) {

      setState(() {

        _loading = true;

        _error = null;

      });

    }



    try {

      final result = await _client.rpc(

        'admin_profile_change_requests_v1',

      );



      final requests = result is List

          ? result

              .whereType<Map>()

              .map(

                (row) =>

                    Map<String, dynamic>.from(

                  row,

                ),

              )

              .toList()

          : <Map<String, dynamic>>[];



      if (!mounted) return;



      setState(() {

        _requests = requests;

        _loading = false;

      });

    } catch (error) {

      if (!mounted) return;



      setState(() {

        _loading = false;

        _error = _errorMessage(error);

      });

    }

  }



  Future<void> _approve(

    Map<String, dynamic> request,

  ) async {

    final id =

        request['request_id']?.toString();



    if (id == null ||

        id.isEmpty ||

        _workingRequestId != null) {

      return;

    }



    final currentName =

        '${request['current_first_name'] ?? ''} '

                '${request['current_last_name'] ?? ''}'

            .trim();



    final confirmed =

        await showDialog<bool>(

      context: context,

      builder: (dialogContext) {

        return AlertDialog(

          backgroundColor:

              _surfaceColor(context),

          title: const Text(

            'Approvare la modifica?',

            style: TextStyle(

              fontWeight:

                  FontWeight.w800,

            ),

          ),

          content: Text(

            currentName.isEmpty

                ? 'I dati del profilo verranno aggiornati con i valori richiesti.'

                : 'I dati di $currentName verranno aggiornati con i valori richiesti.',

            style: TextStyle(

              height: 1.45,

              color:

                  _secondaryTextColor(context),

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

                    AppColors.buttonPurple,

                foregroundColor:

                    Colors.white,

              ),

              child: const Text(

                'Approva',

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



    await _review(

      id: id,

      action: 'approve',

    );

  }



  Future<void> _reject(

    Map<String, dynamic> request,

  ) async {

    final id =

        request['request_id']?.toString();



    if (id == null ||

        id.isEmpty ||

        _workingRequestId != null) {

      return;

    }



    final controller =

        TextEditingController();



    final confirmed =

        await showDialog<bool>(

      context: context,

      builder: (dialogContext) {

        return AlertDialog(

          backgroundColor:

              _surfaceColor(context),

          title: const Text(

            'Rifiutare la richiesta?',

            style: TextStyle(

              fontWeight:

                  FontWeight.w800,

            ),

          ),

          content: Column(

            mainAxisSize:

                MainAxisSize.min,

            crossAxisAlignment:

                CrossAxisAlignment.start,

            children: [

              Text(

                'Puoi aggiungere una breve motivazione. È facoltativa.',

                style: TextStyle(

                  height: 1.4,

                  color: _secondaryTextColor(context),

                ),

              ),

              const SizedBox(

                height: 14,

              ),

              TextField(

                controller: controller,

                maxLines: 3,

                textCapitalization:

                    TextCapitalization

                        .sentences,

                decoration:

                    InputDecoration(

                  hintText:

                      'Motivazione',

                  filled: true,

                  fillColor:

                      _surfaceAltColor(context),

                  border:

                      OutlineInputBorder(

                    borderRadius:

                        BorderRadius

                            .circular(

                      14,

                    ),

                    borderSide:

                        BorderSide.none,

                  ),

                  enabledBorder:

                      OutlineInputBorder(

                    borderRadius:

                        BorderRadius

                            .circular(

                      14,

                    ),

                    borderSide:

                        BorderSide(

                      color: _borderColor(context),

                    ),

                  ),

                  focusedBorder:

                      OutlineInputBorder(

                    borderRadius:

                        BorderRadius

                            .circular(

                      14,

                    ),

                    borderSide:

                        BorderSide(

                      color: _accentColor(context),

                    ),

                  ),

                ),

              ),

            ],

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

                  0xFF5D5154,

                ),

                foregroundColor:

                    Colors.white,

              ),

              child: const Text(

                'Rifiuta',

              ),

            ),

          ],

        );

      },

    );



    final reason =

        controller.text.trim();



    controller.dispose();



    if (confirmed != true ||

        !mounted) {

      return;

    }



    await _review(

      id: id,

      action: 'reject',

      reason: reason,

    );

  }



  Future<void> _review({

    required String id,

    required String action,

    String? reason,

  }) async {

    if (_workingRequestId != null) {

      return;

    }



    setState(() {

      _workingRequestId = id;

    });



    try {

      final response =

          await _client.functions.invoke(

        'review-profile-change',

        body: {

          'request_id': id,

          'action': action,

          if (reason != null &&

              reason.isNotEmpty)

            'reason': reason,

        },

      );



      if (response.status < 200 ||

          response.status >= 300) {

        throw Exception(

          'Operazione non riuscita.',

        );

      }



      final data = response.data;



      if (data is Map &&

          data['ok'] != true) {

        throw Exception(

          data['error']

                  ?.toString() ??

              'Operazione non riuscita.',

        );

      }



      if (!mounted) return;



      setState(() {

        _workingRequestId = null;

      });



      ScaffoldMessenger.of(context)

          .showSnackBar(

        SnackBar(

          content: Text(

            action == 'approve'

                ? 'Modifica approvata.'

                : 'Richiesta rifiutata.',

          ),

        ),

      );



      await _load();

    } catch (error) {

      if (!mounted) return;



      setState(() {

        _workingRequestId = null;

      });



      ScaffoldMessenger.of(context)

          .showSnackBar(

        SnackBar(

          content: Text(

            _errorMessage(error),

          ),

        ),

      );

    }

  }



  String _errorMessage(
    Object error,
  ) {
    return friendlyErrorMessage(
      error,
      fallback:
          'Non è stato possibile completare l’operazione. Riprova.',
    );
  }



  @override

  Widget build(

    BuildContext context,

  ) {

    return Scaffold(

      backgroundColor:

          _pageBackground(context),

      appBar: AppBar(

        backgroundColor:

            AppColors.purple,

        foregroundColor:

            Colors.white,

        title: const Text(

          'Modifiche profilo',

          style: TextStyle(

            fontWeight:

                FontWeight.w800,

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

            icon: const Icon(

              Icons.refresh_rounded,

            ),

          ),

        ],

      ),

      body: RefreshIndicator(

        onRefresh: _load,

        child: _body(),

      ),

    );

  }



  Widget _body() {

    // =========================================================

    // CARICAMENTO

    // =========================================================



    if (_loading) {

      return ListView(

        physics:

            const AlwaysScrollableScrollPhysics(),

        children: const [

          SizedBox(

            height: 180,

          ),

          Center(

            child:

                CircularProgressIndicator(),

          ),

        ],

      );

    }



    // =========================================================

    // ERRORE

    // =========================================================



    if (_error != null) {

      return ListView(

        physics:

            const AlwaysScrollableScrollPhysics(),

        padding:

            const EdgeInsets.all(

          22,

        ),

        children: [

          _EmptyState(

            icon: Icons

                .error_outline_rounded,

            title:

                'Impossibile caricare le richieste',

            subtitle: _error!,

          ),

        ],

      );

    }



    // =========================================================

    // NESSUNA RICHIESTA

    // =========================================================



    if (_requests.isEmpty) {

      return ListView(

        physics:

            const AlwaysScrollableScrollPhysics(),

        padding:

            const EdgeInsets.all(

          22,

        ),

        children: const [

          _EmptyState(

            icon: Icons

                .check_circle_outline_rounded,

            title:

                'Nessuna richiesta in attesa',

            subtitle:

                'Quando un utente chiederà di modificare i propri dati, la richiesta comparirà qui.',

          ),

        ],

      );

    }



    // =========================================================

    // ELENCO RICHIESTE

    // =========================================================



    return ListView.separated(

      physics:

          const AlwaysScrollableScrollPhysics(

        parent:

            BouncingScrollPhysics(),

      ),

      padding:

          const EdgeInsets.fromLTRB(

        18,

        18,

        18,

        34,

      ),

      itemCount:

          _requests.length,

      separatorBuilder: (

        context,

        index,

      ) {

        return const SizedBox(

          height: 12,

        );

      },

      itemBuilder: (

        context,

        index,

      ) {

        final request =

            _requests[index];



        final id =

            request['request_id']

                    ?.toString() ??

                '';



        return _RequestCard(

          request: request,

          working:

              _workingRequestId ==

                  id,

          onApprove: () {

            _approve(

              request,

            );

          },

          onReject: () {

            _reject(

              request,

            );

          },

        );

      },

    );

  }

}



// =============================================================

// CARD RICHIESTA

// =============================================================



class _RequestCard

    extends StatelessWidget {

  final Map<String, dynamic>

      request;



  final bool working;



  final VoidCallback onApprove;



  final VoidCallback onReject;



  const _RequestCard({

    required this.request,

    required this.working,

    required this.onApprove,

    required this.onReject,

  });



  @override

  Widget build(

    BuildContext context,

  ) {

    final currentName =

        '${request['current_first_name'] ?? ''} '

                '${request['current_last_name'] ?? ''}'

            .trim();



    final requestedName =

        '${request['requested_first_name'] ?? ''} '

                '${request['requested_last_name'] ?? ''}'

            .trim();



    final currentEmail =

        request['current_email']

                ?.toString() ??

            '';



    final requestedEmail =

        request['requested_email']

                ?.toString() ??

            '';



    final nameChanged =

        currentName !=

            requestedName;



    final emailChanged =

        currentEmail !=

            requestedEmail;



    return Container(

      padding:

          const EdgeInsets.all(

        17,

      ),

      decoration:

          BoxDecoration(

        color:

            _surfaceColor(context),

        borderRadius:

            BorderRadius.circular(

          20,

        ),

        border: Border.all(

          color:

              _borderColor(context),

        ),

      ),

      child: Column(

        crossAxisAlignment:

            CrossAxisAlignment.start,

        children: [

          Row(

            children: [

              Container(

                width: 42,

                height: 42,

                decoration:

                    BoxDecoration(

                  color: _surfaceAltColor(context),

                  borderRadius:

                      BorderRadius

                          .circular(

                    13,

                  ),

                ),

                child: Icon(

                  Icons

                      .manage_accounts_outlined,

                  color: _accentColor(context),

                  size: 21,

                ),

              ),



              const SizedBox(

                width: 12,

              ),



              Expanded(

                child: Column(

                  crossAxisAlignment:

                      CrossAxisAlignment

                          .start,

                  children: [

                    Text(

                      currentName.isEmpty

                          ? 'Utente Remind'

                          : currentName,

                      style:

                          const TextStyle(

                        fontSize:

                            16,

                        fontWeight:

                            FontWeight

                                .w800,

                      ),

                    ),



                    const SizedBox(

                      height: 3,

                    ),



                    Text(

                      _formatDate(

                        request[

                                'requested_at']

                            ?.toString(),

                      ),

                      style:

                          TextStyle(

                        fontSize:

                            11.5,

                        color:

                            _secondaryTextColor(context),

                      ),

                    ),

                  ],

                ),

              ),

            ],

          ),



          const SizedBox(

            height: 16,

          ),



          if (nameChanged)

            _ChangeRow(

              label: 'Nome',

              oldValue:

                  currentName,

              newValue:

                  requestedName,

            ),



          if (nameChanged &&

              emailChanged)

            const SizedBox(

              height: 11,

            ),



          if (emailChanged)

            _ChangeRow(

              label: 'E-mail',

              oldValue:

                  currentEmail,

              newValue:

                  requestedEmail,

            ),



          if (!nameChanged &&

              !emailChanged)

            Container(

              width:

                  double.infinity,

              padding:

                  const EdgeInsets

                      .all(

                13,

              ),

              decoration:

                  BoxDecoration(

                color: _surfaceAltColor(context),

                borderRadius:

                    BorderRadius

                        .circular(

                  15,

                ),

              ),

              child:

                  Text(

                'La richiesta non contiene differenze rispetto ai dati attuali.',

                style:

                    TextStyle(

                  fontSize:

                      12.5,

                  height:

                      1.4,

                  color: _secondaryTextColor(context),

                ),

              ),

            ),



          const SizedBox(

            height: 17,

          ),



          Row(

            children: [

              Expanded(

                child:

                    OutlinedButton(

                  onPressed:

                      working

                          ? null

                          : onReject,

                  style:

                      OutlinedButton

                          .styleFrom(

                    foregroundColor:

                        _secondaryTextColor(context),

                    side:

                        BorderSide(

                      color:

                          _borderColor(context),

                    ),

                    shape:

                        RoundedRectangleBorder(

                      borderRadius:

                          BorderRadius

                              .circular(

                        14,

                      ),

                    ),

                  ),

                  child:

                      const Text(

                    'Rifiuta',

                  ),

                ),

              ),



              const SizedBox(

                width: 10,

              ),



              Expanded(

                child:

                    FilledButton(

                  onPressed:

                      working

                          ? null

                          : onApprove,

                  style:

                      FilledButton

                          .styleFrom(

                    backgroundColor:

                        AppColors

                            .buttonPurple,

                    foregroundColor:

                        Colors.white,

                    shape:

                        RoundedRectangleBorder(

                      borderRadius:

                          BorderRadius

                              .circular(

                        14,

                      ),

                    ),

                  ),

                  child: working

                      ? const SizedBox(

                          width: 18,

                          height: 18,

                          child:

                              CircularProgressIndicator(

                            strokeWidth:

                                2,

                            color:

                                Colors.white,

                          ),

                        )

                      : const Text(

                          'Approva',

                          style:

                              TextStyle(

                            fontWeight:

                                FontWeight

                                    .w700,

                          ),

                        ),

                ),

              ),

            ],

          ),

        ],

      ),

    );

  }

}



// =============================================================

// RIGA MODIFICA

// =============================================================



class _ChangeRow

    extends StatelessWidget {

  final String label;

  final String oldValue;

  final String newValue;



  const _ChangeRow({

    required this.label,

    required this.oldValue,

    required this.newValue,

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

        13,

      ),

      decoration:

          BoxDecoration(

        color:

            _surfaceAltColor(context),

        borderRadius:

            BorderRadius.circular(

          15,

        ),

      ),

      child: Column(

        crossAxisAlignment:

            CrossAxisAlignment.start,

        children: [

          Text(

            label.toUpperCase(),

            style:

                TextStyle(

              fontSize: 10,

              fontWeight:

                  FontWeight.w700,

              letterSpacing:

                  0.7,

              color: _secondaryTextColor(context),

            ),

          ),



          const SizedBox(

            height: 7,

          ),



          Text(

            oldValue.isEmpty

                ? 'Non impostato'

                : oldValue,

            style:

                TextStyle(

              fontSize: 12.5,

              color: _secondaryTextColor(context),

              decoration:

                  TextDecoration

                      .lineThrough,

            ),

          ),



          const SizedBox(

            height: 5,

          ),



          Row(

            crossAxisAlignment:

                CrossAxisAlignment

                    .start,

            children: [

              Icon(

                Icons

                    .arrow_forward_rounded,

                size: 15,

                color: _accentColor(context),

              ),



              const SizedBox(

                width: 6,

              ),



              Expanded(

                child: Text(

                  newValue.isEmpty

                      ? 'Non impostato'

                      : newValue,

                  style:

                      const TextStyle(

                    fontSize:

                        13.5,

                    fontWeight:

                        FontWeight

                            .w700,

                  ),

                ),

              ),

            ],

          ),

        ],

      ),

    );

  }

}



// =============================================================

// STATO VUOTO / ERRORE

// =============================================================



class _EmptyState

    extends StatelessWidget {

  final IconData icon;

  final String title;

  final String subtitle;



  const _EmptyState({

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

        22,

      ),

      decoration:

          BoxDecoration(

        color:

            _surfaceColor(context),

        borderRadius:

            BorderRadius.circular(

          20,

        ),

        border: Border.all(

          color:

              _borderColor(context),

        ),

      ),

      child: Column(

        children: [

          Icon(

            icon,

            size: 32,

            color:

                _accentColor(context),

          ),



          const SizedBox(

            height: 13,

          ),



          Text(

            title,

            textAlign:

                TextAlign.center,

            style:

                const TextStyle(

              fontSize: 17,

              fontWeight:

                  FontWeight.w800,

            ),

          ),



          const SizedBox(

            height: 6,

          ),



          Text(

            subtitle,

            textAlign:

                TextAlign.center,

            style:

                TextStyle(

              fontSize: 12.5,

              height: 1.45,

              color: _secondaryTextColor(context),

            ),

          ),

        ],

      ),

    );

  }

}



// =============================================================

// FORMATTAZIONE DATA

// =============================================================



String _formatDate(

  String? raw,

) {

  final date =

      DateTime.tryParse(

    raw ?? '',

  )?.toLocal();



  if (date == null) {

    return 'Data non disponibile';

  }



  final day =

      date.day

          .toString()

          .padLeft(

            2,

            '0',

          );



  final month =

      date.month

          .toString()

          .padLeft(

            2,

            '0',

          );



  final hour =

      date.hour

          .toString()

          .padLeft(

            2,

            '0',

          );



  final minute =

      date.minute

          .toString()

          .padLeft(

            2,

            '0',

          );



  return '$day/$month/${date.year} · $hour:$minute';

}