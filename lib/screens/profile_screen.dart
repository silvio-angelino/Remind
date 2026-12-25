import 'package:flutter/material.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../app_version.dart';
import '../state/app_state.dart';

import '../theme/app_colors.dart';
import '../widgets/common.dart';
import '../widgets/reminders.dart';

import '../utils/date_labels.dart';
import 'account_details_screen.dart';
import 'availability_screen.dart';

import 'settings_screen.dart';

import 'supabase_admin_screen.dart';

import 'tutorial_screen.dart';

bool _isDarkTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _pageBackground(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor;

Color _surfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.surface : const Color(0xFFFFFFFF);

Color _secondaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF6E6872);

Color _accentColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  /// Accende o spegne un avviso; se non è possibile, spiega perché.
  Future<void> _changeReminder(
    BuildContext context,
    String preference,
    bool value,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final state = AppScope.of(context);
    final result = await state.changeNotificationPreference(preference, value);
    showReminderProblem(messenger, state, result);
  }

  /// Sotto le notifiche: quando arriverà la prossima, se il server lo dice.
  static String _reminderFooter(AppState state) {
    if (!state.nextReminderKnown ||
        state.notificationsBlocked ||
        state.limitedInBackground) {
      return 'I promemoria arrivano al mattino.';
    }
    final next = state.nextReminder;
    if (next == null) {
      return 'Per ora non ci sono avvisi in programma.';
    }
    final when = reminderTimeLabel(next.when, DateTime.now());
    if (next.title.isEmpty) {
      return 'Prossimo avviso $when.';
    }
    // «Cosa direste?» finisce già da sola.
    final stop = RegExp(r'[.?!…]$').hasMatch(next.title) ? '' : '.';
    return 'Prossimo avviso $when: ${next.title}$stop';
  }

  /// Sotto "Disponibilità": il prossimo periodo segnato, oppure a cosa
  /// serve la pagina.
  static String _availabilitySubtitle(AppState state) {
    final periods = state.upcomingUnavailabilityPeriods;
    if (periods.isEmpty) {
      return 'Segna quando non puoi ricevere incarichi';
    }
    final first = periods.first;
    final main =
        'Non disponibile '
        '${unavailabilityLabel(first.startDate, first.endDate, DateTime.now())}';
    final others = periods.length - 1;
    if (others == 0) {
      return main;
    }
    return others == 1
        ? '$main e in un altro periodo'
        : '$main e in altri $others periodi';
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);

    final initials =
        '${state.name.isNotEmpty ? state.name[0] : ''}'
                '${state.surname.isNotEmpty ? state.surname[0] : ''}'
            .toUpperCase();

    final canManage = state.role == 'admin' || state.role == 'responsible';

    return Scaffold(
      backgroundColor: _pageBackground(context),
      body: SafeArea(
        bottom: false,
        // L'intestazione scorre insieme al resto: non resta fissa.
        child: HeaderScrollView(
          header: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: double.infinity,
                color: AppColors.purple,
                padding: const EdgeInsets.fromLTRB(22, 18, 14, 18),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.person_outline_rounded,
                        color: Colors.white,
                        size: 23,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Profilo',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.35,
                        ),
                      ),
                    ),
                    _HeaderIconButton(
                      icon: Icons.settings_outlined,
                      tooltip: 'Impostazioni',
                      onTap: () => _open(context, const SettingsScreen()),
                    ),
                  ],
                ),
              ),
            ],
          ),
          body: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              24,
              20,
              38 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GroupedSection(
                  children: [
                    _AccountRow(
                      initials: initials,
                      name: state.fullName,
                      congregation: state.congregation,
                      onTap: () => _open(context, const AccountDetailsScreen()),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                GroupedSection(
                  title: 'Incarichi',
                  dividerIndent: GroupedRow.iconIndent,
                  children: [
                    GroupedRow(
                      icon: Icons.event_busy_outlined,
                      title: 'Disponibilità',
                      subtitle: _availabilitySubtitle(state),
                      subtitleMaxLines: 2,
                      onTap: () => _open(context, const AvailabilityScreen()),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                GroupedSection(
                  title: 'Notifiche',
                  footer: _reminderFooter(state),
                  children: [
                    const _NotificationsIntro(),
                    _ReminderRow(
                      title: '7 giorni prima',
                      subtitle: 'Avviso anticipato',
                      value: state.notify7Days,
                      onChanged: state.notificationsSupported
                          ? (value) => _changeReminder(context, '7_days', value)
                          : null,
                    ),
                    _ReminderRow(
                      title: '1 giorno prima',
                      subtitle: 'Promemoria principale',
                      value: state.notify1Day,
                      onChanged: state.notificationsSupported
                          ? (value) => _changeReminder(context, '1_day', value)
                          : null,
                    ),
                    _ReminderRow(
                      title: 'Il giorno stesso',
                      subtitle: 'Ultimo avviso',
                      value: state.notifySameDay,
                      onChanged: state.notificationsSupported
                          ? (value) =>
                                _changeReminder(context, 'same_day', value)
                          : null,
                    ),
                    _ReminderRow(
                      title: 'Nuovi incarichi',
                      subtitle: 'Anche cambi e annullamenti',
                      value: state.notifyChanges,
                      onChanged: state.notificationsSupported
                          ? (value) =>
                                _changeReminder(context, 'changes', value)
                          : null,
                    ),
                    // Accesi, ma il telefono non li lascia comparire.
                    if (state.notificationsBlocked)
                      GroupedRow(
                        icon: Icons.notifications_off_outlined,
                        iconColor: destructiveColorOf(context),
                        title: 'Notifiche bloccate',
                        subtitle:
                            'Il telefono non mostra gli avvisi di Remind. Tocca per consentirli.',
                        subtitleMaxLines: 3,
                        onTap: state.openNotificationSettings,
                      )
                    // Con Remind chiusa il telefono li terrebbe in attesa.
                    else if (state.limitedInBackground)
                      GroupedRow(
                        icon: Icons.battery_alert_outlined,
                        iconColor: destructiveColorOf(context),
                        title: 'Remind è limitata dal telefono',
                        subtitle:
                            'Gli avvisi arrivano solo quando la apri. Tocca, poi scegli Batteria e togli il limite.',
                        subtitleMaxLines: 4,
                        onTap: state.openPhoneSettings,
                      ),
                    if (state.notificationsSupported &&
                        state.anyNotificationOn &&
                        !state.notificationsBlocked)
                      const _TestPushRow(),
                  ],
                ),
                const SizedBox(height: 30),
                const SectionHeader('Tema dell’app'),
                const SizedBox(height: 10),
                const ThemeModePicker(),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: FootnoteText(
                    '“Automatico” segue il tema del dispositivo.',
                  ),
                ),
                const SizedBox(height: 30),
                GroupedSection(
                  title: 'Gestione e assistenza',
                  dividerIndent: GroupedRow.iconIndent,
                  children: [
                    if (canManage)
                      GroupedRow(
                        icon: Icons.lock_outline_rounded,
                        title: 'Area riservata',
                        onTap: () =>
                            _open(context, const SupabaseAdminScreen()),
                      ),
                    GroupedRow(
                      icon: Icons.play_circle_outline_rounded,
                      title: 'Come funziona Remind',
                      subtitle: 'Rivedi la guida iniziale',
                      onTap: () =>
                          _open(context, const TutorialScreen(replay: true)),
                    ),
                    GroupedRow(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'Segnala un problema',
                      subtitle: 'Invia una segnalazione tecnica',
                      onTap: () => _open(context, const ReportIssueScreen()),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Center(
                  child: Text(
                    'Remind $kAppVersion',
                    style: TextStyle(
                      fontSize: 13,
                      color: tertiaryTextColorOf(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Prima riga della scheda Notifiche: icona e spiegazione breve.
class _NotificationsIntro extends StatelessWidget {
  const _NotificationsIntro();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.buttonPurple,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.notifications_active_outlined,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Promemoria',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: primaryTextColorOf(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Per i tuoi incarichi e i tuoi impegni personali. Scegli quando riceverli.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.3,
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

/// Riga di un promemoria con il suo interruttore.
class _ReminderRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const _ReminderRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    // Una voce sola per chi usa TalkBack: titolo, quando arriva e se è
    // acceso.
    return Semantics(
      container: true,
      toggled: value,
      enabled: onChanged != null,
      label: '$title, $subtitle',
      onTap: onChanged == null ? null : () => onChanged!(!value),
      excludeSemantics: true,
      child: Pressable(
        highlight: true,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 11, 14, 11),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: primaryTextColorOf(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: _secondaryTextColor(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              AppSwitch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

/// L'avviso di prova: fa la stessa strada dei promemoria, e la riga dice
/// se è arrivato.
class _TestPushRow extends StatelessWidget {
  const _TestPushRow();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final test = state.testPush;
    // Con la batteria limitata arriva solo perché Remind è aperta.
    final limited = state.limitedInBackground;

    return Semantics(
      liveRegion: test != TestPush.none,
      child: GroupedRow(
        action: true,
        title: test == TestPush.none || test == TestPush.coming
            ? 'Invia un avviso di prova'
            : 'Invia un altro avviso di prova',
        subtitle: switch (test) {
          TestPush.none => 'Per vedere se arriva su questo telefono',
          TestPush.coming =>
            'In arrivo tra qualche secondo. Puoi anche uscire da Remind.',
          TestPush.arrived when limited =>
            'È arrivato, ma solo perché Remind è aperta.',
          TestPush.arrived => 'È arrivato: gli avvisi funzionano.',
          TestPush.missing =>
            'Non è arrivato. Controlla la connessione e riprova.',
          TestPush.unsure =>
            'Non l’hai visto? Nelle impostazioni del telefono togli a Remind i limiti della batteria, poi riprova.',
          TestPush.failed =>
            'Non è stato possibile inviarlo. Controlla la connessione e riprova.',
        },
        subtitleMaxLines: 4,
        trailing: switch (test) {
          TestPush.coming => SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: accentColorOf(context),
            ),
          ),
          TestPush.arrived when !limited => Icon(
            Icons.check_circle_outline_rounded,
            size: 22,
            color: accentColorOf(context),
          ),
          _ => null,
        },
        onTap: test == TestPush.coming ? null : state.sendTestPush,
      ),
    );
  }
}

/// La riga con iniziali, nome e congregazione: apre i dati
/// personali dell'account.
class _AccountRow extends StatelessWidget {
  final String initials;
  final String name;
  final String congregation;
  final VoidCallback onTap;

  const _AccountRow({
    required this.initials,
    required this.name,
    required this.congregation,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$name, dati personali e account',
      onTap: onTap,
      excludeSemantics: true,
      child: Pressable(
        highlight: true,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.buttonPurple,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  initials,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                        color: primaryTextColorOf(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Congregazione di $congregation',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: _secondaryTextColor(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Dati personali e account',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _accentColor(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: tertiaryTextColorOf(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================

// PULSANTE HEADER

// =============================================================

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;

  final String tooltip;

  final VoidCallback onTap;

  const _HeaderIconButton({
    required this.icon,

    required this.tooltip,

    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,

      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),

        child: Material(
          color: Colors.transparent,

          child: InkWell(
            onTap: onTap,

            borderRadius: BorderRadius.circular(14),

            splashColor: Colors.white.withValues(alpha: 0.10),

            highlightColor: Colors.white.withValues(alpha: 0.06),

            child: SizedBox(
              width: 44,

              height: 44,

              child: Icon(icon, color: Colors.white, size: 22),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================

// SEGNALA MALFUNZIONAMENTO

// =============================================================

class ReportIssueScreen extends StatefulWidget {
  const ReportIssueScreen({super.key});

  @override
  State<ReportIssueScreen> createState() => _ReportIssueScreenState();
}

class _ReportIssueScreenState extends State<ReportIssueScreen> {
  final TextEditingController _controller = TextEditingController();

  bool _working = false;

  bool _sent = false;

  String? _error;

  @override
  void dispose() {
    _controller.dispose();

    super.dispose();
  }

  Future<void> _send() async {
    closeKeyboard();

    final text = _controller.text.trim();

    if (text.length < 10) {
      setState(() {
        _error = 'Descrivi il problema con qualche dettaglio in più.';
      });

      return;
    }

    if (_working) return;

    setState(() {
      _working = true;

      _error = null;
    });

    try {
      await Supabase.instance.client.rpc(
        'remind_submit_issue_v1',

        params: {'p_message': text},
      );

      if (!mounted) return;

      setState(() {
        _working = false;

        _sent = true;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _working = false;

        _error = friendlyErrorMessage(
          error,
          fallback: 'Non è stato possibile inviare la segnalazione. Riprova.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final header = PageHeader(
      title: 'Segnala un problema',
      onBack: () => Navigator.of(context).pop(),
    );

    return Scaffold(
      backgroundColor: _pageBackground(context),
      body: HeaderSafeArea(
        child: _sent
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  Expanded(child: _success()),
                ],
              )
            : HeaderScrollView(header: header, body: _form()),
      ),
    );
  }

  Widget _form() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 38),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Cosa non sta funzionando?',

            style: TextStyle(
              fontSize: 23,

              fontWeight: FontWeight.w800,

              letterSpacing: -0.35,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Descrivi brevemente cosa è successo.',

            style: TextStyle(
              fontSize: 14,

              height: 1.5,

              color: _secondaryTextColor(context),
            ),
          ),

          const SizedBox(height: 22),

          Container(
            decoration: BoxDecoration(
              color: _surfaceColor(context),

              borderRadius: BorderRadius.circular(kCardRadius),
              border: _error == null
                  ? null
                  : Border.all(
                      color: destructiveColorOf(context).withValues(alpha: 0.7),
                    ),
            ),

            child: Stack(
              children: [
                TextField(
                  controller: _controller,

                  minLines: 7,

                  maxLines: 12,

                  maxLength: 2000,

                  textCapitalization: TextCapitalization.sentences,

                  decoration: InputDecoration(
                    hintText: 'Es. Quando apro un incarico…',

                    hintStyle: TextStyle(color: _secondaryTextColor(context)),

                    contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 38),

                    counterText: '',

                    border: InputBorder.none,
                  ),

                  onChanged: (_) {
                    setState(() {
                      if (_error != null) {
                        _error = null;
                      }
                    });
                  },
                ),

                Positioned(
                  right: 16,

                  bottom: 10,

                  child: Text(
                    '${_controller.text.length}/2000',

                    style: TextStyle(
                      fontSize: 13,

                      color: _secondaryTextColor(
                        context,
                      ).withValues(alpha: 0.72),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (_error != null) ...[
            const SizedBox(height: 9),

            Text(
              _error!,

              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: destructiveColorOf(context),
              ),
            ),
          ],

          const SizedBox(height: 24),

          SizedBox(
            height: 52,

            child: FilledButton.icon(
              onPressed: _working ? null : _send,

              style: FilledButton.styleFrom(
                backgroundColor: AppColors.buttonPurple,

                foregroundColor: Colors.white,

                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(kCardRadius),
                ),
              ),

              icon: _working
                  ? const SizedBox(
                      width: 18,

                      height: 18,

                      child: CircularProgressIndicator(
                        strokeWidth: 2,

                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 19),

              label: Text(
                _working ? 'Invio…' : 'Invia segnalazione',

                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _success() {
    return FillOrScroll(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
      child: Column(
        children: [
          const Spacer(),

          Container(
            width: 72,

            height: 72,

            decoration: const BoxDecoration(
              color: AppColors.buttonPurple,

              shape: BoxShape.circle,
            ),

            child: const Icon(
              Icons.check_rounded,

              color: Colors.white,

              size: 37,
            ),
          ),

          const SizedBox(height: 20),

          const Text(
            'Segnalazione inviata',

            textAlign: TextAlign.center,

            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
          ),

          const SizedBox(height: 9),

          Text(
            'È stata aggiunta all’Area riservata. '
            'Chi gestisce Remind potrà prenderla in carico.',

            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 14,

              height: 1.5,

              color: _secondaryTextColor(context),
            ),
          ),

          const Spacer(),

          PrimaryButton(
            text: 'Chiudi',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
