import 'package:flutter/cupertino.dart';

import 'package:flutter/material.dart';

import 'package:flutter/services.dart';



import '../models/assignment.dart';

import '../state/app_state.dart';

import '../theme/app_colors.dart';


bool _isDarkTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _sheetBackground(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.background : const Color(0xFFF6F3F8);

Color _surfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.surface : Colors.white;

Color _selectedSurfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.surfacePurple : const Color(0xFFF1E9F5);

Color _iconSurfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.iconSurface : const Color(0xFFF0EAF3);

Color _fieldSurfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.surfaceAlt : const Color(0xFFF7F4F8);

Color _primaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? Colors.white : const Color(0xFF241F27);

Color _secondaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF6E6872);

Color _accentColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;

Color _borderColor(BuildContext context, {double darkAlpha = 0.10}) =>
    _isDarkTheme(context)
        ? Colors.white.withValues(alpha: darkAlpha)
        : const Color(0xFFD9CFDE);

Color _handleColor(BuildContext context) => _isDarkTheme(context)
    ? Colors.white.withValues(alpha: 0.20)
    : Colors.black.withValues(alpha: 0.16);



// ==========================================================

// API PUBBLICHE

// ==========================================================



// ----------------------------------------------------------

// CONFERMA SUBITO LA DISPONIBILITÀ

// ----------------------------------------------------------



Future<void> confirmAssignmentAvailability(

  BuildContext context,

  Assignment assignment,

) async {

  HapticFeedback.mediumImpact();



  AppScope.of(context).updateAssignmentStatus(

    assignment.id,

    AssignmentStatus.confirmed,

  );

}



// ----------------------------------------------------------

// "NON POSSO"

// Nota facoltativa + seconda conferma

// ----------------------------------------------------------



Future<void> requestUnavailable(

  BuildContext context,

  Assignment assignment,

) async {

  final String? note = await _showUnavailableNoteSheet(

    context,

    initialNote: assignment.note,

  );



  // null = utente ha annullato

  if (note == null) return;



  if (!context.mounted) return;



  final confirmed = await _showUnavailableConfirmation(

    context,

  );



  if (!confirmed) return;



  if (!context.mounted) return;



  HapticFeedback.mediumImpact();



  AppScope.of(context).updateAssignmentStatus(

    assignment.id,

    AssignmentStatus.unavailable,

    note: note.trim().isEmpty ? null : note.trim(),

  );

}



// ----------------------------------------------------------

// MODIFICA DISPONIBILITÀ

// ----------------------------------------------------------



Future<void> showAvailabilityEditor(

  BuildContext context,

  Assignment assignment,

) async {

  final selected =

      await showCupertinoModalPopup<AssignmentStatus>(

    context: context,



    barrierColor: Colors.black.withValues(

      alpha: 0.55,

    ),



    builder: (sheetContext) {

      return Material(

        color: Colors.transparent,



        child: _AvailabilityEditorSheet(

          currentStatus: assignment.status,



          onSelect: (status) {

            Navigator.of(sheetContext).pop(status);

          },

        ),

      );

    },

  );



  if (selected == null) return;



  if (!context.mounted) return;



  // --------------------------------------------------------

  // NON DISPONIBILE

  // Richiede sempre nota facoltativa + conferma

  // --------------------------------------------------------



  if (selected == AssignmentStatus.unavailable) {

    await requestUnavailable(

      context,

      assignment,

    );



    return;

  }



  // Se viene selezionato lo stato già attuale,

  // non facciamo nulla.

  if (selected == assignment.status) {

    return;

  }



  HapticFeedback.mediumImpact();



  AppScope.of(context).updateAssignmentStatus(

    assignment.id,

    selected,

  );

}



// ==========================================================

// SHEET MODIFICA DISPONIBILITÀ

// ==========================================================



class _AvailabilityEditorSheet extends StatelessWidget {

  final AssignmentStatus currentStatus;



  final ValueChanged<AssignmentStatus> onSelect;



  const _AvailabilityEditorSheet({

    required this.currentStatus,

    required this.onSelect,

  });



  @override

  Widget build(BuildContext context) {

    return _BottomSheetFrame(

      child: Column(

        mainAxisSize: MainAxisSize.min,



        crossAxisAlignment: CrossAxisAlignment.start,



        children: [

          // ==================================================

          // HANDLE

          // ==================================================



          const _SheetHandle(),



          const SizedBox(height: 20),



          // ==================================================

          // TITOLO

          // ==================================================



          Text(

            'Modifica disponibilità',



            style: TextStyle(

              fontSize: 22,

              height: 1.1,



              fontWeight: FontWeight.w700,



              letterSpacing: -0.3,



              color: _primaryTextColor(context),

            ),

          ),



          const SizedBox(height: 7),



          Text(

            'Scegli lo stato che vuoi comunicare '

            'per questo incarico.',



            style: TextStyle(

              fontSize: 14,

              height: 1.4,



              color: _secondaryTextColor(context).withValues(alpha: 0.58),

            ),

          ),



          const SizedBox(height: 20),



          // ==================================================

          // DISPONIBILE

          // ==================================================



          _AvailabilityChoice(

            icon: CupertinoIcons.check_mark,



            title: 'Sono disponibile',



            subtitle:

                'Conferma che puoi svolgere l’incarico.',



            selected:

                currentStatus ==

                    AssignmentStatus.confirmed,



            onTap: () {

              HapticFeedback.selectionClick();



              onSelect(

                AssignmentStatus.confirmed,

              );

            },

          ),



          const SizedBox(height: 10),



          // ==================================================

          // NON DISPONIBILE

          // ==================================================



          _AvailabilityChoice(

            icon: CupertinoIcons.xmark,



            title: 'Non sono disponibile',



            subtitle:

                'Il responsabile potrà organizzare '

                'una sostituzione.',



            selected:

                currentStatus ==

                    AssignmentStatus.unavailable,



            onTap: () {

              HapticFeedback.selectionClick();



              onSelect(

                AssignmentStatus.unavailable,

              );

            },

          ),



          const SizedBox(height: 10),



          // ==================================================

          // DA CONFERMARE

          // ==================================================



          _AvailabilityChoice(

            icon: CupertinoIcons.arrow_counterclockwise,



            title: 'Da confermare',



            subtitle:

                'Rimuovi la risposta e decidi più tardi.',



            selected:

                currentStatus ==

                    AssignmentStatus.pending,



            onTap: () {

              HapticFeedback.selectionClick();



              onSelect(

                AssignmentStatus.pending,

              );

            },

          ),



          const SizedBox(height: 12),



          // ==================================================

          // ANNULLA

          // ==================================================



          _CancelButton(

            onTap: () {

              Navigator.of(context).pop();

            },

          ),

        ],

      ),

    );

  }

}



// ==========================================================

// OPZIONE DISPONIBILITÀ

// ==========================================================



class _AvailabilityChoice extends StatelessWidget {

  final IconData icon;



  final String title;

  final String subtitle;



  final bool selected;



  final VoidCallback onTap;



  const _AvailabilityChoice({

    required this.icon,

    required this.title,

    required this.subtitle,

    required this.selected,

    required this.onTap,

  });



  @override

  Widget build(BuildContext context) {

    return GestureDetector(

      behavior: HitTestBehavior.opaque,



      onTap: onTap,



      child: AnimatedContainer(

        duration: const Duration(

          milliseconds: 160,

        ),



        curve: Curves.easeOut,



        width: double.infinity,



        padding: const EdgeInsets.all(14),



        decoration: BoxDecoration(

          color: selected

              ? _selectedSurfaceColor(context)
              : _surfaceColor(context),



          borderRadius: BorderRadius.circular(

            18,

          ),



          border: Border.all(

            color: selected

                ? _accentColor(context).withValues(

                    alpha: 0.38,

                  )

                : _borderColor(context),

          ),

        ),



        child: Row(

          children: [

            // ==============================================

            // ICONA

            // ==============================================



            Container(

              width: 44,

              height: 44,



              decoration: BoxDecoration(

                color: selected

                    ? AppColors.buttonPurple

                        .withValues(

                        alpha: 0.28,

                      )

                    : _iconSurfaceColor(context),



                borderRadius:

                    BorderRadius.circular(

                  14,

                ),

              ),



              child: Icon(

                icon,



                size: 20,



                color:

                    _accentColor(context),

              ),

            ),



            const SizedBox(width: 13),



            // ==============================================

            // TESTO

            // ==============================================



            Expanded(

              child: Column(

                crossAxisAlignment:

                    CrossAxisAlignment.start,



                children: [

                  Text(

                    title,



                    style: TextStyle(

                      fontSize: 16,

                      height: 1.15,



                      fontWeight:

                          FontWeight.w600,



                      color: _primaryTextColor(context),

                    ),

                  ),



                  const SizedBox(height: 4),



                  Text(

                    subtitle,



                    style: TextStyle(

                      fontSize: 13,

                      height: 1.35,



                      color: _isDarkTheme(context)
                          ? _secondaryTextColor(context).withValues(alpha: 0.70)
                          : _secondaryTextColor(context),

                    ),

                  ),

                ],

              ),

            ),



            const SizedBox(width: 10),



            // ==============================================

            // STATO ATTUALE

            // ==============================================



            if (selected)

              Container(

                width: 26,

                height: 26,



                decoration:

                    const BoxDecoration(

                  color:

                      AppColors.buttonPurple,



                  shape: BoxShape.circle,

                ),



                child: const Icon(

                  CupertinoIcons.check_mark,



                  size: 15,



                  color: Colors.white,

                ),

              )

            else

              Icon(

                CupertinoIcons.chevron_forward,



                size: 17,



                color: _secondaryTextColor(context).withValues(
                  alpha: _isDarkTheme(context) ? 0.40 : 0.65,
                ),

              ),

          ],

        ),

      ),

    );

  }

}



// ==========================================================

// SHEET NOTA "NON POSSO"

// ==========================================================



Future<String?> _showUnavailableNoteSheet(

  BuildContext context, {

  String? initialNote,

}) {

  return showCupertinoModalPopup<String?>(

    context: context,



    barrierColor: Colors.black.withValues(

      alpha: 0.55,

    ),



    builder: (sheetContext) {

      return Material(

        color: Colors.transparent,



        child: _UnavailableNoteSheet(

          initialNote: initialNote,



          onCancel: () {

            Navigator.of(sheetContext).pop(null);

          },



          onContinue: (note) {

            Navigator.of(sheetContext).pop(note);

          },

        ),

      );

    },

  );

}



// ==========================================================

// CONTENUTO SHEET NOTA

// ==========================================================



class _UnavailableNoteSheet extends StatefulWidget {

  final String? initialNote;



  final VoidCallback onCancel;

  final ValueChanged<String> onContinue;



  const _UnavailableNoteSheet({

    required this.initialNote,

    required this.onCancel,

    required this.onContinue,

  });



  @override

  State<_UnavailableNoteSheet> createState() =>

      _UnavailableNoteSheetState();

}



class _UnavailableNoteSheetState

    extends State<_UnavailableNoteSheet> {

  late final TextEditingController _controller;



  final FocusNode _focusNode = FocusNode();



  @override

  void initState() {

    super.initState();



    _controller = TextEditingController(

      text: widget.initialNote ?? '',

    );

  }



  @override

  void dispose() {

    _controller.dispose();

    _focusNode.dispose();



    super.dispose();

  }



  @override

  Widget build(BuildContext context) {

    final bottomInset =

        MediaQuery.of(context).viewInsets.bottom;



    return AnimatedPadding(

      duration: const Duration(

        milliseconds: 180,

      ),



      curve: Curves.easeOut,



      padding: EdgeInsets.only(

        bottom: bottomInset,

      ),



      child: _BottomSheetFrame(

        child: SingleChildScrollView(

          physics:

              const BouncingScrollPhysics(),



          child: Column(

            mainAxisSize: MainAxisSize.min,



            crossAxisAlignment:

                CrossAxisAlignment.start,



            children: [

              const _SheetHandle(),



              const SizedBox(height: 20),



              // ============================================

              // ICONA + TITOLO

              // ============================================



              Row(

                crossAxisAlignment:

                    CrossAxisAlignment.start,



                children: [

                  Container(

                    width: 46,

                    height: 46,



                    decoration: BoxDecoration(

                      color: _iconSurfaceColor(context),



                      borderRadius:

                          BorderRadius.circular(

                        14,

                      ),

                    ),



                    child: Icon(

                      CupertinoIcons.xmark,



                      size: 21,



                      color:

                          _accentColor(context),

                    ),

                  ),



                  const SizedBox(width: 13),



                  Expanded(

                    child: Column(

                      crossAxisAlignment:

                          CrossAxisAlignment.start,



                      children: [

                        const Text(

                          'Non puoi partecipare?',



                          style: TextStyle(

                            fontSize: 22,

                            height: 1.1,



                            fontWeight:

                                FontWeight.w700,



                            letterSpacing:

                                -0.3,

                          ),

                        ),



                        const SizedBox(

                          height: 6,

                        ),



                        Text(

                          'Se vuoi, puoi lasciare una breve '

                          'nota al responsabile.',



                          style: TextStyle(

                            fontSize: 14,

                            height: 1.4,



                            color: _secondaryTextColor(context).withValues(alpha: 0.58),

                          ),

                        ),

                      ],

                    ),

                  ),

                ],

              ),



              const SizedBox(height: 22),



              // ============================================

              // LABEL

              // ============================================



              Text(

                'NOTA FACOLTATIVA',



                style: TextStyle(

                  fontSize: 11,



                  fontWeight:

                      FontWeight.w600,



                  letterSpacing: 1.3,



                  color: _secondaryTextColor(context).withValues(alpha: 0.42),

                ),

              ),



              const SizedBox(height: 8),



              // ============================================

              // TEXTAREA

              // ============================================



              TextField(

                controller: _controller,

                focusNode: _focusNode,



                minLines: 3,

                maxLines: 5,



                textCapitalization:

                    TextCapitalization.sentences,



                cursorColor:

                    _accentColor(context),



                style: TextStyle(

                  fontSize: 15,

                  height: 1.4,



                  color: _primaryTextColor(context),

                ),



                decoration: InputDecoration(

                  hintText:

                      'Es. Ho già un impegno programmato.',



                  hintStyle: TextStyle(

                    color: _secondaryTextColor(context).withValues(
                  alpha: _isDarkTheme(context) ? 0.40 : 0.65,
                ),

                  ),



                  filled: true,



                  fillColor:

                      _fieldSurfaceColor(context),



                  contentPadding:

                      const EdgeInsets.all(

                    15,

                  ),



                  enabledBorder:

                      OutlineInputBorder(

                    borderRadius:

                        BorderRadius.circular(

                      16,

                    ),



                    borderSide:

                        BorderSide(

                      color: _borderColor(context, darkAlpha: 0.12),

                    ),

                  ),



                  focusedBorder:

                      OutlineInputBorder(

                    borderRadius:

                        BorderRadius.circular(

                      16,

                    ),



                    borderSide:

                        BorderSide(

                      color: _accentColor(context).withValues(

                        alpha: 0.65,

                      ),



                      width: 1.2,

                    ),

                  ),

                ),

              ),



              const SizedBox(height: 10),



              Text(

                'La nota è visibile al responsabile '

                'insieme alla tua indisponibilità.',



                style: TextStyle(

                  fontSize: 12,

                  height: 1.4,



                  color: _secondaryTextColor(context).withValues(alpha: 0.40),

                ),

              ),



              const SizedBox(height: 22),



              // ============================================

              // CONTINUA

              // ============================================



              _SheetPrimaryButton(

                text: 'Continua',



                icon:

                    CupertinoIcons.chevron_forward,



                onTap: () {

                  HapticFeedback.lightImpact();



                  widget.onContinue(

                    _controller.text,

                  );

                },

              ),



              const SizedBox(height: 7),



              // ============================================

              // ANNULLA

              // ============================================



              _CancelButton(

                onTap: widget.onCancel,

              ),

            ],

          ),

        ),

      ),

    );

  }

}



// ==========================================================

// SECONDA CONFERMA "NON DISPONIBILE"

// ==========================================================



Future<bool> _showUnavailableConfirmation(

  BuildContext context,

) async {

  final result =

      await showCupertinoDialog<bool>(

    context: context,



    builder: (dialogContext) {

      return CupertinoAlertDialog(

        title: const Text(

          'Confermi la tua indisponibilità?',

        ),



        content: const Padding(

          padding: EdgeInsets.only(

            top: 8,

          ),



          child: Text(

            'Il responsabile verrà avvisato '

            'e potrà organizzare una sostituzione.',

          ),

        ),



        actions: [

          CupertinoDialogAction(

            onPressed: () {

              Navigator.of(

                dialogContext,

              ).pop(false);

            },



            child: const Text(

              'Annulla',

            ),

          ),



          CupertinoDialogAction(

            isDefaultAction: true,



            onPressed: () {

              HapticFeedback.mediumImpact();



              Navigator.of(

                dialogContext,

              ).pop(true);

            },



            child: const Text(

              'Conferma',

            ),

          ),

        ],

      );

    },

  );



  return result ?? false;

}



// ==========================================================

// CONTENITORE GENERALE BOTTOM SHEET

// ==========================================================



class _BottomSheetFrame extends StatelessWidget {

  final Widget child;



  const _BottomSheetFrame({

    required this.child,

  });



  @override

  Widget build(BuildContext context) {

    return SafeArea(

      top: false,



      child: Align(

        alignment: Alignment.bottomCenter,



        child: Container(

          width: double.infinity,



          constraints: const BoxConstraints(

            maxWidth: 600,

          ),



          padding: const EdgeInsets.fromLTRB(

            18,

            10,

            18,

            14,

          ),



          decoration: BoxDecoration(

            color: _sheetBackground(context),



            borderRadius: BorderRadius.vertical(

              top: Radius.circular(

                28,

              ),

            ),

          ),



          child: child,

        ),

      ),

    );

  }

}



// ==========================================================

// HANDLE iOS

// ==========================================================



class _SheetHandle extends StatelessWidget {

  const _SheetHandle();



  @override

  Widget build(BuildContext context) {

    return Center(

      child: Container(

        width: 37,

        height: 5,



        decoration: BoxDecoration(

          color: _handleColor(context),



          borderRadius:

              BorderRadius.circular(

            999,

          ),

        ),

      ),

    );

  }

}



// ==========================================================

// PULSANTE PRIMARIO SHEET

// ==========================================================



class _SheetPrimaryButton extends StatelessWidget {

  final String text;

  final IconData icon;



  final VoidCallback onTap;



  const _SheetPrimaryButton({

    required this.text,

    required this.icon,

    required this.onTap,

  });



  @override

  Widget build(BuildContext context) {

    return GestureDetector(

      behavior: HitTestBehavior.opaque,



      onTap: onTap,



      child: Container(

        width: double.infinity,

        height: 52,



        alignment: Alignment.center,



        decoration: BoxDecoration(

          color: AppColors.buttonPurple,



          borderRadius:

              BorderRadius.circular(

            16,

          ),

        ),



        child: Row(

          mainAxisAlignment:

              MainAxisAlignment.center,



          children: [

            Text(

              text,



              style: const TextStyle(

                fontSize: 16,



                fontWeight:

                    FontWeight.w600,



                color: Colors.white,

              ),

            ),



            const SizedBox(width: 7),



            Icon(

              icon,



              size: 16,



              color: Colors.white,

            ),

          ],

        ),

      ),

    );

  }

}



// ==========================================================

// ANNULLA

// ==========================================================



class _CancelButton extends StatelessWidget {

  final VoidCallback onTap;



  const _CancelButton({

    required this.onTap,

  });



  @override

  Widget build(BuildContext context) {

    return GestureDetector(

      behavior: HitTestBehavior.opaque,



      onTap: () {

        HapticFeedback.selectionClick();



        onTap();

      },



      child: SizedBox(

        width: double.infinity,

        height: 48,



        child: Center(

          child: Text(

            'Annulla',



            style: TextStyle(

              fontSize: 15,



              color: _secondaryTextColor(context),

            ),

          ),

        ),

      ),

    );

  }

}