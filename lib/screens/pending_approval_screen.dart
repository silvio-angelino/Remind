import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/account_approval_notice_service.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import 'auth_screens.dart';
import 'shell_screen.dart';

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

  Future<void> _checkStatus() async {
    if (_checking || _navigating || !mounted) return;
    setState(() {
      _checking = true;
      _error = null;
    });

    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) {
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const WelcomeScreen()),
          (_) => false,
        );
        return;
      }

      final result = await client.rpc('remind_my_link_status_v2');
      if (!mounted) return;
      final map = result is Map ? Map<String, dynamic>.from(result) :
          <String, dynamic>{};
      final status = map['status']?.toString() ?? 'none';

      if (status == 'approved') {
        _navigating = true;
        final loaded = await AppScope.of(context).loadCurrentUserData();
        if (!mounted) return;
        if (!loaded) {
          _navigating = false;
          throw StateError('L’account è approvato, ma non è stato possibile caricare i dati. Riprova.');
        }
        // La conferma rimane disponibile anche se non sono consentite le push.
        try {
          final shown = await showAccountApprovalNotice(context);
          if (!shown && mounted) {
            await showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: const Text('Account approvato'),
                content: const Text('Il responsabile ha approvato il tuo account. Ora puoi accedere a Remind.'),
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
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const ShellScreen()),
          (_) => false,
        );
        return;
      }

      setState(() {
        _status = status;
        final reason = map['rejection_reason']?.toString().trim();
        _rejectionReason = status == 'rejected' && reason != null && reason.isNotEmpty
            ? reason
            : null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _logout() async {
    if (_checking) return;
    try {
      await Supabase.instance.client.auth.signOut();
      if (!mounted) return;
      AppScope.of(context).clearRemoteData();
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (_) => false,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Disconnessione non riuscita: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRejected = _status == 'rejected';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.textSecondary : const Color(0xFF625B68);
    return Scaffold(
      appBar: AppBar(title: const Text('Verifica account'), automaticallyImplyLeading: false),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _checkStatus,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 60, 24, 32),
            children: [
              Center(
                child: CircleAvatar(
                  radius: 43,
                  backgroundColor: AppColors.purple.withValues(alpha: 0.12),
                  child: Icon(
                    isRejected ? Icons.info_outline_rounded : Icons.hourglass_top_rounded,
                    size: 39,
                    color: isDark ? AppColors.lightPurple : AppColors.purple,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                isRejected ? 'Richiesta rifiutata' : 'Registrazione in attesa',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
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
                Text(_error!, textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.redAccent)),
                const SizedBox(height: 14),
              ],
              FilledButton.icon(
                onPressed: _checking ? null : _checkStatus,
                icon: _checking
                    ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.refresh_rounded),
                label: Text(isRejected ? 'Aggiorna stato' : 'Controlla approvazione'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.buttonPurple,
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
              const SizedBox(height: 16),
              Text('Il controllo viene effettuato anche automaticamente quando apri l’app.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: muted)),
              const SizedBox(height: 18),
              TextButton(onPressed: _logout, child: const Text('Esci dall’account')),
            ],
          ),
        ),
      ),
    );
  }
}
