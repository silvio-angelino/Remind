import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';

class AdminPendingLinksScreen extends StatefulWidget {
  final List<Map<String, dynamic>> members;

  const AdminPendingLinksScreen({super.key, required this.members});

  @override
  State<AdminPendingLinksScreen> createState() => _AdminPendingLinksScreenState();
}

class _AdminPendingLinksScreenState extends State<AdminPendingLinksScreen> {
  final SupabaseClient _client = Supabase.instance.client;
  bool _loading = true;
  String? _processingId;
  String? _error;
  List<Map<String, dynamic>> _requests = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _client.rpc('remind_admin_pending_links_v2');
      if (!mounted) return;
      setState(() {
        _requests = (rows as List)
            .map((row) => Map<String, dynamic>.from(row as Map)).toList();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _memberName(Map<String, dynamic> member) {
    final first = member['first_name']?.toString() ?? '';
    final last = member['last_name']?.toString() ?? '';
    return '$first $last'.trim();
  }

  Future<String?> _selectMember() async {
    final members = [...widget.members]..sort((a, b) =>
      _memberName(a).toLowerCase().compareTo(_memberName(b).toLowerCase()));
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        var query = '';
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final filtered = members.where((member) =>
              _memberName(member).toLowerCase().contains(query.toLowerCase().trim())
            ).toList();
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 18, right: 18, top: 8,
                  bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 18,
                ),
                child: SizedBox(
                  height: MediaQuery.sizeOf(sheetContext).height * 0.68,
                  child: Column(
                    children: [
                      const Text('Seleziona la persona corretta',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      TextField(
                        autofocus: true,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search_rounded),
                          hintText: 'Cerca nome o cognome',
                        ),
                        onChanged: (value) => setSheetState(() => query = value),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (_, index) {
                            final member = filtered[index];
                            return ListTile(
                              title: Text(_memberName(member)),
                              subtitle: member['service_group'] == null
                                  ? null : Text('Gruppo ${member['service_group']}'),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => Navigator.pop(
                                sheetContext, member['id']?.toString(),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _approve(Map<String, dynamic> request) async {
    if (_processingId != null) return;
    final memberId = await _selectMember();
    if (!mounted || memberId == null || memberId.isEmpty) return;
    Map<String, dynamic>? member;
    for (final candidate in widget.members) {
      if (candidate['id']?.toString() == memberId) {
        member = candidate;
        break;
      }
    }
    final selectedMember = member;
    if (selectedMember == null) return;
    final requestedName = '${request['requested_first_name'] ?? ''} ${request['requested_last_name'] ?? ''}'.trim();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Conferma identità'),
        content: Text('Collegare l’account di $requestedName (${request['email'] ?? ''}) al componente ${_memberName(selectedMember)}?\n\nVerifica personalmente che sia la stessa persona prima di confermare.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Approva account')),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final requestId = request['request_id']?.toString();
    if (requestId == null || requestId.isEmpty) return;
    setState(() => _processingId = requestId);
    try {
      await _client.rpc('remind_admin_approve_link_v2', params: {
        'p_request_id': requestId,
        'p_member_id': memberId,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account approvato. La conferma sarà visualizzata nell’app dell’utente.')),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Approvazione non riuscita: $error')),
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
                backgroundColor: const Color(0xFFB3261E),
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
        SnackBar(content: Text('Rifiuto non riuscito: $error')),
      );
    } finally {
      if (mounted) setState(() => _processingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Verifica registrazioni'),
        actions: [IconButton(onPressed: _loading ? null : _load,
            tooltip: 'Aggiorna', icon: const Icon(Icons.refresh_rounded))],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading && _requests.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(18),
                children: [
                  Text('${_requests.length} richieste da verificare',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text('Identifica e approva la persona corretta oppure rifiuta le richieste non valide. Le richieste rifiutate non resteranno in sospeso.',
                      style: TextStyle(color: isDark ? AppColors.textSecondary : const Color(0xFF645C68))),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                  ],
                  if (_requests.isEmpty) ...[
                    const SizedBox(height: 32),
                    const Center(child: Text('Nessuna richiesta in attesa.')),
                  ],
                  for (final request in _requests) ...[
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${request['requested_first_name'] ?? ''} ${request['requested_last_name'] ?? ''}'.trim(),
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                            const SizedBox(height: 6),
                            Text(request['email']?.toString() ?? ''),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                icon: _processingId == request['request_id']
                                    ? const SizedBox(width: 16, height: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                    : const Icon(Icons.verified_user_outlined),
                                onPressed: _processingId != null ? null : () => _approve(request),
                                label: const Text('Identifica e approva'),
                                style: FilledButton.styleFrom(backgroundColor: AppColors.buttonPurple),
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                icon: _processingId == request['request_id']
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.person_remove_outlined),
                                onPressed: _processingId != null
                                    ? null
                                    : () => _reject(request),
                                label: const Text('Rifiuta richiesta'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFFB3261E),
                                  side: const BorderSide(
                                    color: Color(0xFFB3261E),
                                  ),
                                ),
                              ),
                            ),
                          ],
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
