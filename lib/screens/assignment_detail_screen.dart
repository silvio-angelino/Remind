import 'package:flutter/material.dart';
import '../models/assignment.dart';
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
Color _selectedSurfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFF302A36) : const Color(0xFFF0E8F4);
Color _assistantSurfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFF342B3A) : const Color(0xFFF1E8F5);
Color _roleSurfaceColor(BuildContext context, bool assistant) =>
    _isDarkTheme(context)
        ? (assistant ? const Color(0xFF3B3043) : const Color(0xFF2C2930))
        : (assistant ? const Color(0xFFEDE0F2) : const Color(0xFFF1EDF3));
Color _iconSurfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFF2C2830) : const Color(0xFFF0EAF3);
Color _primaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? Colors.white : const Color(0xFF241F27);
Color _secondaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF6E6872);
Color _accentColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;
Color _contextTextColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFFD9D2DE) : const Color(0xFF4E4652);
Color _borderColor(BuildContext context, {double darkAlpha = 0.08}) =>
    _isDarkTheme(context)
        ? Colors.white.withValues(alpha: darkAlpha)
        : const Color(0xFFD9CFDE);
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
const _weekdays = [
  'Lunedì',
  'Martedì',
  'Mercoledì',
  'Giovedì',
  'Venerdì',
  'Sabato',
  'Domenica',
];
String _fullDate(DateTime date) {
  return '${_weekdays[date.weekday - 1]} '
      '${date.day} '
      '${_months[date.month - 1]} '
      '${date.year}';
}
String _periodLabel(Assignment assignment) {
  final end = assignment.endDate;
  if (end == null ||
      (assignment.date.year == end.year &&
          assignment.date.month == end.month &&
          assignment.date.day == end.day)) {
    return _fullDate(assignment.date);
  }
  if (assignment.date.year == end.year &&
      assignment.date.month == end.month) {
    return 'Dal ${assignment.date.day} '
        'all’${end.day} '
        '${_months[end.month - 1]} '
        '${end.year}';
  }
  return 'Dal '
      '${assignment.date.day} '
      '${_months[assignment.date.month - 1]} '
      'al '
      '${end.day} '
      '${_months[end.month - 1]} '
      '${end.year}';
}
class AssignmentDetailScreen extends StatefulWidget {
  final String assignmentId;
  const AssignmentDetailScreen({
    super.key,
    required this.assignmentId,
  });
  @override
  State<AssignmentDetailScreen> createState() =>
      _AssignmentDetailScreenState();
}
class _AssignmentDetailScreenState
    extends State<AssignmentDetailScreen> {
  bool _working = false;
  Future<void> _confirm(Assignment assignment) async {
    if (_working) {
      return;
    }
    setState(() {
      _working = true;
    });
    try {
      await AppScope.of(context).updateAssignmentStatus(
        assignment.id,
        AssignmentStatus.confirmed,
      );
      if (!mounted) {
        return;
      }
      _success('Incarico confermato.');
    } catch (error) {
      if (!mounted) {
        return;
      }
      _error(error);
    } finally {
      if (mounted) {
        setState(() {
          _working = false;
        });
      }
    }
  }
  Future<void> _setUnavailable(Assignment assignment) async {
    if (_working) {
      return;
    }
    final controller = TextEditingController(
      text: assignment.note ?? '',
    );
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _surfaceColor(context),
          title: const Text(
            'Non sono disponibile',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Il responsabile verrà informato '
                'e potrà organizzare una sostituzione.',
                style: TextStyle(
                  color: _secondaryTextColor(context),
                  height: 1.4,
                ),
              ),
              const SizedBox(
                height: 15,
              ),
              TextField(
                controller: controller,
                maxLines: 3,
                decoration: darkFieldDecoration(
                  hint: 'Nota facoltativa',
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
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.buttonPurple,
              ),
              child: const Text(
                'Conferma',
              ),
            ),
          ],
        );
      },
    );
    if (result != true || !mounted) {
      controller.dispose();
      return;
    }
    setState(() {
      _working = true;
    });
    try {
      await AppScope.of(context).updateAssignmentStatus(
        assignment.id,
        AssignmentStatus.unavailable,
        note: controller.text.trim(),
      );
      if (!mounted) {
        return;
      }
      _success('Disponibilità aggiornata.');
    } catch (error) {
      if (!mounted) {
        return;
      }
      _error(error);
    } finally {
      controller.dispose();
      if (mounted) {
        setState(() {
          _working = false;
        });
      }
    }
  }
  Future<void> _reset(Assignment assignment) async {
    if (_working) {
      return;
    }
    setState(() {
      _working = true;
    });
    try {
      await AppScope.of(context).updateAssignmentStatus(
        assignment.id,
        AssignmentStatus.pending,
      );
      if (!mounted) {
        return;
      }
      _success(
        'La risposta è tornata su “Da confermare”.',
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      _error(error);
    } finally {
      if (mounted) {
        setState(() {
          _working = false;
        });
      }
    }
  }
  Future<void> _changeAvailability(
    Assignment assignment,
  ) async {
    final action = await showModalBottomSheet<_AvailabilityAction>(
      context: context,
      backgroundColor: _surfaceColor(context),
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              18,
              0,
              18,
              22,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Modifica disponibilità',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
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
                    color: _secondaryTextColor(context),
                  ),
                ),
                const SizedBox(
                  height: 10,
                ),
                // SONO DISPONIBILE
                ListTile(
                  selected:
                      assignment.status ==
                      AssignmentStatus.confirmed,
                  selectedTileColor: _selectedSurfaceColor(sheetContext),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      14,
                    ),
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(
                    horizontal: 8,
                  ),
                  leading: const _ActionIcon(
                    icon: Icons.check_rounded,
                    color: AppColors.confirmed,
                  ),
                  title: const Text(
                    'Sono disponibile',
                  ),
                  trailing:
                      assignment.status ==
                          AssignmentStatus.confirmed
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: _accentColor(context),
                          size: 20,
                        )
                      : null,
                  onTap: () {
                    Navigator.pop(
                      sheetContext,
                      _AvailabilityAction.confirm,
                    );
                  },
                ),
                // NON SONO DISPONIBILE
                ListTile(
                  selected:
                      assignment.status ==
                      AssignmentStatus.unavailable,
                  selectedTileColor: _selectedSurfaceColor(sheetContext),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      14,
                    ),
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(
                    horizontal: 8,
                  ),
                  leading: const _ActionIcon(
                    icon: Icons.close_rounded,
                    color: AppColors.unavailable,
                  ),
                  title: const Text(
                    'Non sono disponibile',
                  ),
                  trailing:
                      assignment.status ==
                          AssignmentStatus.unavailable
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: _accentColor(context),
                          size: 20,
                        )
                      : null,
                  onTap: () {
                    Navigator.pop(
                      sheetContext,
                      _AvailabilityAction.unavailable,
                    );
                  },
                ),
                // TORNA A DA CONFERMARE
                ListTile(
                  selected:
                      assignment.status ==
                      AssignmentStatus.pending,
                  selectedTileColor: _selectedSurfaceColor(sheetContext),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      14,
                    ),
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(
                    horizontal: 8,
                  ),
                  leading: _ActionIcon(
                    icon: Icons.schedule_rounded,
                    color: _accentColor(context),
                  ),
                  title: const Text(
                    'Torna a “Da confermare”',
                  ),
                  trailing:
                      assignment.status ==
                          AssignmentStatus.pending
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: _accentColor(context),
                          size: 20,
                        )
                      : null,
                  onTap: () {
                    Navigator.pop(
                      sheetContext,
                      _AvailabilityAction.reset,
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || action == null) {
      return;
    }
    switch (action) {
      case _AvailabilityAction.confirm:
        await _confirm(assignment);
        break;
      case _AvailabilityAction.unavailable:
        await _setUnavailable(assignment);
        break;
      case _AvailabilityAction.reset:
        await _reset(assignment);
        break;
    }
  }
  Future<void> _changeAssignmentDate(
    Assignment assignment,
  ) async {
    if (_working) {
      return;
    }
    final now = DateTime.now();
    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );
    final currentDate = DateTime(
      assignment.date.year,
      assignment.date.month,
      assignment.date.day,
    );
    final firstDate = currentDate.isBefore(today)
        ? currentDate
        : today;
    final lastYear = currentDate.year > today.year + 5
        ? currentDate.year
        : today.year + 5;
    final lastDate = DateTime(
      lastYear,
      12,
      31,
    );
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: currentDate,
      firstDate: firstDate,
      lastDate: lastDate,
      locale: const Locale('it', 'IT'),
      helpText: 'Nuova data dell’incarico',
      cancelText: 'Annulla',
      confirmText: 'Seleziona',
    );
    if (!mounted || selectedDate == null) {
      return;
    }
    final normalizedSelectedDate = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
    );
    if (normalizedSelectedDate == currentDate) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _surfaceColor(dialogContext),
        title: const Text(
          'Conferma nuova data',
        ),
        content: Text(
          'L’incarico verrà spostato da ${_fullDate(currentDate)} '
          'a ${_fullDate(normalizedSelectedDate)}. '
          'La nuova data sarà mostrata nella Home e nel Calendario.',
          style: TextStyle(
            color: _secondaryTextColor(dialogContext),
            height: 1.4,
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
              'Conferma',
            ),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) {
      return;
    }
    setState(() {
      _working = true;
    });
    try {
      await AppScope.of(context).updateAssignmentDate(
        assignment.id,
        normalizedSelectedDate,
      );
      if (!mounted) {
        return;
      }
      _success(
        'Data dell’incarico aggiornata.',
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      _error(error);
    } finally {
      if (mounted) {
        setState(() {
          _working = false;
        });
      }
    }
  }
  void _success(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
        ),
      ),
    );
  }
  void _error(Object error) {
    showFriendlyErrorSnackBar(
      context,
      error,
      fallback:
          'Non è stato possibile completare l’operazione. Riprova.',
    );
  }
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final assignment = state.assignmentById(
      widget.assignmentId,
    );
    if (assignment == null) {
      return Scaffold(
        backgroundColor: _pageBackground(context),
        appBar: AppBar(
          backgroundColor: AppColors.purple,
          foregroundColor: Colors.white,
          title: const Text(
            'Dettaglio incarico',
          ),
        ),
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(
              24,
            ),
            child: Text(
              'Questo incarico non è più disponibile.',
              style: TextStyle(
                color: _secondaryTextColor(context),
              ),
            ),
          ),
        ),
      );
    }
    final showAdvanceBanner =
        assignment.requiresConfirmation &&
        assignment.status == AssignmentStatus.pending &&
        assignment.date
                .difference(
                  DateTime.now(),
                )
                .inDays >
            7;
    return Scaffold(
      backgroundColor: _pageBackground(context),
      appBar: AppBar(
        backgroundColor: AppColors.purple,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Dettaglio incarico',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            22,
            22,
            22,
            28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showAdvanceBanner) ...[
                AppCard(
                  padding: EdgeInsets.all(
                    14,
                  ),
                  child: Row(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 19,
                        color: _accentColor(context),
                      ),
                      SizedBox(
                        width: 10,
                      ),
                      Expanded(
                        child: Text(
                          'Puoi confermare questo incarico già da ora. '
                          'La disponibilità potrà essere modificata in seguito.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color:
                                _secondaryTextColor(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(
                  height: 16,
                ),
              ],
              AppCard(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    _RoleHeader(
                      assignment: assignment,
                    ),
                    const SizedBox(
                      height: 14,
                    ),
                    Text(
                      assignment.displayTitle,
                      style: const TextStyle(
                        fontSize: 25,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (assignment.displaySubtitle !=
                        null) ...[
                      const SizedBox(
                        height: 7,
                      ),
                      Text(
                        assignment.displaySubtitle!,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          color:
                              _secondaryTextColor(context),
                        ),
                      ),
                    ],
                    if (assignment.roleContextText !=
                        null) ...[
                      const SizedBox(
                        height: 14,
                      ),
                      _RoleContext(
                        assignment: assignment,
                      ),
                    ],
                    const SizedBox(
                      height: 22,
                    ),
                    _DetailRow(
                      icon: Icons.calendar_month_outlined,
                      label:
                          assignment.endDate == null
                          ? 'Data'
                          : 'Periodo',
                      value: _periodLabel(
                        assignment,
                      ),
                    ),
                    if (assignment.time.isNotEmpty) ...[
                      const SizedBox(
                        height: 17,
                      ),
                      _DetailRow(
                        icon: Icons.schedule_outlined,
                        label: 'Ora',
                        value: assignment.time,
                      ),
                    ],
                    if (assignment.location != null) ...[
                      const SizedBox(
                        height: 17,
                      ),
                      _DetailRow(
                        icon:
                            Icons.location_on_outlined,
                        label: 'Luogo',
                        value: assignment.location!,
                      ),
                    ],
                    if (assignment.durationMinutes >
                        0) ...[
                      const SizedBox(
                        height: 17,
                      ),
                      _DetailRow(
                        icon: Icons.timer_outlined,
                        label: 'Durata',
                        value:
                            '${assignment.durationMinutes} min',
                      ),
                    ],
                    if (!assignment.isAssistant &&
                        assignment.assistantName !=
                            null) ...[
                      const SizedBox(
                        height: 17,
                      ),
                      _DetailRow(
                        icon:
                            Icons.people_outline_rounded,
                        label: 'Assistente',
                        value:
                            assignment.assistantName!,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(
                height: 16,
              ),
              if (!assignment.requiresConfirmation)
                const _CleaningInformationCard()
              else ...[
                _AvailabilityCard(
                  assignment: assignment,
                ),
                const SizedBox(
                  height: 20,
                ),
                if (assignment.status ==
                    AssignmentStatus.pending)
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _working
                              ? null
                              : () {
                                  _confirm(
                                    assignment,
                                  );
                                },
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                AppColors.buttonPurple,
                            foregroundColor:
                                Colors.white,
                            minimumSize:
                                const Size.fromHeight(
                              52,
                            ),
                            shape:
                                RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(
                                16,
                              ),
                            ),
                          ),
                          icon: _working
                              ? const SizedBox(
                                  width: 17,
                                  height: 17,
                                  child:
                                      CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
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
                      const SizedBox(
                        width: 10,
                      ),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _working
                              ? null
                              : () {
                                  _setUnavailable(
                                    assignment,
                                  );
                                },
                          style:
                              OutlinedButton.styleFrom(
                            foregroundColor:
                                _primaryTextColor(context),
                            backgroundColor:
                                _surfaceColor(context),
                            minimumSize:
                                const Size.fromHeight(
                              52,
                            ),
                            side: BorderSide(
                              color: _isDarkTheme(context)
                                  ? _borderColor(
                                      context,
                                      darkAlpha: 0.14,
                                    )
                                  : const Color(0xFFCDBFD4),
                              width: _isDarkTheme(context) ? 1 : 1.2,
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
                    ],
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _working
                          ? null
                          : () {
                              _changeAvailability(
                                assignment,
                              );
                            },
                      style:
                          OutlinedButton.styleFrom(
                        foregroundColor: _accentColor(context),
                        backgroundColor: _surfaceColor(context),
                        side: BorderSide(
                          color: _accentColor(context).withValues(alpha: 0.35),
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
                  ),
                const SizedBox(
                  height: 24,
                ),
                Center(
                  child: TextButton.icon(
                    onPressed: _working
                        ? null
                        : () => _changeAssignmentDate(
                              assignment,
                            ),
                    style: TextButton.styleFrom(
                      foregroundColor: _secondaryTextColor(context),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    icon: const Icon(
                      Icons.swap_horiz_rounded,
                      size: 18,
                    ),
                    label: const Text(
                      'Hai scambiato questo incarico?',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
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
  }
}
enum _AvailabilityAction {
  confirm,
  unavailable,
  reset,
}
class _RoleHeader extends StatelessWidget {
  final Assignment assignment;
  const _RoleHeader({
    required this.assignment,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: _roleSurfaceColor(context, assignment.isAssistant),
        borderRadius: BorderRadius.circular(
          999,
        ),
      ),
      child: Text(
        assignment.roleLabel,
        style: TextStyle(
          color: _accentColor(context),
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}
class _RoleContext extends StatelessWidget {
  final Assignment assignment;
  const _RoleContext({
    required this.assignment,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(
        12,
      ),
      decoration: BoxDecoration(
        color: assignment.isAssistant
            ? _assistantSurfaceColor(context)
            : _surfaceAltColor(context),
        borderRadius: BorderRadius.circular(
          14,
        ),
        border: Border.all(
          color: assignment.isAssistant
              ? _accentColor(context).withValues(alpha: 0.18)
              : _borderColor(context, darkAlpha: 0.06),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            assignment.isAssistant
                ? Icons.people_alt_outlined
                : Icons.person_outline_rounded,
            size: 19,
            color: _accentColor(context),
          ),
          const SizedBox(
            width: 10,
          ),
          Expanded(
            child: Text(
              assignment.roleContextText!,
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                color: _contextTextColor(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
class _AvailabilityCard extends StatelessWidget {
  final Assignment assignment;
  const _AvailabilityCard({
    required this.assignment,
  });
  @override
  Widget build(BuildContext context) {
    late final String statusText;
    late final Color statusColor;
    late final IconData statusIcon;
    switch (assignment.status) {
      case AssignmentStatus.pending:
        statusText = 'Da confermare';
        statusColor = _accentColor(context);
        statusIcon = Icons.schedule_rounded;
        break;
      case AssignmentStatus.confirmed:
        statusText = 'Disponibilità confermata';
        statusColor = AppColors.confirmed;
        statusIcon =
            Icons.check_circle_outline_rounded;
        break;
      case AssignmentStatus.unavailable:
        statusText = 'Non disponibile';
        statusColor = AppColors.unavailable;
        statusIcon = Icons.cancel_outlined;
        break;
    }
    final hasNote =
        assignment.note != null &&
        assignment.note!.trim().isNotEmpty;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Disponibilità',
            style: TextStyle(
              fontSize: 13,
              color: _secondaryTextColor(context),
            ),
          ),
          const SizedBox(
            height: 10,
          ),
          Row(
            children: [
              Icon(
                statusIcon,
                size: 20,
                color: statusColor,
              ),
              const SizedBox(
                width: 9,
              ),
              Expanded(
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 16,
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (assignment.status ==
                  AssignmentStatus.unavailable &&
              hasNote) ...[
            const SizedBox(
              height: 14,
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(
                12,
              ),
              decoration: BoxDecoration(
                color: _surfaceAltColor(context),
                borderRadius: BorderRadius.circular(
                  13,
                ),
              ),
              child: Text(
                assignment.note!.trim(),
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: _secondaryTextColor(context),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
class _CleaningInformationCard extends StatelessWidget {
  const _CleaningInformationCard();
  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.cleaning_services_outlined,
            color: _accentColor(context),
          ),
          SizedBox(
            width: 12,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Conferma non richiesta',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(
                  height: 5,
                ),
                Text(
                  'Questo impegno riguarda l’intero gruppo di servizio. '
                  'Resta visibile per tutta la settimana indicata',
                  style: TextStyle(
                    fontSize: 13,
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
class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: _iconSurfaceColor(context),
            borderRadius: BorderRadius.circular(
              12,
            ),
          ),
          child: Icon(
            icon,
            size: 19,
            color: _accentColor(context),
          ),
        ),
        const SizedBox(
          width: 12,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: _secondaryTextColor(context),
                ),
              ),
              const SizedBox(
                height: 3,
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _ActionIcon({
    required this.icon,
    required this.color,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(
          alpha: 0.10,
        ),
        borderRadius: BorderRadius.circular(
          12,
        ),
      ),
      child: Icon(
        icon,
        size: 20,
        color: color,
      ),
    );
  }
}
