import 'package:flutter/material.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../state/app_state.dart';

import '../theme/app_colors.dart';

import 'account_details_screen.dart';

import 'settings_screen.dart';

import 'supabase_admin_screen.dart';

bool _isDarkTheme(BuildContext context) =>

    Theme.of(context).brightness == Brightness.dark;

Color _pageBackground(BuildContext context) =>

    Theme.of(context).scaffoldBackgroundColor;

Color _surfaceColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.surface : const Color(0xFFFFFFFF);

Color _surfaceAltColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.surfaceAlt : const Color(0xFFF3EFF5);

Color _secondaryTextColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF6E6872);

Color _accentColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;

Color _borderColor(BuildContext context, {double darkAlpha = 0.07}) =>

    _isDarkTheme(context)

        ? Colors.white.withValues(alpha: darkAlpha)

        : const Color(0xFFD9CFDE);

Color _dividerColor(BuildContext context) =>

    _isDarkTheme(context)

        ? const Color(0xFF353535)

        : const Color(0xFFE6DFE9);

class ProfileScreen extends StatelessWidget {

  const ProfileScreen({

    super.key,

  });

  @override

  Widget build(BuildContext context) {

    final state =

        AppScope.of(context);

    final initials =

        '${state.name.isNotEmpty ? state.name[0] : ''}'

        '${state.surname.isNotEmpty ? state.surname[0] : ''}'

            .toUpperCase();

    final canManage =

        state.role == 'admin' ||

        state.role == 'responsible';

    return Scaffold(

      backgroundColor: _pageBackground(context),

      body: SafeArea(

        bottom: false,

        child: Column(

          children: [

            // =================================================

            // HEADER

            // =================================================

            Container(

              width: double.infinity,

              color: AppColors.purple,

              padding:

                  const EdgeInsets.fromLTRB(

                22,

                18,

                14,

                18,

              ),

              child: Row(

                children: [

                  Container(

                    width: 42,

                    height: 42,

                    decoration: BoxDecoration(

                      color: Colors.white

                          .withValues(

                        alpha: 0.12,

                      ),

                      borderRadius:

                          BorderRadius.circular(

                        14,

                      ),

                    ),

                    child: const Icon(

                      Icons

                          .person_outline_rounded,

                      color:

                          Colors.white,

                      size: 23,

                    ),

                  ),

                  const SizedBox(

                    width: 12,

                  ),

                  const Expanded(

                    child: Text(

                      'Profilo',

                      style: TextStyle(

                        color:

                            Colors.white,

                        fontSize: 25,

                        fontWeight:

                            FontWeight

                                .w800,

                        letterSpacing:

                            -0.35,

                      ),

                    ),

                  ),

                  _HeaderIconButton(

                    icon: Icons

                        .settings_outlined,

                    tooltip:

                        'Impostazioni',

                    onTap: () {

                      Navigator.of(

                        context,

                      ).push(

                        MaterialPageRoute(

                          builder: (_) =>

                              const SettingsScreen(),

                        ),

                      );

                    },

                  ),

                ],

              ),

            ),

            // =================================================

            // CONTENUTO

            // =================================================

            Expanded(

              child:

                  SingleChildScrollView(

                physics:

                    const BouncingScrollPhysics(),

                padding:

                    const EdgeInsets.fromLTRB(

                  22,

                  24,

                  22,

                  38,

                ),

                child: Column(

                  crossAxisAlignment:

                      CrossAxisAlignment

                          .start,

                  children: [

                    // =========================================

                    // ACCOUNT

                    // =========================================

                    GestureDetector(

                      behavior:

                          HitTestBehavior

                              .opaque,

                      onTap: () {

                        Navigator.of(

                          context,

                        ).push(

                          MaterialPageRoute(

                            builder: (_) =>

                                const AccountDetailsScreen(),

                          ),

                        );

                      },

                      child: _AdaptiveCard(

                        padding:

                            const EdgeInsets

                                .all(

                          17,

                        ),

                        child: Row(

                          children: [

                            Container(

                              width: 52,

                              height: 52,

                              alignment:

                                  Alignment

                                      .center,

                              decoration:

                                  BoxDecoration(

                                color:

                                    AppColors

                                        .buttonPurple,

                                borderRadius:

                                    BorderRadius

                                        .circular(

                                  17,

                                ),

                              ),

                              child: Text(

                                initials,

                                style:

                                    const TextStyle(

                                  color:

                                      Colors.white,

                                  fontSize:

                                      18,

                                  fontWeight:

                                      FontWeight

                                          .w800,

                                ),

                              ),

                            ),

                            const SizedBox(

                              width: 14,

                            ),

                            Expanded(

                              child: Column(

                                crossAxisAlignment:

                                    CrossAxisAlignment

                                        .start,

                                children: [

                                  Text(

                                    state

                                        .fullName,

                                    maxLines:

                                        1,

                                    overflow:

                                        TextOverflow

                                            .ellipsis,

                                    style:

                                        const TextStyle(

                                      fontSize:

                                          19,

                                      fontWeight:

                                          FontWeight

                                              .w800,

                                      letterSpacing:

                                          -0.2,

                                    ),

                                  ),

                                  const SizedBox(

                                    height: 4,

                                  ),

                                  Text(

                                    'Congregazione di ${state.congregation}',

                                    maxLines:

                                        1,

                                    overflow:

                                        TextOverflow

                                            .ellipsis,

                                    style: TextStyle(

                                      fontSize: 13,

                                      color: _secondaryTextColor(context),

                                    ),

                                  ),

                                  const SizedBox(

                                    height: 5,

                                  ),

                                  Text(

                                    'Dati personali e account',

                                    style: TextStyle(

                                      fontSize: 12,

                                      fontWeight: FontWeight.w600,

                                      color: _accentColor(context),

                                    ),

                                  ),

                                ],

                              ),

                            ),

                            const SizedBox(

                              width: 8,

                            ),

                            Icon(

                              Icons.chevron_right_rounded,

                              color: _secondaryTextColor(context),

                              size: 24,

                            ),

                          ],

                        ),

                      ),

                    ),

                    // =========================================

                    // NOTIFICHE

                    // =========================================

                    const SizedBox(

                      height: 27,

                    ),

                    const _SectionTitle(

                      'Notifiche',

                    ),

                    const SizedBox(

                      height: 10,

                    ),

                    _AdaptiveCard(

                      padding:

                          const EdgeInsets

                              .symmetric(

                        horizontal: 15,

                        vertical: 2,

                      ),

                      child: Column(

                        children: [

                          _AdaptiveSettingRow(

                            icon: Icons

                                .notifications_none_rounded,

                            title:

                                '7 giorni prima',

                            subtitle:

                                'Avviso anticipato',

                            trailing:

                                Switch(

                              value: state

                                  .notify7Days,

                              onChanged: state

                                  .setNotify7Days,

                            ),

                            onTap: () {

                              state

                                  .setNotify7Days(

                                !state

                                    .notify7Days,

                              );

                            },

                          ),

                          Divider(

                              height: 1,

                              color: _dividerColor(context),

                            ),

                          _AdaptiveSettingRow(

                            icon: Icons

                                .notifications_none_rounded,

                            title:

                                '1 giorno prima',

                            subtitle:

                                'Promemoria principale',

                            trailing:

                                Switch(

                              value: state

                                  .notify1Day,

                              onChanged: state

                                  .setNotify1Day,

                            ),

                            onTap: () {

                              state

                                  .setNotify1Day(

                                !state

                                    .notify1Day,

                              );

                            },

                          ),

                          Divider(

                              height: 1,

                              color: _dividerColor(context),

                            ),

                          _AdaptiveSettingRow(

                            icon: Icons

                                .notifications_none_rounded,

                            title:

                                'Il giorno stesso',

                            subtitle:

                                'Ultimo avviso',

                            trailing:

                                Switch(

                              value: state

                                  .notifySameDay,

                              onChanged: state

                                  .setNotifySameDay,

                            ),

                            onTap: () {

                              state

                                  .setNotifySameDay(

                                !state

                                    .notifySameDay,

                              );

                            },

                          ),

                        ],

                      ),

                    ),

                    // =========================================

                    // GESTIONE E ASSISTENZA

                    // =========================================

                    const SizedBox(

                      height: 27,

                    ),

                    const _SectionTitle(

                      'Gestione e assistenza',

                    ),

                    const SizedBox(

                      height: 10,

                    ),

                    // =========================================

                    // AREA RISERVATA

                    // =========================================

                    if (canManage) ...[

                      _RoundedActionCard(

                        icon: Icons

                            .lock_outline_rounded,

                        title:

                            'Area riservata',

                        onTap: () {

                          Navigator.of(

                            context,

                          ).push(

                            MaterialPageRoute(

                              builder: (_) =>

                                  const SupabaseAdminScreen(),

                            ),

                          );

                        },

                      ),

                      const SizedBox(

                        height: 10,

                      ),

                    ],

                    // =========================================

                    // SEGNALAZIONE

                    // =========================================

                    _RoundedActionCard(

                      icon: Icons

                          .chat_bubble_outline_rounded,

                      title:

                          'Segnala un malfunzionamento',

                      subtitle:

                          'Invia una segnalazione tecnica',

                      onTap: () {

                        Navigator.of(

                          context,

                        ).push(

                          MaterialPageRoute(

                            builder: (_) =>

                                const ReportIssueScreen(),

                          ),

                        );

                      },

                    ),

                    const SizedBox(

                      height: 28,

                    ),

                    const Center(

                      child: Text(

                        'Remind',

                        style: TextStyle(

                          fontSize: 11,

                          color: Color(

                            0xFF797979,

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

// =============================================================

// PULSANTE HEADER

// =============================================================

class _AdaptiveCard extends StatelessWidget {

  final Widget child;

  final EdgeInsetsGeometry padding;

  const _AdaptiveCard({

    required this.child,

    this.padding = const EdgeInsets.all(16),

  });

  @override

  Widget build(BuildContext context) {

    return Container(

      width: double.infinity,

      padding: padding,

      decoration: BoxDecoration(

        color: _surfaceColor(context),

        borderRadius: BorderRadius.circular(20),

        border: Border.all(

          color: _borderColor(context),

        ),

      ),

      child: child,

    );

  }

}

class _AdaptiveSettingRow extends StatelessWidget {

  final IconData icon;

  final String title;

  final String? subtitle;

  final Widget? trailing;

  final VoidCallback? onTap;

  const _AdaptiveSettingRow({

    required this.icon,

    required this.title,

    this.subtitle,

    this.trailing,

    this.onTap,

  });

  @override

  Widget build(BuildContext context) {

    return InkWell(

      onTap: onTap,

      borderRadius: BorderRadius.circular(14),

      child: Padding(

        padding: const EdgeInsets.symmetric(vertical: 12),

        child: Row(

          children: [

            Container(

              width: 38,

              height: 38,

              decoration: BoxDecoration(

                color: _surfaceAltColor(context),

                borderRadius: BorderRadius.circular(12),

              ),

              child: Icon(

                icon,

                size: 19,

                color: _accentColor(context),

              ),

            ),

            const SizedBox(width: 12),

            Expanded(

              child: Column(

                crossAxisAlignment: CrossAxisAlignment.start,

                children: [

                  Text(

                    title,

                    style: const TextStyle(

                      fontSize: 14.5,

                      fontWeight: FontWeight.w700,

                    ),

                  ),

                  if (subtitle != null && subtitle!.trim().isNotEmpty) ...[

                    const SizedBox(height: 3),

                    Text(

                      subtitle!,

                      style: TextStyle(

                        fontSize: 12,

                        height: 1.3,

                        color: _secondaryTextColor(context),

                      ),

                    ),

                  ],

                ],

              ),

            ),

            if (trailing != null) ...[

              const SizedBox(width: 8),

              trailing!,

            ],

          ],

        ),

      ),

    );

  }

}

class _HeaderIconButton

    extends StatelessWidget {

  final IconData icon;

  final String tooltip;

  final VoidCallback onTap;

  const _HeaderIconButton({

    required this.icon,

    required this.tooltip,

    required this.onTap,

  });

  @override

  Widget build(

    BuildContext context,

  ) {

    return Tooltip(

      message: tooltip,

      child: ClipRRect(

        borderRadius:

            BorderRadius.circular(

          14,

        ),

        child: Material(

          color:

              Colors.transparent,

          child: InkWell(

            onTap: onTap,

            borderRadius:

                BorderRadius.circular(

              14,

            ),

            splashColor:

                Colors.white

                    .withValues(

              alpha: 0.10,

            ),

            highlightColor:

                Colors.white

                    .withValues(

              alpha: 0.06,

            ),

            child: SizedBox(

              width: 44,

              height: 44,

              child: Icon(

                icon,

                color:

                    Colors.white,

                size: 22,

              ),

            ),

          ),

        ),

      ),

    );

  }

}

// =============================================================

// TITOLO SEZIONE

// =============================================================

class _SectionTitle

    extends StatelessWidget {

  final String title;

  const _SectionTitle(

    this.title,

  );

  @override

  Widget build(

    BuildContext context,

  ) {

    return Text(

      title,

      style:

          const TextStyle(

        fontSize: 18,

        fontWeight:

            FontWeight.w800,

        letterSpacing:

            -0.15,

      ),

    );

  }

}

// =============================================================

// CARD AZIONE

// =============================================================

class _RoundedActionCard extends StatelessWidget {

  final IconData icon;

  final String title;

  final String? subtitle;

  final VoidCallback onTap;

  const _RoundedActionCard({

    required this.icon,

    required this.title,

    this.subtitle,

    required this.onTap,

  });

  @override

  Widget build(BuildContext context) {

    final radius = BorderRadius.circular(20);

    return ClipRRect(

      borderRadius: radius,

      child: Material(

        color: _surfaceColor(context),

        child: InkWell(

          onTap: onTap,

          borderRadius: radius,

          splashColor: _accentColor(context).withValues(alpha: 0.08),

          highlightColor: _accentColor(context).withValues(alpha: 0.04),

          child: Container(

            width: double.infinity,

            padding: const EdgeInsets.all(16),

            decoration: BoxDecoration(

              borderRadius: radius,

              border: Border.all(

                color: _borderColor(context),

              ),

            ),

            child: Row(

              children: [

                Container(

                  width: 42,

                  height: 42,

                  decoration: BoxDecoration(

                    color: _surfaceAltColor(context),

                    borderRadius: BorderRadius.circular(13),

                  ),

                  child: Icon(

                    icon,

                    size: 21,

                    color: _accentColor(context),

                  ),

                ),

                const SizedBox(width: 13),

                Expanded(

                  child: Column(

                    crossAxisAlignment: CrossAxisAlignment.start,

                    mainAxisAlignment: MainAxisAlignment.center,

                    children: [

                      Text(

                        title,

                        style: const TextStyle(

                          fontSize: 15,

                          fontWeight: FontWeight.w700,

                        ),

                      ),

                      if (subtitle != null && subtitle!.trim().isNotEmpty) ...[

                        const SizedBox(height: 4),

                        Text(

                          subtitle!,

                          style: TextStyle(

                            fontSize: 12,

                            height: 1.3,

                            color: _secondaryTextColor(context),

                          ),

                        ),

                      ],

                    ],

                  ),

                ),

                const SizedBox(width: 8),

                Icon(

                  Icons.chevron_right_rounded,

                  size: 22,

                  color: _secondaryTextColor(context),

                ),

              ],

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

class ReportIssueScreen

    extends StatefulWidget {

  const ReportIssueScreen({

    super.key,

  });

  @override

  State<ReportIssueScreen>

      createState() =>

          _ReportIssueScreenState();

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

    FocusScope.of(context).unfocus();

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

        params: {

          'p_message': text,

        },

      );

      if (!mounted) return;

      setState(() {

        _working = false;

        _sent = true;

      });

    } catch (_) {

      if (!mounted) return;

      setState(() {

        _working = false;

        _error = 'Non sono riuscito a inviare la segnalazione. Riprova.';

      });

    }

  }

  @override

  Widget build(BuildContext context) {

    return Scaffold(

      backgroundColor: _pageBackground(context),

      appBar: AppBar(

        backgroundColor: AppColors.purple,

        foregroundColor: Colors.white,

        title: const Text(

          'Segnala un malfunzionamento',

          style: TextStyle(fontWeight: FontWeight.w800),

        ),

      ),

      body: SafeArea(

        top: false,

        child: _sent ? _success() : _form(),

      ),

    );

  }

  Widget _form() {

    return ListView(

      physics: const BouncingScrollPhysics(),

      padding: const EdgeInsets.fromLTRB(22, 24, 22, 38),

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

            borderRadius: BorderRadius.circular(18),

            border: Border.all(

              color: _error == null

                  ? _borderColor(context)

                  : _accentColor(context).withValues(alpha: 0.55),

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

                  hintStyle: TextStyle(

                    color: _secondaryTextColor(context),

                  ),

                  contentPadding: const EdgeInsets.fromLTRB(

                    16,

                    16,

                    16,

                    38,

                  ),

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

                    fontSize: 12,

                    color: _secondaryTextColor(context)

                        .withValues(alpha: 0.72),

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

              fontSize: 12.5,

              color: _accentColor(context),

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

                borderRadius: BorderRadius.circular(17),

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

                : const Icon(

                    Icons.send_rounded,

                    size: 19,

                  ),

            label: Text(

              _working ? 'Invio…' : 'Invia segnalazione',

              style: const TextStyle(fontWeight: FontWeight.w700),

            ),

          ),

        ),

      ],

    );

  }

  Widget _success() {

    return Padding(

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

            style: TextStyle(

              fontSize: 25,

              fontWeight: FontWeight.w800,

            ),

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

          SizedBox(

            width: double.infinity,

            height: 50,

            child: FilledButton(

              onPressed: () {

                Navigator.pop(context);

              },

              style: FilledButton.styleFrom(

                backgroundColor: AppColors.buttonPurple,

                foregroundColor: Colors.white,

                shape: RoundedRectangleBorder(

                  borderRadius: BorderRadius.circular(16),

                ),

              ),

              child: const Text(

                'Chiudi',

                style: TextStyle(fontWeight: FontWeight.w700),

              ),

            ),

          ),

        ],

      ),

    );

  }

}
