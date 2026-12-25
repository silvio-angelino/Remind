import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../widgets/common.dart';
import 'auth_screens.dart';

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

const String _privacyPolicyUrl =
    'https://remindappinfo-cmd.github.io/remind-legal/';

const String _accountDeletionInfoUrl =
    'https://remindappinfo-cmd.github.io/remind-legal/elimina-account.html';

Future<void> _openLegalUrl(BuildContext context, String url) async {
  try {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );

    if (opened || !context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Non è stato possibile aprire la pagina.')),
    );
  } catch (_) {
    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Non è stato possibile aprire la pagina.')),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBackground(context),
      body: HeaderSafeArea(
        child: HeaderScrollView(
          header: PageHeader(
            title: 'Impostazioni',
            onBack: () => Navigator.of(context).pop(),
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 38),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GroupedSection(
                  title: 'Privacy e sicurezza',
                  dividerIndent: GroupedRow.iconIndent,
                  children: [
                    GroupedRow(
                      icon: Icons.lock_reset_rounded,
                      title: 'Cambia password',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ChangePasswordScreen(),
                          ),
                        );
                      },
                    ),
                    GroupedRow(
                      icon: Icons.privacy_tip_outlined,
                      title: 'Informativa sulla privacy',
                      onTap: () {
                        _openLegalUrl(context, _privacyPolicyUrl);
                      },
                    ),
                    GroupedRow(
                      icon: Icons.manage_accounts_outlined,
                      title: 'Dati dopo la cancellazione',
                      onTap: () {
                        _openLegalUrl(context, _accountDeletionInfoUrl);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                GroupedSection(
                  title: 'Sessione',
                  dividerIndent: GroupedRow.iconIndent,
                  children: [
                    GroupedRow(
                      icon: Icons.logout_rounded,
                      title: 'Esci da Remind',
                      showChevron: false,
                      onTap: () {
                        _logout(context);
                      },
                    ),
                    GroupedRow(
                      icon: Icons.delete_outline_rounded,
                      title: 'Elimina account',
                      destructive: true,
                      showChevron: false,
                      onTap: () {
                        _deleteAccount(context);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _surfaceColor(context),
          title: const Text(
            'Uscire da Remind?',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(
            'Dovrai effettuare nuovamente l’accesso per utilizzare Remind.',
            style: TextStyle(height: 1.45, color: _secondaryTextColor(context)),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.buttonPurple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Esci'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) {
      return;
    }
    // L'uscita può richiedere qualche secondo: intanto si vede che
    // Remind sta lavorando, e si arriva comunque alla schermata iniziale.
    final navigator = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    final progress = _showProgress(context);

    try {
      await signOutOfRemind();
    } catch (error) {
      // Proprio la rotella, anche se intanto si è aperto altro sopra.
      navigator.removeRoute(progress);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Uscita non riuscita. Riprova.',
            ),
          ),
        ),
      );
      return;
    }

    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (_) => false,
    );
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _surfaceColor(context),
          title: const Text(
            'Eliminare il tuo account?',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(
            'L’accesso a Remind verrà eliminato definitivamente. '
            'Questa operazione non può essere annullata.',
            style: TextStyle(height: 1.45, color: _secondaryTextColor(context)),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: FilledButton.styleFrom(
                backgroundColor: kDestructiveButtonColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Continua'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    final secondConfirmation = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _surfaceColor(context),
          title: const Text(
            'Conferma eliminazione',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(
            'Sei sicuro di voler eliminare definitivamente il tuo account Remind?',
            style: TextStyle(height: 1.45, color: _secondaryTextColor(context)),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('No, torna indietro'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: FilledButton.styleFrom(
                backgroundColor: kDestructiveButtonColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Elimina account'),
            ),
          ],
        );
      },
    );

    if (secondConfirmation != true || !context.mounted) {
      return;
    }

    final navigator = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    final progress = _showProgress(context);

    try {
      final response = await Supabase.instance.client.functions
          .invoke('delete-my-account')
          .timeout(const Duration(seconds: 40));

      final data = response.data;
      if (data is Map && data['ok'] != true) {
        throw Exception(
          data['error']?.toString() ??
              'Non è stato possibile eliminare l’account. Riprova.',
        );
      }
    } catch (error) {
      // Proprio la rotella, anche se intanto si è aperto altro sopra.
      navigator.removeRoute(progress);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Non è stato possibile eliminare l’account. Riprova.',
            ),
          ),
        ),
      );
      return;
    }

    // L'account non c'è più: si esce in ogni caso.
    try {
      await signOutOfRemind();
    } catch (_) {
      // La sessione di un account eliminato non serve più a nulla.
    }

    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (_) => false,
    );
  }

  /// La rotella mentre il server risponde: non si chiude toccando fuori né
  /// con il tasto Indietro.
  Route<void> _showProgress(BuildContext context) {
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator(color: Colors.white)),
      ),
    );
    Navigator.of(context, rootNavigator: true).push(route);
    return route;
  }
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _passwordController = TextEditingController();

  final _confirmController = TextEditingController();

  bool _saving = false;
  bool _hidePassword = true;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();

    _confirmController.dispose();

    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final password = _passwordController.text;

    final String? problem;
    if (password.length < 6) {
      problem = 'La password deve contenere almeno 6 caratteri.';
    } else if (password != _confirmController.text) {
      problem = 'Le password non coincidono.';
    } else {
      problem = null;
    }

    setState(() {
      _error = problem;
      _saving = problem == null;
    });
    if (problem != null) {
      return;
    }
    closeKeyboard();

    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: password),
      );
      if (!mounted) {
        return;
      }
      // Il telefono può proporre di aggiornare la password salvata.
      TextInput.finishAutofillContext();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Password aggiornata.')));
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _error = newPasswordErrorMessage(error);
      });
    }
  }

  void _clearError(String _) {
    if (_error != null) {
      setState(() {
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBackground(context),

      body: HeaderSafeArea(
        child: HeaderScrollView(
          header: PageHeader(
            title: 'Cambia password',
            onBack: () => Navigator.of(context).pop(),
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 38),
            child: AutofillGroup(
              onDisposeAction: AutofillContextAction.cancel,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Scegli una nuova password per il tuo account Remind: almeno 6 caratteri.',
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      color: _secondaryTextColor(context),
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _passwordController,
                    enabled: !_saving,
                    obscureText: _hidePassword,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.next,
                    onChanged: _clearError,
                    decoration: _inputDecoration(
                      context,
                      'Nuova password',
                      suffixIcon: IconButton(
                        tooltip: _hidePassword
                            ? 'Mostra password'
                            : 'Nascondi password',
                        onPressed: () {
                          setState(() {
                            _hidePassword = !_hidePassword;
                          });
                        },
                        icon: Icon(
                          _hidePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _confirmController,
                    enabled: !_saving,
                    obscureText: _hidePassword,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.done,
                    onChanged: _clearError,
                    onSubmitted: (_) => _save(),
                    decoration: _inputDecoration(context, 'Conferma password'),
                  ),
                  if (_error case final String error) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        error,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: destructiveColorOf(context),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  PrimaryButton(
                    text: 'Aggiorna password',
                    loading: _saving,
                    onPressed: _save,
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

class DataUsageScreen extends StatelessWidget {
  const DataUsageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBackground(context),

      body: HeaderSafeArea(
        child: HeaderScrollView(
          header: PageHeader(
            title: 'I tuoi dati in Remind',
            onBack: () => Navigator.of(context).pop(),
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 38),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Remind utilizza soltanto le informazioni necessarie '
                  'per offrire le funzioni dell’app e gestire gli incarichi '
                  'della congregazione.',
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.55,
                    color: _secondaryTextColor(context),
                  ),
                ),
                const SizedBox(height: 24),
                _DataInfoCard(
                  icon: Icons.person_outline_rounded,
                  title: 'Profilo personale',
                  text:
                      'Nome, cognome, account e congregazione servono '
                      'per associare correttamente il tuo profilo agli incarichi.',
                ),
                const SizedBox(height: 24),
                _DataInfoCard(
                  icon: Icons.assignment_outlined,
                  title: 'Incarichi',
                  text:
                      'Remind utilizza le assegnazioni provenienti dalla '
                      'congregazione per mostrarti gli incarichi che ti riguardano.',
                ),
                const SizedBox(height: 24),
                _DataInfoCard(
                  icon: Icons.event_busy_outlined,
                  title: 'Disponibilità',
                  text:
                      'Le date in cui non sei disponibile e le risposte agli '
                      'incarichi vengono usate per facilitare l’organizzazione.',
                ),
                const SizedBox(height: 24),
                _DataInfoCard(
                  icon: Icons.calendar_today_outlined,
                  title: 'Impegni personali',
                  text:
                      'Gli impegni personali che aggiungi al calendario sono '
                      'associati soltanto al tuo account.',
                ),
                const SizedBox(height: 24),
                _DataInfoCard(
                  icon: Icons.admin_panel_settings_outlined,
                  title: 'Gestione della congregazione',
                  text:
                      'Gli utenti autorizzati possono utilizzare le informazioni '
                      'necessarie per amministrare incarichi, disponibilità e utenti.',
                ),
                const SizedBox(height: 24),
                _DataInfoCard(
                  icon: Icons.bug_report_outlined,
                  title: 'Segnalazioni',
                  text:
                      'Se segnali un problema, Remind conserva il testo '
                      'della segnalazione per permettere ai responsabili di esaminarla.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DataInfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;

  const _DataInfoCard({
    required this.icon,
    required this.title,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 28,
          child: Icon(icon, size: 22, color: _accentColor(context)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                text,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.45,
                  color: _secondaryTextColor(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

InputDecoration _inputDecoration(
  BuildContext context,
  String label, {
  Widget? suffixIcon,
}) {
  OutlineInputBorder outline(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: width),
  );

  return InputDecoration(
    hintText: label,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: _surfaceColor(context),
    hintStyle: TextStyle(color: _secondaryTextColor(context)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    border: outline(Colors.transparent, 0),
    enabledBorder: outline(Colors.transparent, 0),
    focusedBorder: outline(_accentColor(context), 1.5),
  );
}
