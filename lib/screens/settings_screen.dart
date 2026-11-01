import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/push_notification_service.dart';
import '../theme/app_colors.dart';
import '../theme/theme_controller.dart';
import 'auth_screens.dart';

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

Color _borderColor(
  BuildContext context, {
  double darkAlpha = 0.07,
}) =>
    _isDarkTheme(context)
        ? Colors.white.withValues(alpha: darkAlpha)
        : const Color(0xFFD9CFDE);

Color _dividerColor(BuildContext context) =>
    _isDarkTheme(context)
        ? Colors.white.withValues(alpha: 0.06)
        : const Color(0xFFD9CFDE);

Color _dangerTextColor(BuildContext context) =>
    _isDarkTheme(context)
        ? const Color(0xFFDD8A94)
        : const Color(0xFF9A3E4A);

Color _dangerSurfaceColor(BuildContext context) =>
    _isDarkTheme(context)
        ? const Color(0xFF3B292D)
        : const Color(0xFFFCEDEF);

const String _privacyPolicyUrl =
    'https://remindappinfo-cmd.github.io/remind-legal/';

const String _accountDeletionInfoUrl =
    'https://remindappinfo-cmd.github.io/remind-legal/elimina-account.html';

Future<void> _openLegalUrl(
  BuildContext context,
  String url,
) async {
  try {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );

    if (opened || !context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Non è stato possibile aprire la pagina.',
        ),
      ),
    );
  } catch (_) {
    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Non è stato possibile aprire la pagina.',
        ),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
  });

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
        elevation: 0,
        title: const Text(
          'Impostazioni',
          style: TextStyle(
            fontWeight:
                FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          physics:
              const BouncingScrollPhysics(),
          padding:
              const EdgeInsets.fromLTRB(
            22,
            24,
            22,
            38,
          ),
          children: [
            const _SectionTitle(
              'Aspetto',
            ),
            const SizedBox(
              height: 10,
            ),
            _SettingsCard(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons
                            .palette_outlined,
                        size: 20,
                        color:
                            _accentColor(
                          context,
                        ),
                      ),
                      const SizedBox(
                        width: 10,
                      ),
                      const Text(
                        'Tema dell’app',
                        style:
                            TextStyle(
                          fontSize:
                              15,
                          fontWeight:
                              FontWeight
                                  .w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(
                    height: 14,
                  ),
                  ValueListenableBuilder<
                      ThemeMode>(
                    valueListenable:
                        ThemeController
                            .instance,
                    builder: (
                      context,
                      currentMode,
                      _,
                    ) {
                      return Row(
                        children: [
                          Expanded(
                            child:
                                _ThemeChoice(
                              icon: Icons
                                  .dark_mode_outlined,
                              label:
                                  'Scuro',
                              selected:
                                  currentMode ==
                                      ThemeMode
                                          .dark,
                              onTap:
                                  () {
                                ThemeController
                                    .instance
                                    .setThemeMode(
                                  ThemeMode
                                      .dark,
                                );
                              },
                            ),
                          ),
                          const SizedBox(
                            width: 8,
                          ),
                          Expanded(
                            child:
                                _ThemeChoice(
                              icon: Icons
                                  .light_mode_outlined,
                              label:
                                  'Chiaro',
                              selected:
                                  currentMode ==
                                      ThemeMode
                                          .light,
                              onTap:
                                  () {
                                ThemeController
                                    .instance
                                    .setThemeMode(
                                  ThemeMode
                                      .light,
                                );
                              },
                            ),
                          ),
                          const SizedBox(
                            width: 8,
                          ),
                          Expanded(
                            child:
                                _ThemeChoice(
                              icon: Icons
                                  .phone_android_rounded,
                              label:
                                  'Sistema',
                              selected:
                                  currentMode ==
                                      ThemeMode
                                          .system,
                              onTap:
                                  () {
                                ThemeController
                                    .instance
                                    .setThemeMode(
                                  ThemeMode
                                      .system,
                                );
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(
              height: 27,
            ),
            const _SectionTitle(
              'Privacy e sicurezza',
            ),
            const SizedBox(
              height: 10,
            ),
            _SettingsGroup(
              children: [
                _SettingsTile(
                  icon: Icons
                      .lock_reset_rounded,
                  title:
                      'Cambia password',
                  subtitle:
                      'Aggiorna la password del tuo account',
                  onTap: () {
                    Navigator.of(
                      context,
                    ).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const ChangePasswordScreen(),
                      ),
                    );
                  },
                ),
                const _GroupDivider(),
                _SettingsTile(
                  icon: Icons
                      .privacy_tip_outlined,
                  title:
                      'Privacy Policy',
                  subtitle:
                      'Consulta l’informativa completa sulla privacy',
                  onTap: () {
                    _openLegalUrl(
                      context,
                      _privacyPolicyUrl,
                    );
                  },
                ),
                const _GroupDivider(),
                _SettingsTile(
                  icon: Icons
                      .manage_accounts_outlined,
                  title:
                      'Dati dopo la cancellazione',
                  subtitle:
                      'Scopri quali dati vengono eliminati o conservati',
                  onTap: () {
                    _openLegalUrl(
                      context,
                      _accountDeletionInfoUrl,
                    );
                  },
                ),
              ],
            ),
            const SizedBox(
              height: 27,
            ),
            const _SectionTitle(
              'Sessione',
            ),
            const SizedBox(
              height: 10,
            ),
            _SettingsGroup(
              children: [
                _SettingsTile(
                  icon: Icons
                      .logout_rounded,
                  title:
                      'Esci da Remind',
                  subtitle:
                      'Disconnetti questo account dal dispositivo',
                  onTap: () {
                    _logout(
                      context,
                    );
                  },
                ),
                const _GroupDivider(),
                _SettingsTile(
                  icon: Icons
                      .delete_outline_rounded,
                  title:
                      'Elimina account',
                  subtitle:
                      'Rimuovi definitivamente il tuo accesso a Remind',
                  destructive:
                      true,
                  onTap: () {
                    _deleteAccount(
                      context,
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _logout(
    BuildContext context,
  ) async {
    final confirmed =
        await showDialog<bool>(
      context: context,
      builder: (
        dialogContext,
      ) {
        return AlertDialog(
          backgroundColor:
              _surfaceColor(
            context,
          ),
          title: const Text(
            'Uscire da Remind?',
            style: TextStyle(
              fontWeight:
                  FontWeight
                      .w800,
            ),
          ),
          content: Text(
            'Dovrai effettuare nuovamente l’accesso per utilizzare Remind.',
            style: TextStyle(
              height: 1.45,
              color:
                  _secondaryTextColor(
                context,
              ),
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
                  FilledButton
                      .styleFrom(
                backgroundColor:
                    AppColors
                        .buttonPurple,
                foregroundColor:
                    Colors.white,
              ),
              child: const Text(
                'Esci',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true ||
        !context.mounted) {
      return;
    }

    await PushNotificationService
        .instance
        .disableCurrentDevice();

    await Supabase
        .instance
        .client
        .auth
        .signOut();

    if (!context.mounted) {
      return;
    }

    Navigator.of(
      context,
    ).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) =>
            const WelcomeScreen(),
      ),
      (_) => false,
    );
  }

  Future<void> _deleteAccount(
    BuildContext context,
  ) async {
    final confirmed =
        await showDialog<bool>(
      context: context,
      builder: (
        dialogContext,
      ) {
        return AlertDialog(
          backgroundColor:
              _surfaceColor(
            context,
          ),
          title: const Text(
            'Eliminare il tuo account?',
            style: TextStyle(
              fontWeight:
                  FontWeight
                      .w800,
            ),
          ),
          content: Text(
            'L’accesso a Remind verrà eliminato definitivamente. '
            'Questa operazione non può essere annullata.',
            style: TextStyle(
              height: 1.45,
              color:
                  _secondaryTextColor(
                context,
              ),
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
                  FilledButton
                      .styleFrom(
                backgroundColor:
                    const Color(
                  0xFF8D4C55,
                ),
                foregroundColor:
                    Colors.white,
              ),
              child: const Text(
                'Continua',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true ||
        !context.mounted) {
      return;
    }

    final secondConfirmation =
        await showDialog<bool>(
      context: context,
      builder: (
        dialogContext,
      ) {
        return AlertDialog(
          backgroundColor:
              _surfaceColor(
            context,
          ),
          title: const Text(
            'Conferma eliminazione',
            style: TextStyle(
              fontWeight:
                  FontWeight
                      .w800,
            ),
          ),
          content: Text(
            'Sei sicuro di voler eliminare definitivamente il tuo account Remind?',
            style: TextStyle(
              height: 1.45,
              color:
                  _secondaryTextColor(
                context,
              ),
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
                'No, torna indietro',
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
                  FilledButton
                      .styleFrom(
                backgroundColor:
                    const Color(
                  0xFF8D4C55,
                ),
                foregroundColor:
                    Colors.white,
              ),
              child: const Text(
                'Elimina account',
              ),
            ),
          ],
        );
      },
    );

    if (secondConfirmation !=
            true ||
        !context.mounted) {
      return;
    }

    showDialog<void>(
      context: context,
      barrierDismissible:
          false,
      builder: (_) {
        return const Center(
          child:
              CircularProgressIndicator(),
        );
      },
    );

    try {
      final response =
          await Supabase
              .instance
              .client
              .functions
              .invoke(
        'delete-my-account',
      );

      if (!context.mounted) {
        return;
      }

      Navigator.of(
        context,
        rootNavigator: true,
      ).pop();

      if (response.status <
              200 ||
          response.status >=
              300) {
        throw Exception(
          'Eliminazione non riuscita.',
        );
      }

      final data =
          response.data;

      if (data is Map &&
          data['ok'] != true) {
        throw Exception(
          data['error']
                  ?.toString() ??
              'Eliminazione non riuscita.',
        );
      }

      await Supabase
          .instance
          .client
          .auth
          .signOut();

      if (!context.mounted) {
        return;
      }

      Navigator.of(
        context,
      ).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) =>
              const WelcomeScreen(),
        ),
        (_) => false,
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }

      if (Navigator.of(
        context,
        rootNavigator: true,
      ).canPop()) {
        Navigator.of(
          context,
          rootNavigator: true,
        ).pop();
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content: Text(
            error
                .toString()
                .replaceFirst(
                  'Exception: ',
                  '',
                ),
          ),
        ),
      );
    }
  }
}

class ChangePasswordScreen
    extends StatefulWidget {
  const ChangePasswordScreen({
    super.key,
  });

  @override
  State<ChangePasswordScreen>
      createState() =>
          _ChangePasswordScreenState();
}

class _ChangePasswordScreenState
    extends State<
        ChangePasswordScreen> {
  final _passwordController =
      TextEditingController();

  final _confirmController =
      TextEditingController();

  bool _saving = false;
  bool _hidePassword = true;

  @override
  void dispose() {
    _passwordController
        .dispose();

    _confirmController
        .dispose();

    super.dispose();
  }

  Future<void> _save() async {
    final password =
        _passwordController
            .text;

    final confirmation =
        _confirmController
            .text;

    if (password.length <
        6) {
      _showMessage(
        'La password deve contenere almeno 6 caratteri.',
      );

      return;
    }

    if (password !=
        confirmation) {
      _showMessage(
        'Le password non coincidono.',
      );

      return;
    }

    setState(() {
      _saving = true;
    });

    try {
      await Supabase
          .instance
          .client
          .auth
          .updateUser(
        UserAttributes(
          password:
              password,
        ),
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        const SnackBar(
          content: Text(
            'Password aggiornata.',
          ),
        ),
      );

      Navigator.of(
        context,
      ).pop();
    } catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(
        error
            .toString()
            .replaceFirst(
              'Exception: ',
              '',
            ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving =
              false;
        });
      }
    }
  }

  void _showMessage(
    String message,
  ) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(
      SnackBar(
        content:
            Text(message),
      ),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      backgroundColor:
          _pageBackground(
        context,
      ),
      appBar: AppBar(
        backgroundColor:
            AppColors.purple,
        foregroundColor:
            Colors.white,
        title: const Text(
          'Cambia password',
          style: TextStyle(
            fontWeight:
                FontWeight
                    .w800,
          ),
        ),
      ),
      body: ListView(
        padding:
            const EdgeInsets
                .all(
          22,
        ),
        children: [
          Text(
            'Scegli una nuova password per il tuo account Remind.',
            style: TextStyle(
              height: 1.45,
              color:
                  _secondaryTextColor(
                context,
              ),
            ),
          ),
          const SizedBox(
            height: 24,
          ),
          TextField(
            controller:
                _passwordController,
            obscureText:
                _hidePassword,
            decoration:
                _inputDecoration(
              context,
              'Nuova password',
              suffixIcon:
                  IconButton(
                onPressed:
                    () {
                  setState(
                    () {
                      _hidePassword =
                          !_hidePassword;
                    },
                  );
                },
                icon: Icon(
                  _hidePassword
                      ? Icons
                          .visibility_outlined
                      : Icons
                          .visibility_off_outlined,
                ),
              ),
            ),
          ),
          const SizedBox(
            height: 14,
          ),
          TextField(
            controller:
                _confirmController,
            obscureText:
                _hidePassword,
            decoration:
                _inputDecoration(
              context,
              'Conferma password',
            ),
          ),
          const SizedBox(
            height: 24,
          ),
          SizedBox(
            height: 52,
            child:
                FilledButton(
              onPressed:
                  _saving
                      ? null
                      : _save,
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
                    16,
                  ),
                ),
              ),
              child: _saving
                  ? const SizedBox(
                      width:
                          20,
                      height:
                          20,
                      child:
                          CircularProgressIndicator(
                        strokeWidth:
                            2,
                        color:
                            Colors.white,
                      ),
                    )
                  : const Text(
                      'Aggiorna password',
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
    );
  }
}

class DataUsageScreen
    extends StatelessWidget {
  const DataUsageScreen({
    super.key,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      backgroundColor:
          _pageBackground(
        context,
      ),
      appBar: AppBar(
        backgroundColor:
            AppColors.purple,
        foregroundColor:
            Colors.white,
        title: const Text(
          'I tuoi dati in Remind',
          style: TextStyle(
            fontWeight:
                FontWeight
                    .w800,
          ),
        ),
      ),
      body: ListView(
        physics:
            const BouncingScrollPhysics(),
        padding:
            const EdgeInsets
                .fromLTRB(
          22,
          24,
          22,
          38,
        ),
        children: [
          Text(
            'Remind utilizza soltanto le informazioni necessarie '
            'per offrire le funzioni dell’app e gestire gli incarichi '
            'della congregazione.',
            style: TextStyle(
              fontSize: 15,
              height: 1.55,
              color:
                  _secondaryTextColor(
                context,
              ),
            ),
          ),
          const SizedBox(
            height: 24,
          ),
          _DataInfoCard(
            icon: Icons
                .person_outline_rounded,
            title:
                'Profilo personale',
            text:
                'Nome, cognome, account e congregazione servono '
                'per associare correttamente il tuo profilo agli incarichi.',
          ),
          const SizedBox(
            height: 12,
          ),
          _DataInfoCard(
            icon: Icons
                .assignment_outlined,
            title:
                'Incarichi',
            text:
                'Remind utilizza le assegnazioni provenienti dalla '
                'congregazione per mostrarti gli incarichi che ti riguardano.',
          ),
          const SizedBox(
            height: 12,
          ),
          _DataInfoCard(
            icon: Icons
                .event_busy_outlined,
            title:
                'Disponibilità',
            text:
                'Le date in cui non sei disponibile e le risposte agli '
                'incarichi vengono usate per facilitare l’organizzazione.',
          ),
          const SizedBox(
            height: 12,
          ),
          _DataInfoCard(
            icon: Icons
                .calendar_month_outlined,
            title:
                'Impegni personali',
            text:
                'Gli impegni personali che aggiungi al calendario sono '
                'associati soltanto al tuo account.',
          ),
          const SizedBox(
            height: 12,
          ),
          _DataInfoCard(
            icon: Icons
                .admin_panel_settings_outlined,
            title:
                'Gestione della congregazione',
            text:
                'Gli utenti autorizzati possono utilizzare le informazioni '
                'necessarie per amministrare incarichi, disponibilità e utenti.',
          ),
          const SizedBox(
            height: 12,
          ),
          _DataInfoCard(
            icon: Icons
                .bug_report_outlined,
            title:
                'Segnalazioni',
            text:
                'Se segnali un malfunzionamento, Remind conserva il testo '
                'della segnalazione per permettere ai responsabili di esaminarla.',
          ),
        ],
      ),
    );
  }
}

class _SectionTitle
    extends StatelessWidget {
  final String text;

  const _SectionTitle(
    this.text,
  );

  @override
  Widget build(
    BuildContext context,
  ) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 18,
        fontWeight:
            FontWeight.w800,
        letterSpacing:
            -0.2,
      ),
    );
  }
}

class _SettingsCard
    extends StatelessWidget {
  final Widget child;

  const _SettingsCard({
    required this.child,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      width:
          double.infinity,
      padding:
          const EdgeInsets
              .all(
        15,
      ),
      decoration:
          BoxDecoration(
        color:
            _surfaceColor(
          context,
        ),
        borderRadius:
            BorderRadius
                .circular(
          20,
        ),
        border:
            Border.all(
          color:
              _borderColor(
            context,
          ),
        ),
      ),
      child: child,
    );
  }
}

class _SettingsGroup
    extends StatelessWidget {
  final List<Widget>
      children;

  const _SettingsGroup({
    required this.children,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Material(
      color:
          _surfaceColor(
        context,
      ),
      borderRadius:
          BorderRadius
              .circular(
        20,
      ),
      clipBehavior:
          Clip.antiAlias,
      child: Container(
        decoration:
            BoxDecoration(
          borderRadius:
              BorderRadius
                  .circular(
            20,
          ),
          border:
              Border.all(
            color:
                _borderColor(
              context,
            ),
          ),
        ),
        child: Column(
          children:
              children,
        ),
      ),
    );
  }
}

class _SettingsTile
    extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool destructive;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final foregroundColor =
        destructive
            ? _dangerTextColor(
                context,
              )
            : _accentColor(
                context,
              );

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding:
            const EdgeInsets
                .fromLTRB(
          15,
          15,
          13,
          15,
        ),
        child: Row(
          children: [
            Container(
              width: 39,
              height: 39,
              decoration:
                  BoxDecoration(
                color: destructive
                    ? _dangerSurfaceColor(
                        context,
                      )
                    : _surfaceAltColor(
                        context,
                      ),
                borderRadius:
                    BorderRadius
                        .circular(
                  13,
                ),
              ),
              child: Icon(
                icon,
                size: 20,
                color:
                    foregroundColor,
              ),
            ),
            const SizedBox(
              width: 13,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                children: [
                  Text(
                    title,
                    style:
                        TextStyle(
                      fontSize:
                          15,
                      fontWeight:
                          FontWeight
                              .w700,
                      color: destructive
                          ? foregroundColor
                          : null,
                    ),
                  ),
                  const SizedBox(
                    height: 3,
                  ),
                  Text(
                    subtitle,
                    style:
                        TextStyle(
                      fontSize:
                          12,
                      height:
                          1.3,
                      color:
                          _secondaryTextColor(
                        context,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(
              width: 8,
            ),
            Icon(
              Icons
                  .chevron_right_rounded,
              color: destructive
                  ? foregroundColor
                  : _secondaryTextColor(
                      context,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupDivider
    extends StatelessWidget {
  const _GroupDivider();

  @override
  Widget build(
    BuildContext context,
  ) {
    return Padding(
      padding:
          const EdgeInsets
              .only(
        left: 67,
      ),
      child: Divider(
        height: 1,
        thickness: 1,
        color:
            _dividerColor(
          context,
        ),
      ),
    );
  }
}

class _ThemeChoice
    extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeChoice({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final borderRadius =
        BorderRadius.circular(
      14,
    );

    final accent =
        _accentColor(
      context,
    );

    return Material(
      color: selected
          ? AppColors
              .buttonPurple
              .withValues(
              alpha:
                  _isDarkTheme(
                context,
              )
                      ? 0.20
                      : 0.12,
            )
          : _surfaceAltColor(
              context,
            ),
      borderRadius:
          borderRadius,
      clipBehavior:
          Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius:
            borderRadius,
        child: Container(
          height: 70,
          padding:
              const EdgeInsets
                  .symmetric(
            horizontal: 6,
          ),
          decoration:
              BoxDecoration(
            borderRadius:
                borderRadius,
            border:
                Border.all(
              color: selected
                  ? accent
                      .withValues(
                      alpha:
                          0.42,
                    )
                  : _borderColor(
                      context,
                      darkAlpha:
                          0.05,
                    ),
            ),
          ),
          child: Column(
            mainAxisAlignment:
                MainAxisAlignment
                    .center,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected
                    ? accent
                    : _secondaryTextColor(
                        context,
                      ),
              ),
              const SizedBox(
                height: 6,
              ),
              Text(
                label,
                maxLines: 1,
                style:
                    TextStyle(
                  fontSize:
                      12,
                  fontWeight:
                      selected
                          ? FontWeight
                              .w700
                          : FontWeight
                              .w600,
                  color: selected
                      ? accent
                      : _secondaryTextColor(
                          context,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DataInfoCard
    extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;

  const _DataInfoCard({
    required this.icon,
    required this.title,
    required this.text,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      width:
          double.infinity,
      padding:
          const EdgeInsets
              .all(
        16,
      ),
      decoration:
          BoxDecoration(
        color:
            _surfaceColor(
          context,
        ),
        borderRadius:
            BorderRadius
                .circular(
          18,
        ),
        border:
            Border.all(
          color:
              _borderColor(
            context,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment
                .start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration:
                BoxDecoration(
              color:
                  _surfaceAltColor(
                context,
              ),
              borderRadius:
                  BorderRadius
                      .circular(
                13,
              ),
            ),
            child: Icon(
              icon,
              size: 20,
              color:
                  _accentColor(
                context,
              ),
            ),
          ),
          const SizedBox(
            width: 13,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
              children: [
                Text(
                  title,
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
                  height: 5,
                ),
                Text(
                  text,
                  style:
                      TextStyle(
                    fontSize:
                        13,
                    height:
                        1.45,
                    color:
                        _secondaryTextColor(
                      context,
                    ),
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

InputDecoration _inputDecoration(
  BuildContext context,
  String label, {
  Widget? suffixIcon,
}) {
  final border =
      OutlineInputBorder(
    borderRadius:
        BorderRadius.circular(
      16,
    ),
    borderSide:
        BorderSide(
      color:
          _borderColor(
        context,
      ),
    ),
  );

  return InputDecoration(
    labelText: label,
    suffixIcon:
        suffixIcon,
    filled: true,
    fillColor:
        _surfaceColor(
      context,
    ),
    labelStyle:
        TextStyle(
      color:
          _secondaryTextColor(
        context,
      ),
    ),
    border: border,
    enabledBorder:
        border,
    focusedBorder:
        OutlineInputBorder(
      borderRadius:
          BorderRadius
              .circular(
        16,
      ),
      borderSide:
          BorderSide(
        color:
            _accentColor(
          context,
        ),
      ),
    ),
  );
}