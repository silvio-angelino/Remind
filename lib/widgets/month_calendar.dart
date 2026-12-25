import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import 'common.dart';

// ==========================================================
// CALENDARIO DEL MESE
//
// Lo stesso calendario in tutta l'app: nella scheda Calendario e
// ovunque si sceglie una data (nuovo impegno, disponibilità,
// incarico scambiato, area riservata). Mese con le frecce, iniziali
// dei giorni e griglia; il giorno scelto è un cerchio viola pieno,
// oggi ha il numero viola.
// ==========================================================

const List<String> kCalendarMonthNames = [
  'Gennaio',
  'Febbraio',
  'Marzo',
  'Aprile',
  'Maggio',
  'Giugno',
  'Luglio',
  'Agosto',
  'Settembre',
  'Ottobre',
  'Novembre',
  'Dicembre',
];

const List<String> _weekdayInitials = ['L', 'M', 'M', 'G', 'V', 'S', 'D'];

const List<String> _weekdayNames = [
  'lunedì',
  'martedì',
  'mercoledì',
  'giovedì',
  'venerdì',
  'sabato',
  'domenica',
];

DateTime _dayOnly(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime _monthOf(DateTime date) => DateTime(date.year, date.month);

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

class MonthCalendar extends StatelessWidget {
  /// Un giorno qualsiasi del mese da mostrare.
  final DateTime month;
  final DateTime? selectedDate;
  final ValueChanged<DateTime> onSelect;

  /// -1 per il mese precedente, 1 per il successivo.
  final ValueChanged<int> onMoveMonth;

  /// Il pallino sotto il numero: in quel giorno c'è qualcosa.
  final bool Function(DateTime day)? hasMarker;

  /// Fuori da questo intervallo i giorni sono grigi e non si toccano.
  final DateTime? firstDate;
  final DateTime? lastDate;

  const MonthCalendar({
    super.key,
    required this.month,
    required this.selectedDate,
    required this.onSelect,
    required this.onMoveMonth,
    this.hasMarker,
    this.firstDate,
    this.lastDate,
  });

  bool get _canGoBack =>
      firstDate == null || _monthOf(month).isAfter(_monthOf(firstDate!));

  bool get _canGoForward =>
      lastDate == null || _monthOf(month).isBefore(_monthOf(lastDate!));

  bool _isEnabled(DateTime day) =>
      (firstDate == null || !day.isBefore(_dayOnly(firstDate!))) &&
      (lastDate == null || !day.isAfter(_dayOnly(lastDate!)));

  void _move(int delta) {
    if (delta < 0 ? _canGoBack : _canGoForward) {
      onMoveMonth(delta);
    }
  }

  @override
  Widget build(BuildContext context) {
    final secondary = secondaryTextColorOf(context);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity < -150) {
          _move(1);
        } else if (velocity > 150) {
          _move(-1);
        }
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _MonthArrow(
                previous: true,
                enabled: _canGoBack,
                onTap: () => _move(-1),
              ),
              Expanded(
                child: Text(
                  '${kCalendarMonthNames[month.month - 1]} ${month.year}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: primaryTextColorOf(context),
                  ),
                ),
              ),
              _MonthArrow(
                previous: false,
                enabled: _canGoForward,
                onTap: () => _move(1),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ExcludeSemantics(
            child: Row(
              children: [
                for (final initial in _weekdayInitials)
                  Expanded(
                    child: Text(
                      initial,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: secondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _DayGrid(
            month: month,
            selectedDate: selectedDate,
            hasMarker: hasMarker,
            isEnabled: _isEnabled,
            onSelect: onSelect,
          ),
        ],
      ),
    );
  }
}

class _MonthArrow extends StatelessWidget {
  final bool previous;
  final bool enabled;
  final VoidCallback onTap;

  const _MonthArrow({
    required this.previous,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: previous ? 'Mese precedente' : 'Mese successivo',
      onTap: enabled ? onTap : null,
      excludeSemantics: true,
      child: Pressable(
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            previous ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
            size: 28,
            color: enabled
                ? accentColorOf(context)
                : tertiaryTextColorOf(context),
          ),
        ),
      ),
    );
  }
}

class _DayGrid extends StatelessWidget {
  final DateTime month;
  final DateTime? selectedDate;
  final bool Function(DateTime day)? hasMarker;
  final bool Function(DateTime day) isEnabled;
  final ValueChanged<DateTime> onSelect;

  const _DayGrid({
    required this.month,
    required this.selectedDate,
    required this.hasMarker,
    required this.isEnabled,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leading = DateTime(month.year, month.month, 1).weekday - 1;
    final rows = (leading + daysInMonth + 6) ~/ 7;
    final today = _dayOnly(DateTime.now());

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < rows; row++) ...[
          if (row > 0) const SizedBox(height: 4),
          Row(
            children: [
              for (var column = 0; column < 7; column++)
                Expanded(
                  child: _dayCell(
                    context,
                    day: row * 7 + column - leading + 1,
                    daysInMonth: daysInMonth,
                    today: today,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _dayCell(
    BuildContext context, {
    required int day,
    required int daysInMonth,
    required DateTime today,
  }) {
    if (day < 1 || day > daysInMonth) {
      return const SizedBox(height: 42);
    }

    final date = DateTime(month.year, month.month, day);
    final enabled = isEnabled(date);
    final isSelected = selectedDate != null && _sameDay(date, selectedDate!);
    final isToday = _sameDay(date, today);
    final marked = enabled && (hasMarker?.call(date) ?? false);

    final textColor = isSelected
        ? Colors.white
        : !enabled
        ? tertiaryTextColorOf(context)
        : isToday
        ? accentColorOf(context)
        : primaryTextColorOf(context);

    return Semantics(
      button: enabled,
      enabled: enabled,
      selected: isSelected,
      label:
          '${_weekdayNames[date.weekday - 1]} $day '
          '${kCalendarMonthNames[month.month - 1].toLowerCase()}'
          '${isToday ? ', oggi' : ''}'
          '${marked ? ', con impegni' : ''}',
      onTap: enabled ? () => onSelect(date) : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onSelect(date) : null,
        child: SizedBox(
          height: 42,
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.buttonPurple : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    '$day',
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.3),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: isToday || isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: textColor,
                    ),
                  ),
                  if (marked)
                    Positioned(
                      bottom: 4,
                      child: Container(
                        width: 4.5,
                        height: 4.5,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Colors.white
                              : accentColorOf(context),
                          shape: BoxShape.circle,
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
  }
}

/// Il calendario con il mese da sfogliare e il giorno scelto: da
/// mettere dentro un pannello o una pagina.
class MonthCalendarPicker extends StatefulWidget {
  final DateTime? initialDate;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final ValueChanged<DateTime> onChanged;

  const MonthCalendarPicker({
    super.key,
    this.initialDate,
    this.firstDate,
    this.lastDate,
    required this.onChanged,
  });

  @override
  State<MonthCalendarPicker> createState() => _MonthCalendarPickerState();
}

class _MonthCalendarPickerState extends State<MonthCalendarPicker> {
  late DateTime? _selected = widget.initialDate == null
      ? null
      : _dayOnly(widget.initialDate!);

  late DateTime _visibleMonth = _monthOf(_startingDay());

  DateTime _startingDay() {
    var day = _selected ?? _dayOnly(DateTime.now());
    final first = widget.firstDate == null ? null : _dayOnly(widget.firstDate!);
    final last = widget.lastDate == null ? null : _dayOnly(widget.lastDate!);
    if (first != null && day.isBefore(first)) {
      day = first;
    }
    if (last != null && day.isAfter(last)) {
      day = last;
    }
    return day;
  }

  @override
  Widget build(BuildContext context) {
    return MonthCalendar(
      month: _visibleMonth,
      selectedDate: _selected,
      firstDate: widget.firstDate,
      lastDate: widget.lastDate,
      onMoveMonth: (delta) {
        setState(() {
          _visibleMonth = DateTime(
            _visibleMonth.year,
            _visibleMonth.month + delta,
          );
        });
      },
      onSelect: (day) {
        HapticFeedback.selectionClick();
        setState(() => _selected = day);
        widget.onChanged(day);
      },
    );
  }
}

/// Apre il calendario dal basso: un tocco sul giorno lo sceglie e
/// chiude il pannello. Restituisce null se si chiude senza scegliere.
Future<DateTime?> pickDateFromCalendar(
  BuildContext context, {
  required DateTime initialDate,
  DateTime? firstDate,
  DateTime? lastDate,
  String title = 'Scegli il giorno',
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    backgroundColor: cardSurfaceColor(context),
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _CalendarSheet(
      title: title,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    ),
  );
}

class _CalendarSheet extends StatefulWidget {
  final String title;
  final DateTime initialDate;
  final DateTime? firstDate;
  final DateTime? lastDate;

  const _CalendarSheet({
    required this.title,
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
  });

  @override
  State<_CalendarSheet> createState() => _CalendarSheetState();
}

class _CalendarSheetState extends State<_CalendarSheet> {
  bool _closing = false;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                widget.title,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: primaryTextColorOf(context),
                ),
              ),
            ),
            const SizedBox(height: 14),
            MonthCalendarPicker(
              initialDate: widget.initialDate,
              firstDate: widget.firstDate,
              lastDate: widget.lastDate,
              onChanged: (day) {
                if (_closing) {
                  return;
                }
                _closing = true;
                // Un attimo per vedere il cerchio sul giorno scelto.
                Future<void>.delayed(const Duration(milliseconds: 160), () {
                  if (context.mounted &&
                      ModalRoute.of(context)?.isCurrent == true) {
                    Navigator.of(context).pop(day);
                  }
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}
