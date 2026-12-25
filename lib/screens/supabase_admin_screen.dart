import 'dart:async';

import 'package:flutter/material.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/assignment.dart';
import '../theme/app_colors.dart';
import '../utils/date_labels.dart';
import '../widgets/common.dart';
import '../widgets/member_picker.dart';
import '../widgets/month_calendar.dart';

import 'admin_availability_screen.dart';
import 'admin_health_section.dart';
import 'admin_padlet_sync_screen.dart';
import 'admin_issue_reports_screen.dart';
import 'admin_profile_change_requests_screen.dart';
import 'admin_pending_links_screen.dart';

bool _isDarkTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _pageBackground(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor;

Color _surfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.surface : Colors.white;

Color _iconSurfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFF2D2930) : const Color(0xFFF0EAF3);

Color _secondaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF6E6872);

Color _accentColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;

Color _borderColor(BuildContext context, {double darkAlpha = 0.06}) =>
    _isDarkTheme(context)
    ? Colors.white.withValues(alpha: darkAlpha)
    : Colors.black.withValues(alpha: 0.08);

/// Le pagine dell'area riservata che si aprono toccando un avviso.
enum AdminSection { registrations, answers }

class SupabaseAdminScreen extends StatefulWidget {
  /// Da aprire subito, appena i dati sono pronti.
  final AdminSection? section;

  const SupabaseAdminScreen({super.key, this.section});

  @override
  State<SupabaseAdminScreen> createState() => _SupabaseAdminScreenState();
}

class _SupabaseAdminScreenState extends State<SupabaseAdminScreen> {
  final SupabaseClient _client = Supabase.instance.client;

  bool _loading = true;

  String? _error;

  String? _congregationId;

  String _congregationName = 'Francavilla in Sinni';

  String _role = '';

  List<Map<String, dynamic>> _users = [];

  List<Map<String, dynamic>> _members = [];

  List<Map<String, dynamic>> _futureAssignments = [];

  /// Cambia a ogni aggiornamento: la sezione "Stato di Remind" si ricarica.
  int _healthToken = 0;

  /// Segnalazioni degli utenti ancora da leggere.
  int _openReports = 0;

  bool _sectionOpened = false;

  @override
  void initState() {
    super.initState();

    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    if (mounted) {
      setState(() {
        _healthToken++;

        _loading = true;

        _error = null;
      });
    }

    try {
      final authUser = _client.auth.currentUser;

      if (authUser == null) {
        throw Exception(
          'Devi accedere a Remind prima di aprire l’Area riservata.',
        );
      }

      final profile = await _client
          .from('profiles')
          .select('member_id, role')
          .eq('auth_user_id', authUser.id)
          .maybeSingle();

      if (profile == null) {
        throw Exception('Profilo non trovato.');
      }

      final role = profile['role']?.toString() ?? '';

      if (role != 'admin' && role != 'responsible') {
        throw Exception(
          'Questo account non è autorizzato ad accedere all’Area riservata.',
        );
      }

      final memberId = profile['member_id']?.toString();

      if (memberId == null || memberId.isEmpty) {
        throw Exception(
          'La persona collegata all’account non è stata trovata.',
        );
      }

      final adminMember = await _client
          .from('members')
          .select('congregation_id')
          .eq('id', memberId)
          .single();

      final congregationId = adminMember['congregation_id']?.toString();

      if (congregationId == null || congregationId.isEmpty) {
        throw Exception('Congregazione non trovata.');
      }

      final congregation = await _client
          .from('congregations')
          .select('name')
          .eq('id', congregationId)
          .single();

      await _client.rpc('touch_last_seen');

      final usersResult = await _client.rpc('admin_remind_users');

      final users = List<Map<String, dynamic>>.from(
        (usersResult as List).map(
          (item) => Map<String, dynamic>.from(item as Map),
        ),
      );

      final membersResult = await _client
          .from('members')
          .select(
            'id, first_name, last_name, service_group, member_category, active, can_receive_assignments',
          )
          .eq('congregation_id', congregationId)
          .eq('active', true)
          .order('last_name')
          .order('first_name');

      final members = List<Map<String, dynamic>>.from(
        membersResult.map((item) => Map<String, dynamic>.from(item)),
      );

      final now = DateTime.now();

      final today =
          '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';

      final assignmentsResult = await _client
          .from('assignments')
          .select('id, assignment_date, assignment_end_date, assignment_type')
          .eq('congregation_id', congregationId)
          .or('assignment_date.gte.$today,assignment_end_date.gte.$today')
          .eq('state', 'active');

      // Le pulizie non hanno bisogno di risposta: non si contano.
      final assignments = [
        for (final row in assignmentsResult)
          if (Assignment(
            id: '',
            type: row['assignment_type']?.toString() ?? '',
            date: now,
            time: '',
            durationMinutes: 0,
          ).requiresConfirmation)
            Map<String, dynamic>.from(row),
      ];

      // Segnalazioni ancora aperte (se il server non risponde, nessuna).
      var openReports = 0;
      try {
        final reports = await _client.rpc('admin_issue_reports_v1');
        if (reports is List) {
          openReports = reports
              .whereType<Map>()
              .where((report) => report['status'] == 'open')
              .length;
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _openReports = openReports;
        _congregationId = congregationId;

        _congregationName =
            congregation['name']?.toString() ?? 'Francavilla in Sinni';

        _role = role;

        _users = users;

        _members = members;

        _futureAssignments = assignments;

        _loading = false;
      });

      if (!_sectionOpened) {
        _sectionOpened = true;
        switch (widget.section) {
          case AdminSection.registrations:
            unawaited(_openPendingLinks());
          case AdminSection.answers:
            _openAvailability();
          case null:
        }
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;

        _error = friendlyErrorMessage(
          error,
          fallback: 'Non è stato possibile caricare i dati. Riprova.',
        );
      });
    }
  }

  int get _registeredCount {
    return _users.where((user) {
      return user['account_status'] == 'registered';
    }).length;
  }

  String get _roleLabel => _role == 'admin' ? 'Amministratore' : 'Responsabile';

  void _close() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: _pageBackground(context),
        body: HeaderSafeArea(
          child: Column(
            children: [
              PageHeader(title: 'Area riservata', onBack: _close),
              Expanded(
                child: Center(
                  child: CircularProgressIndicator(
                    color: _accentColor(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_error != null || _congregationId == null) {
      return _buildError();
    }

    return _buildDashboard();
  }

  Widget _buildError() {
    return Scaffold(
      backgroundColor: _pageBackground(context),
      body: HeaderSafeArea(
        child: Column(
          children: [
            PageHeader(title: 'Area riservata', onBack: _close),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 46,
                        color: _accentColor(context),
                      ),
                      const SizedBox(height: 15),
                      Text(
                        _error ?? 'Accesso non disponibile.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          height: 1.4,
                          color: _secondaryTextColor(context),
                        ),
                      ),
                      const SizedBox(height: 18),
                      PrimaryButton(text: 'Riprova', onPressed: _loadDashboard),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPendingLinks() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AdminPendingLinksScreen(members: _members),
      ),
    );
    if (mounted) await _loadDashboard();
  }

  Future<void> _openProfileChanges() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const AdminProfileChangeRequestsScreen(),
      ),
    );
    if (mounted) await _loadDashboard();
  }

  void _openAvailability() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AdminAvailabilityScreen()));
  }

  Future<void> _openSync() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AdminPadletSyncScreen()));
    if (mounted) await _loadDashboard();
  }

  Future<void> _showReports() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AdminIssueReportsScreen()));
    if (mounted) await _loadDashboard();
  }

  Future<void> _openUsers() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminUsersScreen(
          users: _users,
          canDeleteAccounts: _role == 'admin',
        ),
      ),
    );
    if (changed == true) {
      await _loadDashboard();
    }
  }

  Future<void> _openNewAssignment() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreateAssignmentScreen(
          congregationId: _congregationId!,
          members: _members,
        ),
      ),
    );
    if (result == true) {
      await _loadDashboard();
    }
  }

  /// Tutte le funzioni dell'area riservata, in un solo elenco.
  Widget _management() {
    final accounts = _registeredCount;
    final upcoming = _futureAssignments.length;
    return GroupedSection(
      title: 'Gestione',
      dividerIndent: GroupedRow.iconIndent,
      children: [
        GroupedRow(
          icon: Icons.people_alt_outlined,
          title: 'Persone e account',
          subtitle:
              '${accounts == 1 ? '1 account' : '$accounts account'} · '
              '${_members.length} persone nell’elenco',
          onTap: _openUsers,
        ),
        GroupedRow(
          icon: Icons.fact_check_outlined,
          title: 'Risposte agli incarichi',
          subtitle: upcoming == 1
              ? 'Conferme e «Non posso» · 1 incarico in programma'
              : 'Conferme e «Non posso» · $upcoming incarichi in programma',
          onTap: _openAvailability,
        ),
        GroupedRow(
          icon: Icons.add_circle_outline_rounded,
          title: 'Nuovo incarico',
          subtitle: 'Per un incarico che non è nei programmi del Padlet',
          onTap: _openNewAssignment,
        ),
        GroupedRow(
          icon: Icons.sync_rounded,
          title: 'Programmi da Padlet',
          subtitle: 'Documenti letti e sincronizzazione a mano',
          onTap: _openSync,
        ),
        GroupedRow(
          icon: Icons.how_to_reg_outlined,
          title: 'Registrazioni',
          subtitle: 'Approva chi ha un nome da verificare',
          onTap: _openPendingLinks,
        ),
        if (_role == 'admin')
          GroupedRow(
            icon: Icons.manage_accounts_outlined,
            title: 'Modifiche dei dati',
            subtitle: 'Richieste di cambio del nome o dell’email',
            onTap: _openProfileChanges,
          ),
        GroupedRow(
          icon: Icons.support_agent_rounded,
          title: 'Segnalazioni',
          subtitle: _openReports == 0
              ? 'Problemi segnalati dagli utenti'
              : _openReports == 1
              ? '1 da leggere'
              : '$_openReports da leggere',
          onTap: _showReports,
        ),
      ],
    );
  }

  Widget _buildDashboard() {
    return Scaffold(
      backgroundColor: _pageBackground(context),
      body: HeaderSafeArea(
        child: HeaderScrollView(
          onRefresh: _loadDashboard,
          header: PageHeader(
            title: 'Area riservata',
            subtitle: '$_congregationName · $_roleLabel',
            onBack: _close,
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 34),
            child: AdminHealthSection(
              refreshToken: _healthToken,
              openReports: _openReports,
              onOpenPendingLinks: _openPendingLinks,
              onOpenProfileChanges: _role == 'admin'
                  ? _openProfileChanges
                  : null,
              onOpenAvailability: _openAvailability,
              onOpenSync: _openSync,
              onOpenReports: _showReports,
              management: _management(),
            ),
          ),
        ),
      ),
    );
  }
}

// =========================================================
// UTENTI
// =========================================================

class AdminUsersScreen extends StatefulWidget {
  final List<Map<String, dynamic>> users;
  final bool canDeleteAccounts;

  const AdminUsersScreen({
    super.key,
    required this.users,
    required this.canDeleteAccounts,
  });

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  String _filter = 'registered';
  String _query = '';

  List<Map<String, dynamic>> get _filtered {
    Iterable<Map<String, dynamic>> source;

    if (_filter == 'all') {
      source = widget.users;
    } else if (_filter == 'active') {
      source = widget.users.where((user) => user['is_active_30_days'] == true);
    } else {
      source = widget.users.where((user) => user['account_status'] == _filter);
    }

    final result = source.where((user) => memberMatches(user, _query)).toList();
    result.sort(_compareUsers);
    return result;
  }

  int _compareUsers(Map<String, dynamic> a, Map<String, dynamic> b) {
    final aLast = a['last_name']?.toString().toLowerCase() ?? '';
    final bLast = b['last_name']?.toString().toLowerCase() ?? '';

    final lastCompare = aLast.compareTo(bLast);
    if (lastCompare != 0) return lastCompare;

    final aFirst = a['first_name']?.toString().toLowerCase() ?? '';
    final bFirst = b['first_name']?.toString().toLowerCase() ?? '';

    return aFirst.compareTo(bFirst);
  }

  Future<void> _openUserDetails(Map<String, dynamic> user) async {
    final memberId = user['member_id']?.toString();

    if (memberId == null || memberId.isEmpty) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Persona non riconosciuta.')),
      );
      return;
    }

    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminUserAssignmentsScreen(
          user: user,
          canDeleteAccount:
              widget.canDeleteAccounts &&
              user['account_status'] == 'registered',
        ),
      ),
    );

    if (changed == true && mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return HeaderPage(
      backgroundColor: _pageBackground(context),
      title: 'Persone e account',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: TextField(
              textCapitalization: TextCapitalization.words,
              autocorrect: false,
              decoration: darkFieldDecoration(
                hint: 'Cerca nome o cognome',
              ).copyWith(prefixIcon: const Icon(Icons.search_rounded)),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          SizedBox(
            height: 61,
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 7),
              children: [
                _filterChip('registered', 'Registrati'),
                _filterChip('active', 'Attivi'),
                _filterChip('unregistered', 'Non registrati'),
                _filterChip('all', 'Tutti'),
              ],
            ),
          ),
          Expanded(
            child: _filtered.isEmpty
                ? Center(
                    child: Text(
                      _query.trim().isEmpty
                          ? 'Nessuna persona in questa categoria.'
                          : 'Nessuna persona con questo nome.',
                      style: TextStyle(color: _secondaryTextColor(context)),
                    ),
                  )
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 5, 14, 28),
                    itemCount: _filtered.length,
                    separatorBuilder: (context, index) {
                      return const SizedBox(height: 9);
                    },
                    itemBuilder: (context, index) {
                      final user = _filtered[index];
                      return _UserCard(
                        user: user,
                        onTap: () => _openUserDetails(user),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String value, String label) {
    final selected = _filter == value;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          setState(() {
            _filter = value;
          });
        },
        selectedColor: AppColors.buttonPurple,
        checkmarkColor: Colors.white,
        backgroundColor: _surfaceColor(context),
        side: BorderSide.none,
        labelStyle: TextStyle(
          color: selected ? Colors.white : _secondaryTextColor(context),
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}

class AdminUserAssignmentsScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final bool canDeleteAccount;

  const AdminUserAssignmentsScreen({
    super.key,
    required this.user,
    required this.canDeleteAccount,
  });

  @override
  State<AdminUserAssignmentsScreen> createState() =>
      _AdminUserAssignmentsScreenState();
}

class _AdminUserAssignmentsScreenState
    extends State<AdminUserAssignmentsScreen> {
  final SupabaseClient _client = Supabase.instance.client;

  bool _loading = true;
  bool _deleting = false;
  String? _error;
  List<Map<String, dynamic>> _assignments = [];

  String get _memberId => widget.user['member_id']?.toString() ?? '';

  String get _fullName {
    final firstName = widget.user['first_name']?.toString() ?? '';
    final lastName = widget.user['last_name']?.toString() ?? '';
    return '$firstName $lastName'.trim();
  }

  @override
  void initState() {
    super.initState();
    _loadAssignments();
  }

  Future<void> _loadAssignments() async {
    if (_memberId.isEmpty) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Persona non riconosciuta.';
      });
      return;
    }

    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final result = await _client
          .from('assignments')
          .select(
            'id, assignment_date, assignment_end_date, start_time, '
            'assignment_type, title, location, source, notes, '
            'primary_member_id, assistant_member_id',
          )
          .or(
            'primary_member_id.eq.$_memberId,'
            'assistant_member_id.eq.$_memberId',
          )
          .eq('state', 'active')
          .order('assignment_date', ascending: true)
          .order('start_time', ascending: true);

      final today = DateTime.now();
      final todayDate = DateTime(today.year, today.month, today.day);

      final rows = List<Map<String, dynamic>>.from(
        result.map((item) => Map<String, dynamic>.from(item)),
      );

      final futureAssignments = rows.where((assignment) {
        final startDate = DateTime.tryParse(
          assignment['assignment_date']?.toString() ?? '',
        );

        if (startDate == null) {
          return false;
        }

        final endDate = DateTime.tryParse(
          assignment['assignment_end_date']?.toString() ?? '',
        );

        final effectiveEnd = endDate ?? startDate;
        final normalizedEnd = DateTime(
          effectiveEnd.year,
          effectiveEnd.month,
          effectiveEnd.day,
        );

        return !normalizedEnd.isBefore(todayDate);
      }).toList();

      if (!mounted) return;

      setState(() {
        _assignments = futureAssignments;
        _loading = false;
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = friendlyErrorMessage(
          error,
          fallback: 'Non è stato possibile caricare i dati. Riprova.',
        );
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = friendlyErrorMessage(
          error,
          fallback: 'Non è stato possibile caricare i dati. Riprova.',
        );
      });
    }
  }

  /// Toglie un incarico inserito a mano: sparisce anche dall'app di chi
  /// lo aveva.
  Future<void> _deleteAssignment(Map<String, dynamic> assignment) async {
    final id = assignment['id']?.toString() ?? '';
    if (id.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _surfaceColor(context),
        title: const Text('Eliminare questo incarico?'),
        content: Text(
          'Non comparirà più nell’app di chi doveva svolgerlo.',
          style: TextStyle(height: 1.45, color: _secondaryTextColor(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: kDestructiveButtonColor,
              foregroundColor: Colors.white,
            ),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await _client
          .from('assignments')
          .update({'state': 'cancelled'})
          .eq('id', id)
          .eq('source', 'manual');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Incarico eliminato.')));
      await _loadAssignments();
    } catch (error) {
      if (!mounted) return;
      showFriendlyErrorSnackBar(
        context,
        error,
        fallback: 'Non è stato possibile eliminare l’incarico. Riprova.',
      );
    }
  }

  Future<void> _deleteAccount() async {
    if (_deleting || !widget.canDeleteAccount) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _surfaceColor(context),
          title: const Text(
            'Eliminare questo account?',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(
            'L’account di $_fullName verrà eliminato. '
            'La persona resta nell’elenco e può registrarsi di nuovo.',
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
              child: const Text(
                'Elimina',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _deleting = true;
    });

    try {
      final response = await _client.functions.invoke(
        'delete-remind-account',
        body: {'member_id': _memberId},
      );

      if (!mounted) return;

      if (response.status < 200 || response.status >= 300) {
        throw Exception(
          'La funzione ha restituito lo stato ${response.status}.',
        );
      }

      final data = response.data;

      if (data is Map && data['ok'] != true) {
        throw Exception(
          data['error']?.toString() ?? 'Eliminazione non riuscita.',
        );
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Account di $_fullName eliminato.')),
      );

      Navigator.pop(context, true);
    } on FunctionException catch (error) {
      if (!mounted) return;

      setState(() {
        _deleting = false;
      });

      showFriendlyErrorSnackBar(
        context,
        error,
        fallback: 'Non è stato possibile eliminare l’account. Riprova.',
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _deleting = false;
      });

      showFriendlyErrorSnackBar(
        context,
        error,
        fallback: 'Non è stato possibile eliminare l’account. Riprova.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = widget.user['email']?.toString();
    final group = widget.user['service_group']?.toString();

    return HeaderPage(
      backgroundColor: _pageBackground(context),
      title: 'Incarichi assegnati',
      trailing: widget.canDeleteAccount
          ? IconButton(
              onPressed: _deleting ? null : _deleteAccount,
              tooltip: 'Elimina account',
              icon: const Icon(Icons.delete_outline_rounded),
            )
          : null,
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _loadAssignments,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _surfaceColor(context),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _borderColor(context)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: _iconSurfaceColor(context),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.person_outline_rounded,
                          color: _accentColor(context),
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _fullName,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (email != null && email.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                email,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: _secondaryTextColor(context),
                                ),
                              ),
                            ],
                            if (group != null && group.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Gruppo $group',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: _secondaryTextColor(context),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Incarichi futuri',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _surfaceColor(context),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${_assignments.length}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _accentColor(context),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_loading)
                  Padding(
                    padding: EdgeInsets.only(top: 54),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: _accentColor(context),
                      ),
                    ),
                  )
                else if (_error != null)
                  _AdminUserAssignmentsMessage(
                    icon: Icons.error_outline_rounded,
                    text: _error!,
                    buttonLabel: 'Riprova',
                    onPressed: _loadAssignments,
                  )
                else if (_assignments.isEmpty)
                  const _AdminUserAssignmentsMessage(
                    icon: Icons.event_available_outlined,
                    text: 'Nessun incarico futuro assegnato a questa persona.',
                  )
                else
                  for (var i = 0; i < _assignments.length; i++) ...[
                    _AdminUserAssignmentCard(
                      assignment: _assignments[i],
                      memberId: _memberId,
                      onDelete: _assignments[i]['source'] == 'manual'
                          ? () => _deleteAssignment(_assignments[i])
                          : null,
                    ),
                    if (i != _assignments.length - 1)
                      const SizedBox(height: 10),
                  ],
              ],
            ),
          ),
          if (_deleting)
            Positioned.fill(
              child: ColoredBox(
                color: Color(0x55000000),
                child: Center(
                  child: CircularProgressIndicator(
                    color: _accentColor(context),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AdminUserAssignmentCard extends StatelessWidget {
  final Map<String, dynamic> assignment;
  final String memberId;

  /// Solo per gli incarichi inseriti a mano: gli altri li decide il
  /// programma del Padlet.
  final VoidCallback? onDelete;

  const _AdminUserAssignmentCard({
    required this.assignment,
    required this.memberId,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final type = assignment['assignment_type']?.toString().trim() ?? '';
    final rawTitle = assignment['title']?.toString().trim() ?? '';
    // Lo stesso titolo delle schede dell'app e, sotto, il tema della
    // parte se c'è.
    final model = Assignment(
      id: assignment['id']?.toString() ?? '',
      type: type.isEmpty ? 'Incarico' : type,
      title: rawTitle.isEmpty ? null : rawTitle,
      date:
          DateTime.tryParse(assignment['assignment_date']?.toString() ?? '') ??
          DateTime.now(),
      time: '',
      durationMinutes: 0,
    );
    final heading = model.displayTitle;
    final title = model.theme?.trim();
    final location = assignment['location']?.toString().trim();
    final source = assignment['source']?.toString();
    final notes = assignment['notes']?.toString().trim() ?? '';
    final primaryId = assignment['primary_member_id']?.toString();
    // Nello studio biblico chi aiuta è il lettore, non l'assistente.
    final role = primaryId == memberId
        ? 'Incaricato'
        : type.toLowerCase().contains('studio biblico')
        ? 'Lettore'
        : type.toLowerCase().contains('servizio di campo')
        ? 'Avvia Zoom'
        : 'Assistente';

    final startDate = DateTime.tryParse(
      assignment['assignment_date']?.toString() ?? '',
    );
    final endDate = DateTime.tryParse(
      assignment['assignment_end_date']?.toString() ?? '',
    );
    final time = assignment['start_time']?.toString();

    String dateText = 'Data non disponibile';

    if (startDate != null) {
      if (endDate != null && !_sameDate(startDate, endDate)) {
        dateText =
            '${_formatDate(startDate)} – '
            '${_formatDate(endDate)}';
      } else {
        dateText = _formatDate(startDate);
      }
    }

    final normalizedTime = time == null || time.isEmpty
        ? null
        : time.length >= 5
        ? time.substring(0, 5)
        : time;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _surfaceColor(context),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      heading,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (title != null && title.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 13,
                          color: _secondaryTextColor(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: _iconSurfaceColor(context),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  role,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _accentColor(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _AdminUserAssignmentInfoRow(
            icon: Icons.calendar_today_outlined,
            text: normalizedTime == null
                ? dateText
                : '$dateText · $normalizedTime',
          ),
          if (location != null && location.isNotEmpty) ...[
            const SizedBox(height: 8),
            _AdminUserAssignmentInfoRow(
              icon: Icons.location_on_outlined,
              text: location,
            ),
          ],
          if (source != null && source.isNotEmpty) ...[
            const SizedBox(height: 8),
            _AdminUserAssignmentInfoRow(
              icon: Icons.sync_rounded,
              text: source == 'manual'
                  ? 'Inserito a mano'
                  : 'Dai programmi del Padlet',
            ),
          ],
          if (source == 'manual' && notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            _AdminUserAssignmentInfoRow(icon: Icons.notes_rounded, text: notes),
          ],
          if (onDelete != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onDelete,
                style: TextButton.styleFrom(
                  foregroundColor: destructiveColorOf(context),
                  padding: EdgeInsets.zero,
                ),
                child: const Text('Elimina incarico'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  bool _sameDate(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}

class _AdminUserAssignmentInfoRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _AdminUserAssignmentInfoRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: _secondaryTextColor(context)),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              color: _secondaryTextColor(context),
            ),
          ),
        ),
      ],
    );
  }
}

class _AdminUserAssignmentsMessage extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? buttonLabel;
  final VoidCallback? onPressed;

  const _AdminUserAssignmentsMessage({
    required this.icon,
    required this.text,
    this.buttonLabel,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.fromLTRB(18, 26, 18, 26),
      decoration: BoxDecoration(
        color: _surfaceColor(context),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 35, color: _accentColor(context)),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.4, color: _secondaryTextColor(context)),
          ),
          if (buttonLabel != null && onPressed != null) ...[
            const SizedBox(height: 14),
            FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.buttonPurple,
              ),
              child: Text(buttonLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  final Map<String, dynamic> user;
  final VoidCallback? onTap;

  const _UserCard({required this.user, this.onTap});

  @override
  Widget build(BuildContext context) {
    final firstName = user['first_name']?.toString() ?? '';
    final lastName = user['last_name']?.toString() ?? '';
    final fullName = '$lastName $firstName'.trim();
    final status = user['account_status']?.toString() ?? 'unregistered';
    final active = user['is_active_30_days'] == true;
    final email = user['email']?.toString();
    final group = user['service_group']?.toString();
    final lastSeen = _formatDateTime(user['last_seen_at']?.toString());

    String subtitle;

    if (status == 'registered') {
      subtitle = active ? 'Registrato · Attivo' : 'Registrato · Inattivo';
    } else if (status == 'pending') {
      subtitle = 'Registrazione in sospeso';
    } else {
      subtitle = 'Non registrato';
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: _surfaceColor(context),
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: _borderColor(context)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: _iconSurfaceColor(context),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.person_outline_rounded,
                color: _accentColor(context),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          fullName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (group != null)
                        Text(
                          'Gruppo $group',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: _secondaryTextColor(context),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: status == 'registered'
                          ? _accentColor(context)
                          : _secondaryTextColor(context),
                    ),
                  ),
                  if (email != null && email.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: TextStyle(
                        fontSize: 13,
                        color: _secondaryTextColor(context),
                      ),
                    ),
                  ],
                  if (status == 'registered') ...[
                    const SizedBox(height: 4),
                    Text(
                      lastSeen == null
                          ? 'Ultima attività non disponibile'
                          : 'Ultima attività: $lastSeen',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: _secondaryTextColor(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: _secondaryTextColor(context),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// =========================================================

// NUOVO INCARICO

// =========================================================

class CreateAssignmentScreen extends StatefulWidget {
  final String congregationId;
  final List<Map<String, dynamic>> members;

  const CreateAssignmentScreen({
    super.key,
    required this.congregationId,
    required this.members,
  });

  @override
  State<CreateAssignmentScreen> createState() => _CreateAssignmentScreenState();
}

class _CreateAssignmentScreenState extends State<CreateAssignmentScreen> {
  final SupabaseClient _client = Supabase.instance.client;

  final _typeController = TextEditingController();
  final _titleController = TextEditingController();
  final _durationController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime _date = DateTime.now();
  TimeOfDay? _time;
  Map<String, dynamic>? _primaryMember;
  Map<String, dynamic>? _assistantMember;

  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _typeController.dispose();
    _titleController.dispose();
    _durationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    closeKeyboard();
    final now = DateTime.now();
    final selected = await pickDateFromCalendar(
      context,
      initialDate: _date,
      firstDate: now,
      lastDate: DateTime(now.year + 2, now.month, now.day),
    );
    if (selected != null && mounted) {
      setState(() => _date = selected);
    }
  }

  Future<void> _pickTime() async {
    closeKeyboard();
    final selected = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 19, minute: 0),
    );
    if (selected != null && mounted) {
      setState(() => _time = selected);
    }
  }

  Future<void> _pickPrimary() async {
    closeKeyboard();
    final member = await pickMember(
      context,
      title: 'Scegli l’incaricato',
      members: widget.members,
    );
    if (member != null && mounted) {
      setState(() => _primaryMember = member);
    }
  }

  Future<void> _pickAssistant() async {
    closeKeyboard();
    final member = await pickMember(
      context,
      title: 'Scegli l’assistente',
      members: widget.members,
      noneLabel: 'Nessun assistente',
    );
    if (member != null && mounted) {
      setState(() => _assistantMember = member.isEmpty ? null : member);
    }
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  String get _databaseDate =>
      '${_date.year.toString().padLeft(4, '0')}-${_two(_date.month)}-${_two(_date.day)}';

  /// Chi, fra le persone scelte, ha segnato che quel giorno non c'è.
  Future<List<String>> _unavailableNames() async {
    try {
      final rows = await _client.rpc('admin_member_unavailability_v1');
      final chosen = {
        _primaryMember?['id']?.toString(),
        _assistantMember?['id']?.toString(),
      };
      return {
        if (rows is List)
          for (final row in rows.whereType<Map>())
            if (chosen.contains(row['member_id']?.toString()) &&
                '${row['start_date']}'.compareTo(_databaseDate) <= 0 &&
                '${row['end_date']}'.compareTo(_databaseDate) >= 0)
              memberFullName(Map<String, dynamic>.from(row)),
      }.toList();
    } catch (_) {
      // È solo un avviso: se non si può controllare, si salva lo stesso.
      return const [];
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    closeKeyboard();

    final type = _typeController.text.trim();
    final title = _titleController.text.trim();
    final notes = _notesController.text.trim();
    final durationText = _durationController.text.trim();
    final duration = int.tryParse(durationText);

    final String? problem = type.isEmpty
        ? 'Scrivi il tipo di incarico.'
        : _primaryMember == null
        ? 'Scegli l’incaricato.'
        : _primaryMember!['id'] == _assistantMember?['id']
        ? 'Incaricato e assistente devono essere due persone diverse.'
        : durationText.isNotEmpty &&
              (duration == null || duration < 1 || duration > 600)
        ? 'Inserisci una durata valida, in minuti.'
        : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final unavailable = await _unavailableNames();
    if (!mounted) return;
    if (unavailable.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: _surfaceColor(context),
          title: Text(
            unavailable.length == 1
                ? '${unavailable.single} non è disponibile'
                : '${unavailable.join(' e ')} non sono disponibili',
          ),
          content: Text(
            '${toBeginningOfSentence(theDayLabel(_date.day))} '
            '${italianMonths[_date.month - 1]} è in un periodo di indisponibilità '
            'comunicato in anticipo. Vuoi salvare lo stesso?',
            style: TextStyle(height: 1.45, color: _secondaryTextColor(context)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.buttonPurple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Salva comunque'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (confirmed != true) {
        setState(() => _saving = false);
        return;
      }
    }

    try {
      await _client.from('assignments').insert({
        'congregation_id': widget.congregationId,
        'assignment_date': _databaseDate,
        'start_time': _time == null
            ? null
            : '${_two(_time!.hour)}:${_two(_time!.minute)}:00',
        'duration_minutes': duration,
        'assignment_type': type,
        'title': title.isEmpty ? null : title,
        'primary_member_id': _primaryMember!['id'],
        'assistant_member_id': _assistantMember?['id'],
        'state': 'active',
        'source': 'manual',
        'notes': notes.isEmpty ? null : notes,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Incarico salvato.')));
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = friendlyErrorMessage(
          error,
          fallback: 'Non è stato possibile salvare l’incarico. Riprova.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return HeaderPage(
      backgroundColor: _pageBackground(context),
      title: 'Nuovo incarico',
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          18,
          18,
          18,
          30 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        children: [
          const FieldLabel('Tipo di incarico'),
          TextField(
            controller: _typeController,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: darkFieldDecoration(hint: 'Es. Lettura biblica'),
          ),
          const SizedBox(height: 15),
          const FieldLabel('Titolo (facoltativo)'),
          TextField(
            controller: _titleController,
            textCapitalization: TextCapitalization.sentences,
            decoration: darkFieldDecoration(hint: 'Es. il tema della parte'),
          ),
          const SizedBox(height: 15),
          const FieldLabel('Data'),
          _selector(
            text: _formatDate(_date),
            icon: Icons.calendar_today_outlined,
            onTap: _pickDate,
          ),
          const SizedBox(height: 15),
          const FieldLabel('Ora (facoltativa)'),
          _selector(
            text: _time == null
                ? 'Nessun orario'
                : '${_two(_time!.hour)}:${_two(_time!.minute)}',
            icon: Icons.schedule_outlined,
            onTap: _pickTime,
            onClear: _time == null ? null : () => setState(() => _time = null),
            clearLabel: 'Togli l’orario',
          ),
          const SizedBox(height: 15),
          const FieldLabel('Durata in minuti (facoltativa)'),
          TextField(
            controller: _durationController,
            keyboardType: TextInputType.number,
            decoration: darkFieldDecoration(hint: 'Es. 10'),
          ),
          const SizedBox(height: 15),
          const FieldLabel('Incaricato'),
          _selector(
            text: _primaryMember == null
                ? 'Scegli una persona'
                : memberFullName(_primaryMember!),
            icon: Icons.person_outline_rounded,
            onTap: _pickPrimary,
          ),
          const SizedBox(height: 15),
          const FieldLabel('Assistente (facoltativo)'),
          _selector(
            text: _assistantMember == null
                ? 'Nessuno'
                : memberFullName(_assistantMember!),
            icon: Icons.person_add_alt_outlined,
            onTap: _pickAssistant,
            onClear: _assistantMember == null
                ? null
                : () => setState(() => _assistantMember = null),
            clearLabel: 'Togli l’assistente',
          ),
          const SizedBox(height: 15),
          const FieldLabel('Note (facoltative)'),
          TextField(
            controller: _notesController,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: darkFieldDecoration(
              hint: 'Si vedono solo nell’area riservata',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(
              _error!,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                fontWeight: FontWeight.w500,
                color: destructiveColorOf(context),
              ),
            ),
          ],
          const SizedBox(height: 25),
          PrimaryButton(
            text: 'Salva incarico',
            loading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }

  Widget _selector({
    required String text,
    required IconData icon,
    required VoidCallback onTap,
    VoidCallback? onClear,
    String? clearLabel,
  }) {
    return Material(
      color: _surfaceColor(context),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              Icon(icon, size: 21, color: _accentColor(context)),
              const SizedBox(width: 12),
              Expanded(child: Text(text)),
              if (onClear != null)
                IconButton(
                  tooltip: clearLabel,
                  onPressed: onClear,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: _secondaryTextColor(context),
                  ),
                )
              else
                SizedBox(
                  width: 48,
                  height: 48,
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: _secondaryTextColor(context),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// =========================================================

// COMPONENTI DASHBOARD

// =========================================================

String _formatDate(DateTime date) {
  const months = [
    'gennaio',

    'febbraio',

    'marzo',

    'aprile',

    'maggio',

    'giugno',

    'luglio',

    'agosto',

    'settembre',

    'ottobre',

    'novembre',

    'dicembre',
  ];

  return '${date.day} '
      '${months[date.month - 1]} '
      '${date.year}';
}

String? _formatDateTime(String? value) {
  if (value == null || value.isEmpty) {
    return null;
  }

  final date = DateTime.tryParse(value)?.toLocal();

  if (date == null) {
    return null;
  }

  final day = date.day.toString().padLeft(2, '0');

  final month = date.month.toString().padLeft(2, '0');

  final year = date.year.toString();

  final hour = date.hour.toString().padLeft(2, '0');

  final minute = date.minute.toString().padLeft(2, '0');

  return '$day/$month/$year · $hour:$minute';
}
