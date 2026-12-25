import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/account_approval_notice_service.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../widgets/common.dart';
import 'auth_screens.dart';
import 'tutorial_screen.dart';

class PendingApprovalScreen extends StatefulWidget {
  const PendingApprovalScreen({super.key});

  @override
  State<PendingApprovalScreen> createState() => _PendingApprovalScreenState();
}

class _PendingApprovalScreenState extends State<PendingApprovalScreen>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _checking = false;
  bool _navigating = false;
  String? _error;
  String _status = 'pending';
  String? _rejectionReason;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 45), (_) => _checkStatus());
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkStatus());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  /// Chi controlla di persona riceve sempre una risposta, anche quando non
  /// è cambiato niente.
  Future<void> _checkNow() async {
    final status = await _checkStatus();
    final message = switch (status) {
      'pending' => 'Il responsabile non ha ancora approvato il tuo account.',
      'rejected' => 'La richiesta risulta ancora rifiutata.',
      _ => null,
    };
    if (!mounted || message == null) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String?>? _running;

  /// Lo stato detto dal server, o null se non ha risposto (o se si sta già
  /// entrando). Un controllo già partito vale anche per chi lo chiede ora.
  Future<String?> _checkStatus() =>
      _running ??= _readStatus().whenComplete(() => _running = null);

  Future<String?> _readStatus() async {
    if (_navigating || _leaving || !mounted) return null;
    setState(() {
      _checking = true;
      _error = null;
    });

    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) {
        if (!mounted) return null;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const WelcomeScreen()),
          (_) => false,
        );
        return null;
      }

      final result = await client.rpc('remind_my_link_status_v2');
      if (!mounted || _leaving) return null;
      final map = result is Map
          ? Map<String, dynamic>.from(result)
          : <String, dynamic>{};
      final status = map['status']?.toString() ?? 'none';

      if (status == 'approved') {
        _navigating = true;
        final loaded = await AppScope.of(context).loadCurrentUserData();
        if (!mounted) return null;
        if (!loaded) {
          _navigating = false;
          throw Exception(
            'L’account è approvato, ma non è stato possibile caricare i dati. Riprova.',
          );
        }
        // La conferma rimane disponibile anche se non sono consentite le push.
        try {
          final shown = await showAccountApprovalNotice(context);
          if (!shown && mounted) {
            await showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: const Text('Account approvato'),
                content: const Text(
                  'Il responsabile ha approvato il tuo account. Ora puoi accedere a Remind.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Continua'),
                  ),
                ],
              ),
            );
          }
        } catch (_) {
          // Un avviso temporaneamente indisponibile non deve impedire l'accesso.
        }
        if (!mounted) return null;
        final next = await screenAfterLogin(AppScope.of(context));
        if (!mounted) return null;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => next),
          (_) => false,
        );
        return null;
      }

      setState(() {
        _status = status;
        final reason = map['rejection_reason']?.toString().trim();
        _rejectionReason =
            status == 'rejected' && reason != null && reason.isNotEmpty
            ? reason
            : null;
      });
      return status;
    } catch (error) {
      if (!mounted || _leaving) return null;
      setState(
        () => _error = friendlyErrorMessage(
          error,
          fallback: 'Non è stato possibile controllare lo stato. Riprova.',
        ),
      );
      return null;
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  bool _leaving = false;

  Future<void> _logout() async {
    // Un controllo in corso non trattiene chi vuole uscire.
    if (_navigating || _leaving) return;
    setState(() => _leaving = true);
    try {
      await signOutOfRemind();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (_) => false,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _leaving = false;
        _error = friendlyErrorMessage(
          error,
          fallback: 'Disconnessione non riuscita. Riprova.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRejected = _status == 'rejected';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.textSecondary : const Color(0xFF625B68);
    return HeaderPage(
      title: 'Verifica account',
      showBack: false,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _checkNow,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 60, 24, 32),
            children: [
              Center(
                child: CircleAvatar(
                  radius: 43,
                  backgroundColor: AppColors.purple.withValues(alpha: 0.12),
                  child: Icon(
                    isRejected
                        ? Icons.info_outline_rounded
                        : Icons.hourglass_top_rounded,
                    size: 39,
                    color: isDark ? AppColors.lightPurple : AppColors.purple,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                isRejected ? 'Richiesta rifiutata' : 'Registrazione in attesa',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isRejected
                    ? 'La richiesta non è stata approvata. Contatta il responsabile della congregazione per verificare i dati.'
                    : 'Il tuo account è stato creato. Il responsabile dovrà verificare il nominativo e collegarti all’elenco della congregazione. Non devi registrarti di nuovo.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.5, color: muted),
              ),
              if (isRejected && _rejectionReason != null) ...[
                const SizedBox(height: 18),
                Text(
                  'Motivazione: $_rejectionReason',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, height: 1.4, color: muted),
                ),
              ],
              const SizedBox(height: 28),
              if (_error != null) ...[
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: destructiveColorOf(context),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              FilledButton.icon(
                onPressed: _checking ? null : _checkNow,
                icon: _checking
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded),
                label: Text(
                  isRejected ? 'Aggiorna stato' : 'Controlla approvazione',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.buttonPurple,
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Il controllo viene effettuato anche automaticamente quando apri l’app.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: muted),
              ),
              const SizedBox(height: 18),
              TextButton(
                onPressed: _leaving ? null : _logout,
                child: Text(
                  _leaving ? 'Uscita in corso…' : 'Esci dall’account',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
