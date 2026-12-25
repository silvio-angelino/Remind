import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';
import '../utils/date_labels.dart';
import '../widgets/common.dart';
import '../widgets/member_picker.dart';

class AdminPendingLinksScreen extends StatefulWidget {
  final List<Map<String, dynamic>> members;

  const AdminPendingLinksScreen({super.key, required this.members});

  @override
  State<AdminPendingLinksScreen> createState() =>
      _AdminPendingLinksScreenState();
}

class _AdminPendingLinksScreenState extends State<AdminPendingLinksScreen> {
  final SupabaseClient _client = Supabase.instance.client;
  bool _loading = true;
  String? _processingId;
  String? _error;
  List<Map<String, dynamic>> _requests = [];

  /// Richieste rifiutate: se è stato uno sbaglio, si approvano da qui.
  List<Map<String, dynamic>> _rejected = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _client.rpc('remind_admin_pending_links_v2');
      if (!mounted) return;
      setState(() {
        _requests = (rows as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList();
      });
      await _loadRejected();
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = friendlyErrorMessage(
          error,
          fallback: 'Non è stato possibile caricare le registrazioni.',
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadRejected() async {
    try {
      final rows = await _client.rpc('remind_admin_rejected_links_v1');
      if (!mounted) return;
      setState(() {
        _rejected = [
          if (rows is List)
            for (final row in rows.whereType<Map>())
              Map<String, dynamic>.from(row),
        ];
      });
    } catch (_) {
      // Il server non le elenca ancora: restano le richieste in attesa.
    }
  }

  Future<void> _approve(Map<String, dynamic> request) async {
    if (_processingId != null) return;
    final selectedMember = await pickMember(
      context,
      title: 'Chi è questa persona?',
      members: widget.members,
    );
    final memberId = selectedMember?['id']?.toString() ?? '';
    if (!mounted || selectedMember == null || memberId.isEmpty) return;
    final requestedName =
        '${request['requested_first_name'] ?? ''} ${request['requested_last_name'] ?? ''}'
            .trim();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Conferma identità'),
        content: Text(
          'Collegare l’account di $requestedName (${request['email'] ?? ''}) a ${memberFullName(selectedMember)}?\n\n'
          'Prima di confermare, accertati di persona che sia proprio lei.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Approva account'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final requestId = request['request_id']?.toString();
    if (requestId == null || requestId.isEmpty) return;
    setState(() => _processingId = requestId);
    try {
      await _client.rpc(
        'remind_admin_approve_link_v2',
        params: {'p_request_id': requestId, 'p_member_id': memberId},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account approvato. Alla prossima apertura vedrà i suoi incarichi.',
          ),
        ),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Approvazione non riuscita. Riprova.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _processingId = null);
    }
  }

  Future<void> _reject(Map<String, dynamic> request) async {
    if (_processingId != null) return;

    final requestId = request['request_id']?.toString();
    if (requestId == null || requestId.isEmpty) return;

    final name =
        '${request['requested_first_name'] ?? ''} ${request['requested_last_name'] ?? ''}'
            .trim();
    final email = request['email']?.toString() ?? '';
    final reasonController = TextEditingController();

    bool? confirmed;
    String reason = '';
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Rifiuta richiesta'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vuoi rifiutare la richiesta di $name'
                  '${email.isNotEmpty ? ' ($email)' : ''}?',
                ),
                const SizedBox(height: 12),
                const Text(
                  'La richiesta sarà chiusa e non comparirà più tra '
                  'quelle in attesa. L’account non verrà eliminato '
                  'e non avrà accesso agli incarichi.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: reasonController,
                  maxLength: 300,
                  maxLines: 3,
                  minLines: 1,
                  decoration: const InputDecoration(
                    labelText: 'Motivazione (facoltativa)',
                    hintText: 'Es. Nominativo da verificare',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: kDestructiveButtonColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Conferma rifiuto'),
            ),
          ],
        ),
      );
      reason = reasonController.text.trim();
    } finally {
      reasonController.dispose();
    }

    if (!mounted || confirmed != true) return;
    setState(() => _processingId = requestId);

    try {
      await _client.rpc(
        'remind_admin_reject_link_v2',
        params: {
          'p_request_id': requestId,
          'p_reason': reason.isEmpty ? null : reason,
        },
      );
      if (!mounted) return;

      // La richiesta sparisce subito dall'elenco locale.
      setState(() {
        _requests.removeWhere(
          (row) => row['request_id']?.toString() == requestId,
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Richiesta rifiutata e rimossa dall’elenco in attesa.'),
        ),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Rifiuto non riuscito. Riprova.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _processingId = null);
    }
  }

  /// "Richiesta il 14 dicembre alle 20:00", "Richiesta l’8 dicembre…".
  static String _requestedOn(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) {
      return '';
    }
    final hh = date.hour.toString().padLeft(2, '0');
    final mm = date.minute.toString().padLeft(2, '0');
    return 'Richiesta ${theDayLabel(date.day)} ${italianMonths[date.month - 1]} alle $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    return HeaderPage(
      title: 'Registrazioni',
      trailing: IconButton(
        onPressed: _loading ? null : _load,
        tooltip: 'Aggiorna',
        icon: const Icon(Icons.refresh_rounded),
      ),

      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading && _requests.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(18),
                children: [
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: TextStyle(color: destructiveColorOf(context)),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_requests.isEmpty) ...[
                    const SizedBox(height: 26),
                    const Text(
                      'Nessuna richiesta in attesa',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Chi si registra con un nome che non è nell’elenco '
                      'compare qui, per essere riconosciuto.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: secondaryTextColorOf(context),
                      ),
                    ),
                  ] else ...[
                    Text(
                      _requests.length == 1
                          ? '1 richiesta da verificare'
                          : '${_requests.length} richieste da verificare',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Scegli dall’elenco chi è la persona e approvala, oppure '
                      'rifiuta la richiesta.',
                      style: TextStyle(
                        height: 1.4,
                        color: secondaryTextColorOf(context),
                      ),
                    ),
                  ],
                  for (final request in _requests) ...[
                    const SizedBox(height: 14),
                    _requestCard(context, request),
                  ],
                  if (_rejected.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    const SectionHeader('Rifiutate'),
                    for (final request in _rejected) ...[
                      const SizedBox(height: 10),
                      _requestCard(context, request, rejected: true),
                    ],
                  ],
                ],
              ),
      ),
    );
  }

  Widget _requestCard(
    BuildContext context,
    Map<String, dynamic> request, {
    bool rejected = false,
  }) {
    return DecoratedBox(
      decoration: cardDecoration(context),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${request['requested_first_name'] ?? ''} ${request['requested_last_name'] ?? ''}'
                  .trim(),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
            ),
            const SizedBox(height: 6),
            Text(
              [
                request['email']?.toString() ?? '',
                _requestedOn(request['requested_at']),
              ].where((part) => part.isNotEmpty).join('\n'),
              style: TextStyle(
                height: 1.4,
                color: secondaryTextColorOf(context),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: _processingId == request['request_id']
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.verified_user_outlined),
                onPressed: _processingId != null
                    ? null
                    : () => _approve(request),
                label: const Text('Identifica e approva'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.buttonPurple,
                ),
              ),
            ),
            if (!rejected) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: _processingId == request['request_id']
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.person_remove_outlined),
                  onPressed: _processingId != null
                      ? null
                      : () => _reject(request),
                  label: const Text('Rifiuta richiesta'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: destructiveColorOf(context),
                    side: BorderSide(color: destructiveColorOf(context)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
