import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'shell_screen.dart';

class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  final PageController _controller = PageController();

  int _currentPage = 0;

  static const List<_TutorialPageData> _pages = [
    _TutorialPageData(
      label: '1. Home',
      title: 'La Home contiene tutto',
      description:
          'Il prossimo incarico è sempre in evidenza. Tocca “Conferma” o “Non posso” per indicare la tua disponibilità. Puoi cambiarla in qualsiasi momento.',
      hint:
          'Usa questi pulsanti con attenzione: se scegli “Non posso”, il responsabile viene avvisato e può organizzare una sostituzione.',
    ),
    _TutorialPageData(
      label: '2. Calendario',
      title: 'Tutti i tuoi impegni, a colpo d’occhio',
      description:
          'Nel Calendario puoi vedere gli incarichi e gli altri impegni del mese. Toccando un giorno, trovi tutto ciò che hai in programma.',
    ),
    _TutorialPageData(
      label: '3. Notifiche',
      title: 'Scegli quando ricevere i promemoria',
      description:
          'Puoi decidere con quanto anticipo Remind deve avvisarti dei tuoi incarichi.',
    ),
  ];

  bool get _isLastPage => _currentPage == _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finishTutorial() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const ShellScreen(),
      ),
      (route) => false,
    );
  }

  Future<void> _next() async {
    HapticFeedback.selectionClick();

    if (_isLastPage) {
      _finishTutorial();
      return;
    }

    await _controller.nextPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _previous() async {
    if (_currentPage == 0) {
      return;
    }

    HapticFeedback.selectionClick();

    await _controller.previousPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = _TutorialColors.of(context);

    return Scaffold(
      backgroundColor: colors.page,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                22,
                10,
                14,
                4,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tutorial',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: colors.primaryText,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      _finishTutorial();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: colors.accent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    child: const Text(
                      'Salta',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                },
                itemBuilder: (context, index) {
                  final page = _pages[index];

                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      22,
                      6,
                      22,
                      16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _TutorialPreview(
                          index: index,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          page.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                            color: colors.accent,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          page.title,
                          style: TextStyle(
                            fontSize: 28,
                            height: 1.08,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.55,
                            color: colors.primaryText,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          page.description,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.48,
                            color: colors.secondaryText,
                          ),
                        ),
                        if (page.hint != null) ...[
                          const SizedBox(height: 14),
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  width: 3,
                                  decoration: BoxDecoration(
                                    color: colors.accent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Text(
                                    page.hint!,
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.42,
                                      color: colors.secondaryText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                22,
                4,
                22,
                20,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _pages.length,
                      (index) {
                        final selected = index == _currentPage;

                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          width: selected ? 23 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: selected
                                ? colors.accent
                                : colors.borderStrong,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 11),
                  Row(
                    children: [
                      if (_currentPage > 0) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _previous,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(53),
                              foregroundColor: colors.primaryText,
                              side: BorderSide(
                                color: colors.borderStrong,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(17),
                              ),
                            ),
                            child: const Text(
                              'Indietro',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: FilledButton(
                          onPressed: _next,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(53),
                            backgroundColor: const Color(0xFF765792),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(17),
                            ),
                          ),
                          child: Text(
                            _isLastPage ? 'Entra in Remind' : 'Avanti',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TutorialPageData {
  final String label;
  final String title;
  final String description;
  final String? hint;

  const _TutorialPageData({
    required this.label,
    required this.title,
    required this.description,
    this.hint,
  });
}

class _TutorialPreview extends StatelessWidget {
  final int index;

  const _TutorialPreview({
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _TutorialColors.of(context);

    Widget content;

    if (index == 0) {
      content = const _AssignmentsPreview();
    } else if (index == 1) {
      content = const _CalendarPreview();
    } else {
      content = const _NotificationsPreview();
    }

    const previewHeight = 440.0;

    return Center(
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(
          maxWidth: 390,
        ),
        decoration: BoxDecoration(
          color: colors.previewFrame,
          borderRadius: BorderRadius.circular(31),
          border: Border.all(
            color: colors.borderStrong,
          ),
          boxShadow: colors.isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        padding: const EdgeInsets.all(8),
        child: SizedBox(
          height: previewHeight,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: ColoredBox(
              color: colors.previewBackground,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// ANTEPRIMA NOTIFICHE - PASSO 3
// ==========================================================

class _NotificationsPreview extends StatelessWidget {
  const _NotificationsPreview();

  @override
  Widget build(BuildContext context) {
    final colors = _TutorialColors.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        15,
        17,
        15,
        15,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Notifiche',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.35,
              color: colors.primaryText,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 15,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: colors.border,
              ),
            ),
            child: const Column(
              children: [
                _NotificationRow(
                  title: '7 giorni prima',
                  subtitle: 'Avviso anticipato',
                ),
                _PreviewDivider(),
                _NotificationRow(
                  title: '1 giorno prima',
                  subtitle: 'Promemoria principale',
                ),
                _PreviewDivider(),
                _NotificationRow(
                  title: 'Il giorno stesso',
                  subtitle: 'Ultimo avviso',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  final String title;
  final String subtitle;

  const _NotificationRow({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _TutorialColors.of(context);

    return SizedBox(
      height: 86,
      child: Row(
        children: [
          Container(
            width: 43,
            height: 43,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.iconSurface,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              Icons.notifications_none_rounded,
              size: 20,
              color: colors.accentSoft,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                    color: colors.primaryText,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _FakeSwitch(
            enabled: false,
          ),
        ],
      ),
    );
  }
}

class _FakeSwitch extends StatelessWidget {
  final bool enabled;

  const _FakeSwitch({
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _TutorialColors.of(context);

    return Container(
      width: 57,
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: enabled
            ? const Color(0xFF765792)
            : colors.switchBackground,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: enabled
              ? const Color(0xFF765792)
              : colors.switchBorder,
          width: 1.5,
        ),
      ),
      alignment: enabled
          ? Alignment.centerRight
          : Alignment.centerLeft,
      child: Container(
        width: 25,
        height: 25,
        decoration: BoxDecoration(
          color: enabled
              ? Colors.white
              : colors.switchThumb,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

// ==========================================================
// ANTEPRIMA HOME / PROSSIMO IMPEGNO - PASSO 1
// ==========================================================

class _AssignmentsPreview extends StatelessWidget {
  const _AssignmentsPreview();

  @override
  Widget build(BuildContext context) {
    final colors = _TutorialColors.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        14,
        13,
        14,
        10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Prossimo impegno',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: colors.primaryText,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(23),
              border: Border.all(
                color: colors.border,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _LargeDateTile(
                  month: 'NOV',
                  day: '8',
                  weekday: 'DOM',
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      top: 4,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Lettura biblica',
                          style: TextStyle(
                            fontSize: 19,
                            height: 1.02,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.45,
                            color: colors.primaryText,
                          ),
                        ),
                        const SizedBox(height: 13),
                        Row(
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 16,
                              color: colors.secondaryText,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Domenica 8 novembre',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: colors.secondaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFFE8E4EA),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Text(
                              'Da confermare',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: colors.primaryText,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF765792),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.check_rounded,
                        size: 20,
                        color: Colors.white,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Conferma',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: colors.borderStrong,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.close_rounded,
                        size: 19,
                        color: colors.primaryText,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Non posso',
                        style: TextStyle(
                          fontSize: 14,
                          color: colors.primaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Row(
            children: [
              Expanded(
                child: Text(
                  'I tuoi prossimi impegni',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17.5,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.35,
                    color: colors.primaryText,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Container(
                constraints: const BoxConstraints(
                  minWidth: 26,
                ),
                height: 25,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                ),
                decoration: BoxDecoration(
                  color: colors.countSurface,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '7',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: colors.accentSoft,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Visualizza tutti',
                style: TextStyle(
                  fontSize: 11,
                  color: colors.accentSoft,
                ),
              ),
              const SizedBox(width: 3),
              Icon(
                Icons.chevron_right_rounded,
                size: 15,
                color: colors.accentSoft,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const _UpcomingAssignmentRow(
            range: '9–15',
            month: 'NOV',
            title: 'Pulizie Sala del Regno - Gruppo 2',
            subtitle: '9–15 novembre',
          ),
          const _UpcomingAssignmentRow(
            range: '16–22',
            month: 'NOV',
            title: 'Audio/Video',
            subtitle: '16–22 novembre',
          ),
        ],
      ),
    );
  }
}

class _LargeDateTile extends StatelessWidget {
  final String month;
  final String day;
  final String weekday;

  const _LargeDateTile({
    required this.month,
    required this.day,
    required this.weekday,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _TutorialColors.of(context);

    return Container(
      width: 78,
      height: 103,
      decoration: BoxDecoration(
        color: colors.dateTile,
        borderRadius: BorderRadius.circular(21),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            month,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: Color(0xFF705789),
            ),
          ),
          const SizedBox(height: 5),
          const SizedBox(height: 1),
          Text(
            day,
            style: const TextStyle(
              fontSize: 40,
              height: 0.9,
              fontWeight: FontWeight.w700,
              color: Color(0xFF705789),
            ),
          ),
          const SizedBox(height: 9),
          Text(
            weekday,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: Color(0xFF705789),
            ),
          ),
        ],
      ),
    );
  }
}

class _UpcomingAssignmentRow extends StatelessWidget {
  final String range;
  final String month;
  final String title;
  final String subtitle;

  const _UpcomingAssignmentRow({
    required this.range,
    required this.month,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _TutorialColors.of(context);

    return Container(
      height: 54,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: colors.border,
          ),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 66,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  range,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: colors.primaryText,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  month,
                  style: TextStyle(
                    fontSize: 7,
                    letterSpacing: 0.8,
                    color: colors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: colors.primaryText,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 10,
                    color: colors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: colors.secondaryText,
          ),
        ],
      ),
    );
  }
}

// ==========================================================
// ANTEPRIMA CALENDARIO - PASSO 2
// ==========================================================

class _CalendarPreview extends StatelessWidget {
  const _CalendarPreview();

  @override
  Widget build(BuildContext context) {
    final colors = _TutorialColors.of(context);

    const days = <String>[
      '',
      '',
      '',
      '1',
      '2',
      '3',
      '4',
      '5',
      '6',
      '7',
      '8',
      '9',
      '10',
      '11',
      '12',
      '13',
      '14',
      '15',
      '16',
      '17',
      '18',
      '19',
      '20',
      '21',
      '22',
      '23',
      '24',
      '25',
      '26',
      '27',
      '28',
      '29',
      '30',
      '31',
      '',
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        14,
        11,
        14,
        9,
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(
              15,
              13,
              15,
              11,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: colors.border,
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const _CalendarArrow(
                      icon: Icons.chevron_left_rounded,
                    ),
                    Expanded(
                      child: Text(
                        '2026',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.25,
                          color: colors.primaryText,
                        ),
                      ),
                    ),
                    const _CalendarArrow(
                      icon: Icons.chevron_right_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 17),
                Row(
                  children: [
                    for (final weekday in const [
                      'L',
                      'M',
                      'M',
                      'G',
                      'V',
                      'S',
                      'D',
                    ])
                      Expanded(
                        child: Text(
                          weekday,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 9,
                            color: colors.secondaryText,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: days.length,
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisExtent: 37,
                    mainAxisSpacing: 2,
                    crossAxisSpacing: 3,
                  ),
                  itemBuilder: (context, index) {
                    final value = days[index];

                    if (value.isEmpty) {
                      return const SizedBox.shrink();
                    }

                    final selected = value == '6';

                    final hasEvent = const {
                      '11',
                      '12',
                      '19',
                      '20',
                      '26',
                      '28',
                    }.contains(value);

                    return Container(
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF765792)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Text(
                            value,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: selected
                                  ? Colors.white
                                  : colors.primaryText,
                            ),
                          ),
                          if (hasEvent)
                            Positioned(
                              bottom: 4,
                              child: Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: selected
                                      ? Colors.white
                                      : colors.eventDot,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 11),
          Container(
            width: double.infinity,
            height: 54,
            padding: const EdgeInsets.symmetric(
              horizontal: 17,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: colors.border,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.iconSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 20,
                    color: colors.accentSoft,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    'Aggiungi impegno',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: colors.primaryText,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: colors.secondaryText,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarArrow extends StatelessWidget {
  final IconData icon;

  const _CalendarArrow({
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _TutorialColors.of(context);

    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: colors.border,
        ),
      ),
      child: Icon(
        icon,
        size: 21,
        color: colors.primaryText,
      ),
    );
  }
}

class _PreviewDivider extends StatelessWidget {
  const _PreviewDivider();

  @override
  Widget build(BuildContext context) {
    final colors = _TutorialColors.of(context);

    return Container(
      height: 1,
      color: colors.border,
    );
  }
}

// ==========================================================
// COLORI CHIARO / SCURO
// ==========================================================

class _TutorialColors {
  final bool isDark;

  final Color page;
  final Color previewFrame;
  final Color previewBackground;

  final Color surface;
  final Color iconSurface;

  final Color primaryText;
  final Color secondaryText;

  final Color accent;
  final Color accentSoft;

  final Color border;
  final Color borderStrong;

  final Color switchBackground;
  final Color switchBorder;
  final Color switchThumb;

  final Color countSurface;
  final Color dateTile;
  final Color eventDot;

  const _TutorialColors({
    required this.isDark,
    required this.page,
    required this.previewFrame,
    required this.previewBackground,
    required this.surface,
    required this.iconSurface,
    required this.primaryText,
    required this.secondaryText,
    required this.accent,
    required this.accentSoft,
    required this.border,
    required this.borderStrong,
    required this.switchBackground,
    required this.switchBorder,
    required this.switchThumb,
    required this.countSurface,
    required this.dateTile,
    required this.eventDot,
  });

  factory _TutorialColors.of(
    BuildContext context,
  ) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    if (isDark) {
      return const _TutorialColors(
        isDark: true,
        page: Color(0xFF232323),
        previewFrame: Color(0xFF181818),
        previewBackground: Color(0xFF232323),
        surface: Color(0xFF242424),
        iconSurface: Color(0xFF1D1D1D),
        primaryText: Colors.white,
        secondaryText: Color(0xFFB6B0B9),
        accent: Color(0xFFBFA0D3),
        accentSoft: Color(0xFFD2B0E7),
        border: Color(0xFF3A383B),
        borderStrong: Color(0xFF555056),
        switchBackground: Color(0xFF383239),
        switchBorder: Color(0xFF9C93A1),
        switchThumb: Color(0xFF9F98A5),
        countSurface: Color(0xFF342A39),
        dateTile: Color(0xFFF0E7F4),
        eventDot: Color(0xFFD1AFE5),
      );
    }

    return const _TutorialColors(
      isDark: false,
      page: Color(0xFFF6F3F8),
      previewFrame: Color(0xFFFFFFFF),
      previewBackground: Color(0xFFF6F3F8),
      surface: Color(0xFFFFFFFF),
      iconSurface: Color(0xFFF0EAF3),
      primaryText: Color(0xFF241F27),
      secondaryText: Color(0xFF6E6872),
      accent: Color(0xFF705789),
      accentSoft: Color(0xFF705789),
      border: Color(0xFFE0D8E4),
      borderStrong: Color(0xFFCFC3D3),
      switchBackground: Color(0xFFECE6EF),
      switchBorder: Color(0xFFB3A8B8),
      switchThumb: Color(0xFF988E9D),
      countSurface: Color(0xFFECE3F1),
      dateTile: Color(0xFFF0E7F4),
      eventDot: Color(0xFF9B75B4),
    );
  }
}
