import 'package:flutter/material.dart';

import 'package:supabase_flutter/supabase_flutter.dart';



import '../theme/app_colors.dart';
import '../widgets/common.dart';

import 'admin_availability_screen.dart';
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

Color _softPurpleSurface(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFF2C2930) : const Color(0xFFF0E8F4);







class SupabaseAdminScreen extends StatefulWidget {

  const SupabaseAdminScreen({

    super.key,

  });



  @override

  State<SupabaseAdminScreen> createState() =>

      _SupabaseAdminScreenState();

}



class _SupabaseAdminScreenState

    extends State<SupabaseAdminScreen> {

  final SupabaseClient _client =

      Supabase.instance.client;



  bool _loading = true;



  String? _error;



  String? _congregationId;



  String _congregationName =

      'Francavilla in Sinni';



  String _role = '';



  List<Map<String, dynamic>> _users = [];



  List<Map<String, dynamic>> _members = [];



  List<Map<String, dynamic>>

      _futureAssignments = [];



  @override

  void initState() {

    super.initState();



    _loadDashboard();

  }



  Future<void> _loadDashboard() async {

    if (mounted) {

      setState(() {

        _loading = true;

        _error = null;

      });

    }



    try {

      final authUser =

          _client.auth.currentUser;



      if (authUser == null) {

        throw Exception(

          'Devi accedere a Remind prima di aprire l’Area riservata.',

        );

      }



      final profile = await _client

          .from('profiles')

          .select(

            'member_id, role',

          )

          .eq(

            'auth_user_id',

            authUser.id,

          )

          .maybeSingle();



      if (profile == null) {

        throw Exception(

          'Profilo non trovato.',

        );

      }



      final role =

          profile['role']?.toString() ??

              '';



      if (role != 'admin' &&

          role != 'responsible') {

        throw Exception(

          'Questo account non è autorizzato ad accedere all’Area riservata.',

        );

      }



      final memberId =

          profile['member_id']

              ?.toString();



      if (memberId == null ||

          memberId.isEmpty) {

        throw Exception(

          'Membro associato non trovato.',

        );

      }



      final adminMember =

          await _client

              .from('members')

              .select(

                'congregation_id',

              )

              .eq(

                'id',

                memberId,

              )

              .single();



      final congregationId =

          adminMember['congregation_id']

              ?.toString();



      if (congregationId == null ||

          congregationId.isEmpty) {

        throw Exception(

          'Congregazione non trovata.',

        );

      }



      final congregation =

          await _client

              .from('congregations')

              .select(

                'name',

              )

              .eq(

                'id',

                congregationId,

              )

              .single();



      await _client.rpc(

        'touch_last_seen',

      );



      final usersResult =

          await _client.rpc(

        'admin_remind_users',

      );



      final users =

          List<Map<String, dynamic>>.from(

        (usersResult as List).map(

          (item) =>

              Map<String, dynamic>.from(

            item as Map,

          ),

        ),

      );



      final membersResult =

          await _client

              .from('members')

              .select(

                'id, first_name, last_name, service_group, member_category, active, can_receive_assignments',

              )

              .eq(

                'congregation_id',

                congregationId,

              )

              .eq(

                'active',

                true,

              )

              .order(

                'last_name',

              )

              .order(

                'first_name',

              );



      final members =

          List<Map<String, dynamic>>.from(

        membersResult.map(

          (item) =>

              Map<String, dynamic>.from(

            item,

          ),

        ),

      );



      final now = DateTime.now();



      final today =

          '${now.year.toString().padLeft(4, '0')}-'

          '${now.month.toString().padLeft(2, '0')}-'

          '${now.day.toString().padLeft(2, '0')}';



      final assignmentsResult =

          await _client

              .from('assignments')

              .select(

                'id, assignment_date, start_time, assignment_type, title, state, primary_member_id, assistant_member_id',

              )

              .eq(

                'congregation_id',

                congregationId,

              )

              .gte(

                'assignment_date',

                today,

              )

              .neq(

                'state',

                'cancelled',

              )

              .order(

                'assignment_date',

              )

              .order(

                'start_time',

              );



      final assignments =

          List<Map<String, dynamic>>.from(

        assignmentsResult.map(

          (item) =>

              Map<String, dynamic>.from(

            item,

          ),

        ),

      );



      if (!mounted) return;



      setState(() {

        _congregationId =

            congregationId;



        _congregationName =

            congregation['name']

                    ?.toString() ??

                'Francavilla in Sinni';



        _role = role;



        _users = users;



        _members = members;



        _futureAssignments =

            assignments;



        _loading = false;

      });

    } catch (error) {

      if (!mounted) return;



      setState(() {

        _loading = false;



        _error = friendlyErrorMessage(
          error,
          fallback:
              'Non è stato possibile caricare i dati. Riprova.',
        );

      });

    }

  }



  int get _registeredCount {

    return _users.where(

      (user) {

        return user['account_status'] ==

            'registered';

      },

    ).length;

  }



  int get _activeCount {

    return _users.where(

      (user) {

        return user[

                'is_active_30_days'] ==

            true;

      },

    ).length;

  }



  int get _unregisteredCount {

    return _users.where(

      (user) {

        return user['account_status'] ==

            'unregistered';

      },

    ).length;

  }



  @override

  Widget build(BuildContext context) {

    if (_loading) {

      return Scaffold(

        backgroundColor:

            _pageBackground(context),

        body: Center(

          child:

              CircularProgressIndicator(

            color:

                _accentColor(context),

          ),

        ),

      );

    }



    if (_error != null ||

        _congregationId == null) {

      return _buildError();

    }



    return _buildDashboard();

  }



  Widget _buildError() {

    return Scaffold(

      backgroundColor:

          _pageBackground(context),

      appBar: AppBar(

        backgroundColor:

            AppColors.purple,

        foregroundColor:

            Colors.white,

        title: const Text(

          'Area riservata',

        ),

      ),

      body: Center(

        child: Padding(

          padding: const EdgeInsets.all(

            24,

          ),

          child: Column(

            mainAxisSize:

                MainAxisSize.min,

            children: [

              Icon(

                Icons.lock_outline_rounded,

                size: 50,

                color:

                    _accentColor(context),

              ),

              const SizedBox(height: 15),

              Text(

                _error ??

                    'Accesso non disponibile.',

                textAlign: TextAlign.center,

                style: TextStyle(

                  height: 1.4,

                  color:

                      _secondaryTextColor(context),

                ),

              ),

              const SizedBox(height: 18),

              FilledButton(

                onPressed: _loadDashboard,

                style: FilledButton.styleFrom(

                  backgroundColor:

                      AppColors.buttonPurple,

                ),

                child: const Text(

                  'Riprova',

                ),

              ),

            ],

          ),

        ),

      ),

    );

  }



  Widget _buildDashboard() {

    return Scaffold(

      backgroundColor:

          _pageBackground(context),

      appBar: AppBar(

        backgroundColor:

            AppColors.purple,

        foregroundColor:

            Colors.white,

        title: const Text(

          'Gestione congregazione',

          style: TextStyle(

            fontWeight:

                FontWeight.w700,

          ),

        ),

        actions: [

          IconButton(

            tooltip: 'Aggiorna',

            onPressed: _loadDashboard,

            icon: const Icon(

              Icons.refresh_rounded,

            ),

          ),

        ],

      ),

      body: RefreshIndicator(

        onRefresh: _loadDashboard,

        child: ListView(

          physics:

              const AlwaysScrollableScrollPhysics(

            parent:

                BouncingScrollPhysics(),

          ),

          padding: const EdgeInsets.fromLTRB(

            18,

            18,

            18,

            32,

          ),

          children: [

            Text(

              _congregationName,

              style: const TextStyle(

                fontSize: 25,

                fontWeight:

                    FontWeight.w800,

              ),

            ),

            const SizedBox(height: 4),

            Text(

              _role == 'admin'

                  ? 'Amministratore'

                  : 'Responsabile',

              style: TextStyle(

                color:

                    _secondaryTextColor(context),

              ),

            ),



            const SizedBox(height: 25),



            const _SectionTitle(

              'Utenti Remind',

            ),



            const SizedBox(height: 12),



            Row(

              children: [

                Expanded(

                  child: _StatCard(

                    label: 'Registrati',

                    value:

                        _registeredCount,

                    icon: Icons

                        .person_outline_rounded,

                  ),

                ),

                const SizedBox(width: 10),

                Expanded(

                  child: _StatCard(

                    label:

                        'Attivi · 30 gg',

                    value: _activeCount,

                    icon:

                        Icons.bolt_outlined,

                  ),

                ),

              ],

            ),



            const SizedBox(height: 10),



            Row(

              children: [

                Expanded(

                  child: _StatCard(

                    label:

                        'Non registrati',

                    value:

                        _unregisteredCount,

                    icon: Icons

                        .person_off_outlined,

                  ),

                ),

                const SizedBox(width: 10),

                Expanded(

                  child: _StatCard(

                    label:

                        'Membri congregazione',

                    value:

                        _members.length,

                    icon:

                        Icons.groups_outlined,

                  ),

                ),

              ],

            ),



            const SizedBox(height: 13),



            _ActionCard(

              icon:

                  Icons.people_alt_outlined,

              title:

                  'Utenti registrati',

              subtitle:

                  'Vedi chi utilizza Remind e quando ha usato l’app l’ultima volta',

              onTap: () async {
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
              },

            ),



            const SizedBox(height: 13),
            _ActionCard(
              icon: Icons.how_to_reg_outlined,
              title: 'Verifica registrazioni',
              subtitle: 'Identifica e approva gli account con nominativi differenti',
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AdminPendingLinksScreen(members: _members),
                  ),
                );
                if (mounted) await _loadDashboard();
              },
            ),

            const SizedBox(height: 27),



            const _SectionTitle(

              'Incarichi',

            ),



            const SizedBox(height: 12),



            Row(

              children: [

                Expanded(

                  child: _StatCard(

                    label:

                        'Incarichi futuri',

                    value:

                        _futureAssignments

                            .length,

                    icon: Icons

                        .event_note_outlined,

                  ),

                ),

                const SizedBox(width: 10),

                Expanded(

                  child: _StatCard(

                    label:

                        'Membri disponibili',

                    value:

                        _members.length,

                    icon: Icons

                        .fact_check_outlined,

                  ),

                ),

              ],

            ),



            const SizedBox(height: 13),



            _ActionCard(

              icon:

                  Icons.fact_check_outlined,

              title:

                  'Disponibilità incarichi',

              subtitle:

                  'Controlla conferme, indisponibilità, note e data della risposta',

              onTap: () {

                Navigator.of(context).push(

                  MaterialPageRoute(

                    builder: (_) =>

                        const AdminAvailabilityScreen(),

                  ),

                );

              },

            ),



            const SizedBox(height: 12),



            SizedBox(

              width: double.infinity,

              height: 54,

              child: FilledButton.icon(

                onPressed: () async {

                  final result =

                      await Navigator.of(

                    context,

                  ).push<bool>(

                    MaterialPageRoute(

                      builder: (_) =>

                          CreateAssignmentScreen(

                        congregationId:

                            _congregationId!,

                        members:

                            _members,

                      ),

                    ),

                  );



                  if (result == true) {

                    await _loadDashboard();

                  }

                },

                style:

                    FilledButton.styleFrom(

                  backgroundColor:

                      AppColors.buttonPurple,

                  foregroundColor:

                      Colors.white,

                  shape:

                      RoundedRectangleBorder(

                    borderRadius:

                        BorderRadius.circular(

                      17,

                    ),

                  ),

                ),

                icon: const Icon(

                  Icons.add_rounded,

                ),

                label: const Text(

                  'Nuovo incarico',

                  style: TextStyle(

                    fontWeight:

                        FontWeight.w700,

                  ),

                ),

              ),

            ),



            const SizedBox(height: 27),



            const _SectionTitle(

              'Automazione',

            ),



            const SizedBox(height: 12),



            _ActionCard(

              icon:

                  Icons.sync_rounded,

              title:

                  'Sincronizzazione Padlet',

              subtitle:

                  'Controlla documenti elaborati, incarichi importati ed eventuali errori',

              onTap: () {

                Navigator.of(context).push(

                  MaterialPageRoute(

                    builder: (_) =>

                        const AdminPadletSyncScreen(),

                  ),

                );

              },

            ),



            const SizedBox(height: 12),



            const _InfoBox(

              text:

                  'Remind controlla automaticamente il Padlet ogni 30 minuti.',

            ),



            const SizedBox(height: 27),



            const _SectionTitle(

              'Richieste e assistenza',

            ),



            const SizedBox(height: 12),



            _ActionCard(

              icon:

                  Icons.support_agent_rounded,

              title:

                  'Segnalazioni',

              subtitle:

                  'Consulta i malfunzionamenti segnalati dagli utenti e contrassegnali come risolti',

              onTap: () {

                Navigator.of(context).push(

                  MaterialPageRoute(

                    builder: (_) =>

                        const AdminIssueReportsScreen(),

                  ),

                );

              },

            ),



            if (_role == 'admin') ...[

              const SizedBox(height: 12),



              _ActionCard(

                icon:

                    Icons.manage_accounts_outlined,

                title:

                    'Richieste modifica dati',

                subtitle:

                    'Gestisci le modifiche ai dati richieste dagli utenti dal proprio account',

                onTap: () async {

                  await Navigator.of(context).push(

                    MaterialPageRoute(

                      builder: (_) =>

                          const AdminProfileChangeRequestsScreen(),

                    ),

                  );



                  if (mounted) {

                    await _loadDashboard();

                  }

                },

              ),

            ],

          ],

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
  State<AdminUsersScreen> createState() =>
      _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  String _filter = 'registered';

  List<Map<String, dynamic>> get _filtered {
    Iterable<Map<String, dynamic>> source;

    if (_filter == 'all') {
      source = widget.users;
    } else if (_filter == 'active') {
      source = widget.users.where(
        (user) => user['is_active_30_days'] == true,
      );
    } else {
      source = widget.users.where(
        (user) => user['account_status'] == _filter,
      );
    }

    final result = source.toList();
    result.sort(_compareUsers);
    return result;
  }

  int _compareUsers(
    Map<String, dynamic> a,
    Map<String, dynamic> b,
  ) {
    final aLast = a['last_name']?.toString().toLowerCase() ?? '';
    final bLast = b['last_name']?.toString().toLowerCase() ?? '';

    final lastCompare = aLast.compareTo(bLast);
    if (lastCompare != 0) return lastCompare;

    final aFirst = a['first_name']?.toString().toLowerCase() ?? '';
    final bFirst = b['first_name']?.toString().toLowerCase() ?? '';

    return aFirst.compareTo(bFirst);
  }

  Future<void> _openUserDetails(
    Map<String, dynamic> user,
  ) async {
    if (user['account_status'] != 'registered') {
      return;
    }

    final memberId = user['member_id']?.toString();

    if (memberId == null || memberId.isEmpty) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Membro non identificato.'),
        ),
      );
      return;
    }

    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminUserAssignmentsScreen(
          user: user,
          canDeleteAccount: widget.canDeleteAccounts,
        ),
      ),
    );

    if (changed == true && mounted) {
      Navigator.pop(context, true);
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
          'Utenti Remind',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 61,
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                14,
                10,
                14,
                7,
              ),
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
                      'Nessuna persona in questa categoria.',
                      style: TextStyle(
                        color: _secondaryTextColor(context),
                      ),
                    ),
                  )
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      14,
                      5,
                      14,
                      28,
                    ),
                    itemCount: _filtered.length,
                    separatorBuilder: (context, index) {
                      return const SizedBox(height: 9);
                    },
                    itemBuilder: (context, index) {
                      final user = _filtered[index];
                      final canOpen =
                          user['account_status'] == 'registered';

                      return _UserCard(
                        user: user,
                        onTap: canOpen
                            ? () => _openUserDetails(user)
                            : null,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(
    String value,
    String label,
  ) {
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
        backgroundColor: _surfaceColor(context),
        side: BorderSide.none,
        labelStyle: TextStyle(
          color: selected
              ? Colors.white
              : _secondaryTextColor(context),
          fontWeight: selected
              ? FontWeight.w700
              : FontWeight.w500,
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

  String get _memberId =>
      widget.user['member_id']?.toString() ?? '';

  String get _fullName {
    final firstName =
        widget.user['first_name']?.toString() ?? '';
    final lastName =
        widget.user['last_name']?.toString() ?? '';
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
        _error = 'Membro non identificato.';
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
            'assignment_type, title, location, source, state, '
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
      final todayDate = DateTime(
        today.year,
        today.month,
        today.day,
      );

      final rows = List<Map<String, dynamic>>.from(
        result.map(
          (item) => Map<String, dynamic>.from(item),
        ),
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
          fallback:
              'Non è stato possibile caricare i dati. Riprova.',
        );
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = friendlyErrorMessage(
          error,
          fallback:
              'Non è stato possibile caricare i dati. Riprova.',
        );
      });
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
            style: TextStyle(
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(
            'L’account Remind di $_fullName verrà eliminato. '
            'Il membro resterà nella congregazione e potrà '
            'registrarsi nuovamente.',
            style: TextStyle(
              height: 1.45,
              color: _secondaryTextColor(context),
            ),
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
              child: const Text(
                'Elimina',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                ),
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
        body: {
          'member_id': _memberId,
        },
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
          data['error']?.toString() ??
              'Eliminazione non riuscita.',
        );
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Account di $_fullName eliminato.',
          ),
        ),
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
        fallback:
            'Non è stato possibile eliminare l’account. Riprova.',
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _deleting = false;
      });

      showFriendlyErrorSnackBar(
        context,
        error,
        fallback:
            'Non è stato possibile eliminare l’account. Riprova.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = widget.user['email']?.toString();
    final group = widget.user['service_group']?.toString();

    return Scaffold(
      backgroundColor: _pageBackground(context),
      appBar: AppBar(
        backgroundColor: AppColors.purple,
        foregroundColor: Colors.white,
        title: const Text(
          'Incarichi assegnati',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (widget.canDeleteAccount)
            IconButton(
              onPressed: _deleting
                  ? null
                  : _deleteAccount,
              tooltip: 'Elimina account',
              icon: const Icon(
                Icons.delete_outline_rounded,
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _loadAssignments,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(
                16,
                18,
                16,
                30,
              ),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _surfaceColor(context),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _borderColor(context),
                    ),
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
                            if (email != null &&
                                email.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                email,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _secondaryTextColor(context),
                                ),
                              ),
                            ],
                            if (group != null &&
                                group.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Gruppo $group',
                                style: TextStyle(
                                  fontSize: 12,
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
                    text:
                        'Nessun incarico futuro assegnato a questa persona.',
                  )
                else
                  for (var i = 0;
                      i < _assignments.length;
                      i++) ...[
                    _AdminUserAssignmentCard(
                      assignment: _assignments[i],
                      memberId: _memberId,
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

  const _AdminUserAssignmentCard({
    required this.assignment,
    required this.memberId,
  });

  @override
  Widget build(BuildContext context) {
    final type =
        assignment['assignment_type']?.toString().trim() ?? '';
    final title = assignment['title']?.toString().trim();
    final location = assignment['location']?.toString().trim();
    final source = assignment['source']?.toString();
    final primaryId =
        assignment['primary_member_id']?.toString();
    final role = primaryId == memberId
        ? 'Incaricato'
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
      if (endDate != null &&
          !_sameDate(startDate, endDate)) {
        dateText = '${_formatDate(startDate)} – '
            '${_formatDate(endDate)}';
      } else {
        dateText = _formatDate(startDate);
      }
    }

    final normalizedTime =
        time == null || time.isEmpty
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
        border: Border.all(
          color: _borderColor(context),
        ),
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
                      type.isEmpty ? 'Incarico' : type,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (title != null &&
                        title.isNotEmpty) ...[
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _iconSurfaceColor(context),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  role,
                  style: TextStyle(
                    fontSize: 10,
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
              text: source == 'padlet'
                  ? 'Importato da Padlet'
                  : 'Inserito manualmente',
            ),
          ],
        ],
      ),
    );
  }

  bool _sameDate(DateTime a, DateTime b) {
    return a.year == b.year &&
        a.month == b.month &&
        a.day == b.day;
  }
}

class _AdminUserAssignmentInfoRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _AdminUserAssignmentInfoRow({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 15,
          color: _secondaryTextColor(context),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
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
      padding: const EdgeInsets.fromLTRB(
        18,
        26,
        18,
        26,
      ),
      decoration: BoxDecoration(
        color: _surfaceColor(context),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: _borderColor(context),
        ),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 35,
            color: _accentColor(context),
          ),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              height: 1.4,
              color: _secondaryTextColor(context),
            ),
          ),
          if (buttonLabel != null &&
              onPressed != null) ...[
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

  const _UserCard({
    required this.user,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final firstName = user['first_name']?.toString() ?? '';
    final lastName = user['last_name']?.toString() ?? '';
    final fullName = '$lastName $firstName'.trim();
    final status = user['account_status']?.toString() ?? 'unregistered';
    final active = user['is_active_30_days'] == true;
    final email = user['email']?.toString();
    final group = user['service_group']?.toString();
    final lastSeen = _formatDateTime(
      user['last_seen_at']?.toString(),
    );

    String subtitle;

    if (status == 'registered') {
      subtitle = active
          ? 'Registrato · Attivo'
          : 'Registrato · Inattivo';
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
          border: Border.all(
            color: _borderColor(context),
          ),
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
                            fontSize: 11,
                            color: _secondaryTextColor(context),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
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
                        fontSize: 12,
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
                        fontSize: 11,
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



class CreateAssignmentScreen

    extends StatefulWidget {

  final String congregationId;



  final List<Map<String, dynamic>>

      members;



  const CreateAssignmentScreen({

    super.key,

    required this.congregationId,

    required this.members,

  });



  @override

  State<CreateAssignmentScreen>

      createState() =>

          _CreateAssignmentScreenState();

}



class _CreateAssignmentScreenState

    extends State<CreateAssignmentScreen> {

  final SupabaseClient _client =

      Supabase.instance.client;



  final TextEditingController

      _typeController =

      TextEditingController();



  final TextEditingController

      _titleController =

      TextEditingController();



  final TextEditingController

      _durationController =

      TextEditingController(

    text: '10',

  );



  final TextEditingController

      _notesController =

      TextEditingController();



  DateTime _date =

      DateTime.now();



  TimeOfDay? _time;



  Map<String, dynamic>?

      _primaryMember;



  Map<String, dynamic>?

      _assistantMember;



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

    final selected =

        await showDatePicker(

      context: context,

      initialDate: _date,

      firstDate: DateTime.now(),

      lastDate:

          DateTime.now().add(

        const Duration(

          days: 730,

        ),

      ),

    );



    if (selected != null) {

      setState(() {

        _date = selected;

      });

    }

  }



  Future<void> _pickTime() async {

    final selected =

        await showTimePicker(

      context: context,

      initialTime:

          _time ??

              const TimeOfDay(

                hour: 19,

                minute: 0,

              ),

    );



    if (selected != null) {

      setState(() {

        _time = selected;

      });

    }

  }



  Future<Map<String, dynamic>?>

      _selectMember({

    required String title,

    bool allowNone = false,

  }) async {

    return showModalBottomSheet<

        Map<String, dynamic>>(

      context: context,

      backgroundColor:

          _surfaceColor(context),

      isScrollControlled: true,

      builder: (

        context,

      ) {

        return SafeArea(

          child: SizedBox(

            height:

                MediaQuery.of(

                      context,

                    ).size.height *

                    0.72,

            child: Column(

              children: [

                Padding(

                  padding:

                      const EdgeInsets

                          .fromLTRB(

                    18,

                    17,

                    10,

                    8,

                  ),

                  child: Row(

                    children: [

                      Expanded(

                        child: Text(

                          title,

                          style:

                              const TextStyle(

                            fontSize: 20,

                            fontWeight:

                                FontWeight

                                    .w800,

                          ),

                        ),

                      ),

                      IconButton(

                        onPressed: () {

                          Navigator.pop(

                            context,

                          );

                        },

                        icon: const Icon(

                          Icons

                              .close_rounded,

                        ),

                      ),

                    ],

                  ),

                ),

                if (allowNone)

                  ListTile(

                    leading: const Icon(

                      Icons

                          .remove_circle_outline,

                    ),

                    title: const Text(

                      'Nessun assistente',

                    ),

                    onTap: () {

                      Navigator.pop(

                        context,

                        <String,

                            dynamic>{},

                      );

                    },

                  ),

                Expanded(

                  child: ListView.builder(

                    itemCount:

                        widget.members

                            .length,

                    itemBuilder: (

                      context,

                      index,

                    ) {

                      final member =

                          widget.members[

                              index];



                      final firstName =

                          member[

                                      'first_name']

                                  ?.toString() ??

                              '';



                      final lastName =

                          member[

                                      'last_name']

                                  ?.toString() ??

                              '';



                      final fullName =

                          '$firstName $lastName'

                              .trim();



                      final group =

                          member[

                              'service_group'];



                      return ListTile(

                        title: Text(

                          fullName,

                        ),

                        subtitle:

                            group == null

                                ? null

                                : Text(

                                    'Gruppo $group',

                                  ),

                        onTap: () {

                          Navigator.pop(

                            context,

                            member,

                          );

                        },

                      );

                    },

                  ),

                ),

              ],

            ),

          ),

        );

      },

    );

  }



  Future<void> _save() async {

    FocusScope.of(context)

        .unfocus();



    final type =

        _typeController.text

            .trim();



    final title =

        _titleController.text

            .trim();



    final duration =

        int.tryParse(

      _durationController.text

          .trim(),

    );



    if (type.isEmpty ||

        _primaryMember == null) {

      setState(() {

        _error =

            'Inserisci il tipo di incarico e seleziona l’incaricato.';

      });



      return;

    }



    setState(() {

      _saving = true;

      _error = null;

    });



    try {

      final date =

          '${_date.year.toString().padLeft(4, '0')}-'

          '${_date.month.toString().padLeft(2, '0')}-'

          '${_date.day.toString().padLeft(2, '0')}';



      String? time;



      if (_time != null) {

        time =

            '${_time!.hour.toString().padLeft(2, '0')}:'

            '${_time!.minute.toString().padLeft(2, '0')}:00';

      }



      final assistantId =

          _assistantMember == null ||

                  _assistantMember!

                      .isEmpty

              ? null

              : _assistantMember![

                  'id'];



      await _client

          .from('assignments')

          .insert(

        {

          'congregation_id':

              widget

                  .congregationId,



          'assignment_date':

              date,



          'start_time':

              time,



          'duration_minutes':

              duration,



          'assignment_type':

              type,



          'title':

              title.isEmpty

                  ? null

                  : title,



          'primary_member_id':

              _primaryMember![

                  'id'],



          'assistant_member_id':

              assistantId,



          'state':

              'active',



          'source':

              'manual',



          'notes':

              _notesController

                      .text

                      .trim()

                      .isEmpty

                  ? null

                  : _notesController

                      .text

                      .trim(),

        },

      );



      if (!mounted) return;



      Navigator.pop(

        context,

        true,

      );

    } on PostgrestException catch (

        error) {

      if (!mounted) return;



      setState(() {

        _saving = false;

        _error = friendlyErrorMessage(
          error,
          fallback:
              'Non è stato possibile salvare l’incarico. Riprova.',
        );

      });

    } catch (_) {

      if (!mounted) return;



      setState(() {

        _saving = false;



        _error =

            'Non è stato possibile salvare l’incarico.';

      });

    }

  }



  String? _memberName(

    Map<String, dynamic>?

        member,

  ) {

    if (member == null ||

        member.isEmpty) {

      return null;

    }



    final firstName =

        member['first_name']

                ?.toString() ??

            '';



    final lastName =

        member['last_name']

                ?.toString() ??

            '';



    return '$firstName $lastName'

        .trim();

  }



  @override

  Widget build(BuildContext context) {

    final primaryName =

        _memberName(

      _primaryMember,

    );



    final String assistantName;



    if (_assistantMember == null ||

        _assistantMember!.isEmpty) {

      assistantName =

          'Nessuno';

    } else {

      assistantName =

          _memberName(

            _assistantMember,

          ) ??

          'Nessuno';

    }



    return Scaffold(

      backgroundColor:

          _pageBackground(context),

      appBar: AppBar(

        backgroundColor:

            AppColors.purple,

        foregroundColor:

            Colors.white,

        title: const Text(

          'Nuovo incarico',

          style: TextStyle(

            fontWeight:

                FontWeight.w700,

          ),

        ),

      ),

      body: ListView(

        physics:

            const BouncingScrollPhysics(),

        padding: const EdgeInsets.fromLTRB(

          18,

          18,

          18,

          30,

        ),

        children: [

          _fieldLabel(

            'Data',

          ),



          _selector(

            text:

                _formatDate(

              _date,

            ),

            icon: Icons

                .calendar_today_outlined,

            onTap:

                _pickDate,

          ),



          const SizedBox(height: 15),



          _fieldLabel(

            'Ora',

          ),



          _selector(

            text: _time == null

                ? 'Nessun orario'

                : _time!.format(

                    context,

                  ),

            icon:

                Icons.schedule_outlined,

            onTap:

                _pickTime,

          ),



          const SizedBox(height: 15),



          _fieldLabel(

            'Tipo incarico',

          ),



          TextField(

            controller:

                _typeController,

            decoration:

                _inputDecoration(

              'Es. Lettura biblica',

            ),

          ),



          const SizedBox(height: 15),



          _fieldLabel(

            'Titolo',

          ),



          TextField(

            controller:

                _titleController,

            decoration:

                _inputDecoration(

              'Titolo facoltativo',

            ),

          ),



          const SizedBox(height: 15),



          _fieldLabel(

            'Durata in minuti',

          ),



          TextField(

            controller:

                _durationController,

            keyboardType:

                TextInputType.number,

            decoration:

                _inputDecoration(

              '10',

            ),

          ),



          const SizedBox(height: 15),



          _fieldLabel(

            'Incaricato',

          ),



          _selector(

            text: primaryName ??

                'Seleziona membro',

            icon: Icons

                .person_outline_rounded,

            onTap: () async {

              final member =

                  await _selectMember(

                title:

                    'Seleziona incaricato',

              );



              if (member != null &&

                  mounted) {

                setState(() {

                  _primaryMember =

                      member;

                });

              }

            },

          ),



          const SizedBox(height: 15),



          _fieldLabel(

            'Assistente',

          ),



          _selector(

            text:

                assistantName,

            icon: Icons

                .person_add_alt_outlined,

            onTap: () async {

              final member =

                  await _selectMember(

                title:

                    'Seleziona assistente',

                allowNone:

                    true,

              );



              if (member != null &&

                  mounted) {

                setState(() {

                  _assistantMember =

                      member;

                });

              }

            },

          ),



          const SizedBox(height: 15),



          _fieldLabel(

            'Note',

          ),



          TextField(

            controller:

                _notesController,

            maxLines: 3,

            decoration:

                _inputDecoration(

              'Note facoltative',

            ),

          ),



          if (_error != null) ...[

            const SizedBox(height: 11),

            Text(

              _error!,

              style: TextStyle(

                color:

                    _accentColor(context),

                fontSize: 12,

              ),

            ),

          ],



          const SizedBox(height: 25),



          SizedBox(

            height: 54,

            child: FilledButton(

              onPressed:

                  _saving ? null : _save,

              style:

                  FilledButton.styleFrom(

                backgroundColor:

                    AppColors.buttonPurple,

                foregroundColor:

                    Colors.white,

                shape:

                    RoundedRectangleBorder(

                  borderRadius:

                      BorderRadius.circular(

                    17,

                  ),

                ),

              ),

              child: _saving

                  ? const SizedBox(

                      width: 22,

                      height: 22,

                      child:

                          CircularProgressIndicator(

                        strokeWidth: 2,

                        color: Colors.white,

                      ),

                    )

                  : const Text(

                      'Salva incarico',

                      style: TextStyle(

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



  Widget _fieldLabel(

    String text,

  ) {

    return Padding(

      padding: const EdgeInsets.only(

        bottom: 7,

      ),

      child: Text(

        text,

        style: TextStyle(

          fontSize: 13,

          fontWeight:

              FontWeight.w600,

          color:

              _secondaryTextColor(context),

        ),

      ),

    );

  }



  Widget _selector({

    required String text,

    required IconData icon,

    required VoidCallback onTap,

  }) {

    return InkWell(

      onTap: onTap,

      borderRadius:

          BorderRadius.circular(

        16,

      ),

      child: Container(

        padding:

            const EdgeInsets.symmetric(

          horizontal: 15,

          vertical: 16,

        ),

        decoration: BoxDecoration(

          color: _surfaceColor(context),

          borderRadius:

              BorderRadius.circular(

            16,

          ),

        ),

        child: Row(

          children: [

            Icon(

              icon,

              color:

                  _accentColor(context),

            ),

            const SizedBox(width: 10),

            Expanded(

              child: Text(

                text,

              ),

            ),

            Icon(

              Icons

                  .chevron_right_rounded,

              color:

                  _secondaryTextColor(context),

            ),

          ],

        ),

      ),

    );

  }



  InputDecoration _inputDecoration(

    String hint,

  ) {

    return InputDecoration(

      hintText: hint,

      filled: true,

      fillColor:

          _surfaceColor(context),

      border: OutlineInputBorder(

        borderRadius:

            BorderRadius.circular(

          16,

        ),

        borderSide:

            BorderSide.none,

      ),

    );

  }

}



// =========================================================

// COMPONENTI DASHBOARD

// =========================================================



class _StatCard

    extends StatelessWidget {

  final String label;

  final int value;

  final IconData icon;



  const _StatCard({

    required this.label,

    required this.value,

    required this.icon,

  });



  @override

  Widget build(BuildContext context) {

    return Container(

      padding: const EdgeInsets.all(

        14,

      ),

      decoration: BoxDecoration(

        color: _surfaceColor(context),

        borderRadius:

            BorderRadius.circular(

          17,

        ),

        border: Border.all(

          color: _borderColor(context),

        ),

      ),

      child: Column(

        crossAxisAlignment:

            CrossAxisAlignment.start,

        children: [

          Icon(

            icon,

            size: 20,

            color: _accentColor(context),

          ),

          const SizedBox(height: 10),

          Text(

            value.toString(),

            style: const TextStyle(

              fontSize: 25,

              fontWeight:

                  FontWeight.w800,

            ),

          ),

          const SizedBox(height: 3),

          Text(

            label,

            style: TextStyle(

              fontSize: 11,

              color:

                  _secondaryTextColor(context),

            ),

          ),

        ],

      ),

    );

  }

}



class _ActionCard

    extends StatelessWidget {

  final IconData icon;

  final String title;

  final String subtitle;

  final VoidCallback onTap;



  const _ActionCard({

    required this.icon,

    required this.title,

    required this.subtitle,

    required this.onTap,

  });



  @override

  Widget build(BuildContext context) {

    return InkWell(

      onTap: onTap,

      borderRadius:

          BorderRadius.circular(

        18,

      ),

      child: Container(

        padding: const EdgeInsets.all(

          15,

        ),

        decoration: BoxDecoration(

          color: _surfaceColor(context),

          borderRadius:

              BorderRadius.circular(

            18,

          ),

          border: Border.all(

            color: _borderColor(context),

          ),

        ),

        child: Row(

          children: [

            Container(

              width: 44,

              height: 44,

              decoration: BoxDecoration(

                color: _softPurpleSurface(context),

                borderRadius:

                    BorderRadius.circular(

                  14,

                ),

              ),

              child: Icon(

                icon,

                color:

                    _accentColor(context),

              ),

            ),

            const SizedBox(width: 13),

            Expanded(

              child: Column(

                crossAxisAlignment:

                    CrossAxisAlignment.start,

                children: [

                  Text(

                    title,

                    style: const TextStyle(

                      fontSize: 16,

                      fontWeight:

                          FontWeight.w700,

                    ),

                  ),

                  const SizedBox(height: 4),

                  Text(

                    subtitle,

                    style: TextStyle(

                      fontSize: 12,

                      height: 1.35,

                      color: _secondaryTextColor(context),

                    ),

                  ),

                ],

              ),

            ),

            Icon(

              Icons.chevron_right_rounded,

              color:

                  _secondaryTextColor(context),

            ),

          ],

        ),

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

  Widget build(BuildContext context) {

    return Text(

      text,

      style: const TextStyle(

        fontSize: 18,

        fontWeight:

            FontWeight.w800,

      ),

    );

  }

}



class _InfoBox

    extends StatelessWidget {

  final String text;



  const _InfoBox({

    required this.text,

  });



  @override

  Widget build(BuildContext context) {

    return Container(

      padding: const EdgeInsets.all(

        13,

      ),

      decoration: BoxDecoration(

        color: _surfaceColor(context),

        borderRadius:

            BorderRadius.circular(

          15,

        ),

      ),

      child: Row(

        children: [

          Icon(

            Icons.info_outline_rounded,

            size: 18,

            color:

                _accentColor(context),

          ),

          const SizedBox(width: 9),

          Expanded(

            child: Text(

              text,

              style: TextStyle(

                fontSize: 12,

                color: _secondaryTextColor(context),

              ),

            ),

          ),

        ],

      ),

    );

  }

}



String _formatDate(

  DateTime date,

) {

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



String? _formatDateTime(

  String? value,

) {

  if (value == null ||

      value.isEmpty) {

    return null;

  }



  final date =

      DateTime.tryParse(

    value,

  )?.toLocal();



  if (date == null) {

    return null;

  }



  final day =

      date.day

          .toString()

          .padLeft(

            2,

            '0',

          );



  final month =

      date.month

          .toString()

          .padLeft(

            2,

            '0',

          );



  final year =

      date.year.toString();



  final hour =

      date.hour

          .toString()

          .padLeft(

            2,

            '0',

          );



  final minute =

      date.minute

          .toString()

          .padLeft(

            2,

            '0',

          );



  return '$day/$month/$year · $hour:$minute';

}