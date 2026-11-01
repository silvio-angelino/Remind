import 'package:flutter/material.dart';



import '../models/personal_event.dart';

import '../state/app_state.dart';

import '../theme/app_colors.dart';

import '../widgets/common.dart';


bool _isDarkTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _pageBackground(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor;

Color _surfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.surface : Colors.white;

Color _secondaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF6C6570);

Color _accentColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;

Color _errorSurfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFF382A30) : const Color(0xFFFCEFF2);

Color _errorBorderColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFF8C4D5D) : const Color(0xFFD6A6B0);

Color _errorTextColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFFE5B8C0) : const Color(0xFF8D3D4C);

Color _errorIconColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFFD98B9A) : const Color(0xFFB75364);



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



String _dateText(

  DateTime date,

) {

  return '${date.day} '

      '${_months[date.month - 1]} '

      '${date.year}';

}



class AddEventScreen

    extends StatefulWidget {

  final DateTime initialDate;



  const AddEventScreen({

    super.key,

    required this.initialDate,

  });



  @override

  State<AddEventScreen>

      createState() =>

          _AddEventScreenState();

}



class _AddEventScreenState

    extends State<AddEventScreen> {

  final TextEditingController _name =

      TextEditingController();



  final TextEditingController

      _assignment =

      TextEditingController();



  late DateTime _date;



  String _repetition =

      'Mai';



  bool _nameError =

      false;



  bool _saving =

      false;



  String? _error;



  static const _repeatOptions = [

    'Mai',

    'Ogni giorno',

    'Ogni settimana',

    'Ogni 2 settimane',

    'Ogni mese',

    'Ogni anno',

  ];



  @override

  void initState() {

    super.initState();



    _date =

        widget.initialDate;

  }



  @override

  void dispose() {

    _name.dispose();

    _assignment.dispose();



    super.dispose();

  }



  Future<void> _pickDate() async {

    final result =

        await showDatePicker(

      context: context,

      initialDate:

          _date,

      firstDate:

          DateTime(

        2020,

      ),

      lastDate:

          DateTime(

        2100,

      ),

      helpText:

          'Scegli il giorno',

      cancelText:

          'Annulla',

      confirmText:

          'Seleziona',

    );



    if (result == null ||

        !mounted) {

      return;

    }



    setState(

      () {

        _date =

            result;

      },

    );

  }



  Future<void> _save() async {

    if (_saving) {

      return;

    }



    FocusScope.of(

      context,

    ).unfocus();



    final name =

        _name.text

            .trim();



    setState(

      () {

        _nameError =

            name.isEmpty;



        _error =

            null;

      },

    );



    if (_nameError) {

      return;

    }



    setState(

      () {

        _saving =

            true;

      },

    );



    try {

      final state =

          AppScope.of(

        context,

      );



      await state

          .addPersonalEvent(

        PersonalEvent(

          // L'id vero viene creato

          // da Supabase.

          id: '',

          name:

              name,

          assignment:

              _assignment

                      .text

                      .trim()

                      .isEmpty

                  ? null

                  : _assignment

                      .text

                      .trim(),

          date:

              _date,

          repetition:

              _repetition,

        ),

      );



      if (!mounted) {

        return;

      }



      Navigator.of(

        context,

      ).pop(

        true,

      );

    } catch (error) {

      if (!mounted) {

        return;

      }



      setState(

        () {

          _saving =

              false;



          _error = friendlyErrorMessage(
            error,
            fallback:
                'Non è stato possibile salvare l’impegno. Riprova.',
          );

        },

      );

    }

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

        leadingWidth:

            88,

        leading:

            TextButton(

          onPressed:

              _saving

                  ? null

                  : () {

                      Navigator.pop(

                        context,

                      );

                    },

          child:

              const Text(

            'Annulla',

            style:

                TextStyle(

              color:

                  Colors.white,

            ),

          ),

        ),

        centerTitle:

            true,

        title:

            const Text(

          'Nuovo impegno',

          style:

              TextStyle(

            fontSize: 17,

            fontWeight:

                FontWeight

                    .w700,

          ),

        ),

        actions: [

          TextButton(

            onPressed:

                _saving

                    ? null

                    : _save,

            child:

                _saving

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

                        'Salva',

                        style:

                            TextStyle(

                          color:

                              Colors.white,

                          fontWeight:

                              FontWeight

                                  .w700,

                        ),

                      ),

          ),

        ],

      ),

      body: SafeArea(

        top: false,

        child:

            SingleChildScrollView(

          padding:

              const EdgeInsets

                  .fromLTRB(

            22,

            24,

            22,

            30,

          ),

          child: Column(

            crossAxisAlignment:

                CrossAxisAlignment

                    .start,

            children: [

              const FieldLabel(

                'Nome evento',

              ),



              TextField(

                controller:

                    _name,

                enabled:

                    !_saving,

                textCapitalization:

                    TextCapitalization

                        .sentences,

                onChanged: (_) {

                  if (_nameError ||

                      _error !=

                          null) {

                    setState(

                      () {

                        _nameError =

                            false;



                        _error =

                            null;

                      },

                    );

                  }

                },

                decoration:

                    darkFieldDecoration(

                  hint:

                      'Nome dell’impegno',

                  error:

                      _nameError,

                ),

              ),



              if (_nameError) ...[

                const SizedBox(

                  height: 7,

                ),

                const Text(

                  'Inserisci un nome per l’impegno.',

                  style:

                      TextStyle(

                    color:

                        AppColors

                            .lightPurple,

                    fontSize: 12,

                  ),

                ),

              ],



              const SizedBox(

                height: 18,

              ),



              const FieldLabel(

                'Incarico da svolgere',

              ),



              TextField(

                controller:

                    _assignment,

                enabled:

                    !_saving,

                textCapitalization:

                    TextCapitalization

                        .sentences,

                decoration:

                    darkFieldDecoration(

                  hint:

                      'Facoltativo',

                ),

              ),



              const SizedBox(

                height: 20,

              ),



              const FieldLabel(

                'Giorno',

              ),



              AppCard(

                padding:

                    EdgeInsets.zero,

                child:

                    ListTile(

                  enabled:

                      !_saving,

                  onTap:

                      _pickDate,

                  leading:
                      Icon(
                    Icons.calendar_month_outlined,
                    color: _accentColor(context),
                  ),

                  title:

                      Text(

                    _dateText(

                      _date,

                    ),

                  ),

                  trailing:
                      Icon(
                    Icons.chevron_right_rounded,
                    color: _secondaryTextColor(context),
                  ),

                ),

              ),



              const SizedBox(

                height: 20,

              ),



              const FieldLabel(

                'Ripetizione',

              ),



              AppCard(

                padding:

                    EdgeInsets.zero,

                child:

                    DropdownButtonHideUnderline(

                  child:

                      DropdownButton<

                          String>(

                    value:

                        _repetition,

                    isExpanded:

                        true,

                    padding:

                        const EdgeInsets

                            .symmetric(

                      horizontal:

                          16,

                    ),

                    borderRadius:

                        BorderRadius

                            .circular(

                      16,

                    ),

                    dropdownColor:
                        _surfaceColor(context),

                    items:

                        _repeatOptions

                            .map(

                      (

                        option,

                      ) {

                        return DropdownMenuItem<

                            String>(

                          value:

                              option,

                          child:

                              Text(

                            option,

                          ),

                        );

                      },

                    ).toList(),

                    onChanged:

                        _saving

                            ? null

                            : (

                                value,

                              ) {

                                if (value ==

                                    null) {

                                  return;

                                }



                                setState(

                                  () {

                                    _repetition =

                                        value;

                                  },

                                );

                              },

                  ),

                ),

              ),



              if (_error != null) ...[

                const SizedBox(

                  height: 18,

                ),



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

                    color:
                        _errorSurfaceColor(context),

                    borderRadius:

                        BorderRadius

                            .circular(

                      14,

                    ),

                    border:

                        Border.all(

                      color:
                          _errorBorderColor(context).withValues(
                        alpha:
                            _isDarkTheme(context) ? 0.35 : 0.70,
                      ),

                    ),

                  ),

                  child: Row(

                    crossAxisAlignment:

                        CrossAxisAlignment

                            .start,

                    children: [

                      Icon(
                        Icons.error_outline_rounded,
                        size: 19,
                        color: _errorIconColor(context),
                      ),



                      const SizedBox(

                        width: 10,

                      ),



                      Expanded(

                        child:

                            Text(

                          _error!,

                          style:
                              TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: _errorTextColor(context),
                          ),

                        ),

                      ),

                    ],

                  ),

                ),

              ],

            ],

          ),

        ),

      ),

    );

  }

}