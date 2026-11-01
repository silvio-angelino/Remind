import 'package:flutter/material.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../state/app_state.dart';

import '../theme/app_colors.dart';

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

Color _infoSurfaceColor(BuildContext context) =>

    _isDarkTheme(context)

        ? const Color(0xFF29242E)

        : const Color(0xFFF5EFF8);

Color _infoTextColor(BuildContext context) =>

    _isDarkTheme(context)

        ? const Color(0xFFD9D2DE)

        : const Color(0xFF413B45);

InputDecoration _adaptiveFieldDecoration(

  BuildContext context, {

  required String hint,

}) {

  final border = OutlineInputBorder(

    borderRadius: BorderRadius.circular(16),

    borderSide: BorderSide(color: _borderColor(context)),

  );

  return InputDecoration(

    hintText: hint,

    hintStyle: TextStyle(color: _secondaryTextColor(context)),

    filled: true,

    fillColor: _surfaceAltColor(context),

    contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),

    border: border,

    enabledBorder: border,

    focusedBorder: OutlineInputBorder(

      borderRadius: BorderRadius.circular(16),

      borderSide: BorderSide(color: _accentColor(context), width: 1.2),

    ),

  );

}

class AccountDetailsScreen extends StatefulWidget {

  const AccountDetailsScreen({super.key});

  @override

  State<AccountDetailsScreen> createState() => _AccountDetailsScreenState();

}

class _AccountDetailsScreenState extends State<AccountDetailsScreen> {

  final SupabaseClient _client = Supabase.instance.client;

  bool _loadingRequest = true;

  Map<String, dynamic>? _pendingRequest;

  @override

  void initState() {

    super.initState();

    _loadPendingRequest();

  }

  Future<void> _loadPendingRequest() async {

    final user = _client.auth.currentUser;

    if (user == null) {

      if (mounted) {

        setState(() {

          _loadingRequest = false;

          _pendingRequest = null;

        });

      }

      return;

    }

    try {

      final result = await _client

          .from('profile_change_requests')

          .select(

            'id, requested_first_name, requested_last_name, requested_email, requested_at, status',

          )

          .eq('auth_user_id', user.id)

          .eq('status', 'pending')

          .maybeSingle();

      if (!mounted) return;

      setState(() {

        _pendingRequest = result == null

            ? null

            : Map<String, dynamic>.from(result);

        _loadingRequest = false;

      });

    } catch (_) {

      if (!mounted) return;

      setState(() {

        _pendingRequest = null;

        _loadingRequest = false;

      });

    }

  }

  Future<void> _openEditRequest(AppState state) async {

    final changed = await Navigator.of(context).push<bool>(

      MaterialPageRoute(

        builder: (_) => ProfileChangeRequestScreen(

          initialName:

              _pendingRequest?['requested_first_name']?.toString() ?? state.name,

          initialSurname:

              _pendingRequest?['requested_last_name']?.toString() ?? state.surname,

          initialEmail:

              _pendingRequest?['requested_email']?.toString() ?? state.email,

          editingPendingRequest: _pendingRequest != null,

        ),

      ),

    );

    if (changed == true) {

      await _loadPendingRequest();

    }

  }

  @override

  Widget build(BuildContext context) {

    final state = AppScope.of(context);

    final reminderCount = [

      state.notify7Days,

      state.notify1Day,

      state.notifySameDay,

    ].where((value) => value).length;

    return Scaffold(

      backgroundColor: _pageBackground(context),

      appBar: AppBar(

        backgroundColor: AppColors.purple,

        foregroundColor: Colors.white,

        title: const Text(

          'Il mio account',

          style: TextStyle(fontWeight: FontWeight.w800),

        ),

      ),

      body: SafeArea(

        top: false,

        child: RefreshIndicator(

          onRefresh: _loadPendingRequest,

          child: ListView(

            physics: const AlwaysScrollableScrollPhysics(

              parent: BouncingScrollPhysics(),

            ),

            padding: const EdgeInsets.fromLTRB(22, 24, 22, 38),

            children: [

              _IdentityHeader(state: state),

              const SizedBox(height: 24),

              const _SectionTitle('Dati personali'),

              const SizedBox(height: 10),

              _AdaptiveCard(

                padding: const EdgeInsets.symmetric(

                  horizontal: 16,

                  vertical: 4,

                ),

                child: Column(

                  children: [

                    _DetailRow(

                      icon: Icons.badge_outlined,

                      label: 'Nome e cognome',

                      value: state.fullName,

                    ),

                    Divider(height: 1, color: _dividerColor(context)),

                    _DetailRow(

                      icon: Icons.mail_outline_rounded,

                      label: 'E-mail',

                      value: state.email.isEmpty ? 'Non disponibile' : state.email,

                    ),

                    Divider(height: 1, color: _dividerColor(context)),

                    _DetailRow(

                      icon: Icons.groups_outlined,

                      label: 'Congregazione',

                      value: state.congregation,

                    ),

                    Divider(height: 1, color: _dividerColor(context)),

                    _DetailRow(

                      icon: Icons.verified_user_outlined,

                      label: 'Tipo di profilo',

                      value: _roleLabel(state.role),

                    ),

                  ],

                ),

              ),

              const SizedBox(height: 13),

              SizedBox(

                width: double.infinity,

                height: 52,

                child: FilledButton.icon(

                  onPressed: _loadingRequest ? null : () => _openEditRequest(state),

                  style: FilledButton.styleFrom(

                    backgroundColor: AppColors.buttonPurple,

                    foregroundColor: Colors.white,

                    shape: RoundedRectangleBorder(

                      borderRadius: BorderRadius.circular(16),

                    ),

                  ),

                  icon: const Icon(Icons.edit_outlined, size: 19),

                  label: Text(

                    _pendingRequest == null

                        ? 'Richiedi modifica dati'

                        : 'Modifica richiesta',

                    style: const TextStyle(fontWeight: FontWeight.w700),

                  ),

                ),

              ),

              if (_loadingRequest) ...[

                const SizedBox(height: 24),

                const Center(

                  child: SizedBox(

                    width: 22,

                    height: 22,

                    child: CircularProgressIndicator(strokeWidth: 2),

                  ),

                ),

              ] else if (_pendingRequest != null) ...[

                const SizedBox(height: 24),

                _PendingRequestCard(request: _pendingRequest!),

              ],

              const SizedBox(height: 28),

              const _SectionTitle('Il tuo Remind'),

              const SizedBox(height: 10),

              Row(

                children: [

                  Expanded(

                    child: _StatCard(

                      icon: Icons.event_available_outlined,

                      value: state.upcomingAssignments.length,

                      label: 'Incarichi',

                    ),

                  ),

                  const SizedBox(width: 10),

                  Expanded(

                    child: _StatCard(

                      icon: Icons.bookmark_outline_rounded,

                      value: state.upcomingPersonalEvents.length,

                      label: 'Personali',

                    ),

                  ),

                  const SizedBox(width: 10),

                  Expanded(

                    child: _StatCard(

                      icon: Icons.notifications_none_rounded,

                      value: reminderCount,

                      label: 'Avvisi',

                    ),

                  ),

                ],

              ),

            ],

          ),

        ),

      ),

    );

  }

}

class ProfileChangeRequestScreen extends StatefulWidget {

  final String initialName;

  final String initialSurname;

  final String initialEmail;

  final bool editingPendingRequest;

  const ProfileChangeRequestScreen({

    super.key,

    required this.initialName,

    required this.initialSurname,

    required this.initialEmail,

    required this.editingPendingRequest,

  });

  @override

  State<ProfileChangeRequestScreen> createState() =>

      _ProfileChangeRequestScreenState();

}

class _ProfileChangeRequestScreenState

    extends State<ProfileChangeRequestScreen> {

  late final TextEditingController _name;

  late final TextEditingController _surname;

  late final TextEditingController _email;

  bool _saving = false;

  String? _error;

  @override

  void initState() {

    super.initState();

    _name = TextEditingController(text: widget.initialName);

    _surname = TextEditingController(text: widget.initialSurname);

    _email = TextEditingController(text: widget.initialEmail);

  }

  @override

  void dispose() {

    _name.dispose();

    _surname.dispose();

    _email.dispose();

    super.dispose();

  }

  bool _validEmail(String value) {

    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value);

  }

  Future<void> _submit() async {

    FocusScope.of(context).unfocus();

    final name = _name.text.trim();

    final surname = _surname.text.trim();

    final email = _email.text.trim().toLowerCase();

    if (name.length < 2 || surname.length < 2 || !_validEmail(email)) {

      setState(() {

        _error = 'Controlla nome, cognome e indirizzo e-mail.';

      });

      return;

    }

    setState(() {

      _saving = true;

      _error = null;

    });

    try {

      await Supabase.instance.client.rpc(

        'remind_request_profile_change_v1',

        params: {

          'p_first_name': name,

          'p_last_name': surname,

          'p_email': email,

        },

      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(

        const SnackBar(

          content: Text('Richiesta inviata all’amministratore.'),

        ),

      );

      Navigator.pop(context, true);

    } catch (error) {

      if (!mounted) return;

      setState(() {

        _saving = false;

        _error = error

            .toString()

            .replaceFirst('PostgrestException(message: ', '')

            .replaceFirst('Exception: ', '');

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

        title: Text(

          widget.editingPendingRequest

              ? 'Modifica richiesta'

              : 'Modifica i tuoi dati',

          style: const TextStyle(fontWeight: FontWeight.w800),

        ),

      ),

      body: SafeArea(

        top: false,

        child: SingleChildScrollView(

          physics: const BouncingScrollPhysics(),

          padding: const EdgeInsets.fromLTRB(22, 24, 22, 34),

          child: Column(

            crossAxisAlignment: CrossAxisAlignment.start,

            children: [

              Container(

                width: double.infinity,

                padding: const EdgeInsets.all(15),

                decoration: BoxDecoration(

                  color: _infoSurfaceColor(context),

                  borderRadius: BorderRadius.circular(17),

                  border: Border.all(

                    color: _accentColor(context).withValues(alpha: 0.18),

                  ),

                ),

                child: Row(

                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [

                    Icon(

                      Icons.admin_panel_settings_outlined,

                      size: 20,

                      color: _accentColor(context),

                    ),

                    const SizedBox(width: 11),

                    Expanded(

                      child: Text(

                        'La modifica non sarà immediata. Un amministratore dovrà controllarla e approvarla.',

                        style: TextStyle(

                          fontSize: 13,

                          height: 1.4,

                          color: _infoTextColor(context),

                        ),

                      ),

                    ),

                  ],

                ),

              ),

              const SizedBox(height: 24),

              const _AdaptiveFieldLabel('Nome'),

              TextField(

                controller: _name,

                textCapitalization: TextCapitalization.words,

                decoration: _adaptiveFieldDecoration(context, hint: 'Nome'),

              ),

              const SizedBox(height: 16),

              const _AdaptiveFieldLabel('Cognome'),

              TextField(

                controller: _surname,

                textCapitalization: TextCapitalization.words,

                decoration: _adaptiveFieldDecoration(context, hint: 'Cognome'),

              ),

              const SizedBox(height: 16),

              const _AdaptiveFieldLabel('Indirizzo e-mail'),

              TextField(

                controller: _email,

                keyboardType: TextInputType.emailAddress,

                autocorrect: false,

                enableSuggestions: false,

                decoration: _adaptiveFieldDecoration(context, hint: 'nome@email.it'),

              ),

              if (_error != null) ...[

                const SizedBox(height: 12),

                Text(

                  _error!,

                  style: TextStyle(

                    fontSize: 12.5,

                    height: 1.4,

                    color: _accentColor(context),

                  ),

                ),

              ],

              const SizedBox(height: 28),

              SizedBox(

                width: double.infinity,

                height: 54,

                child: FilledButton(

                  onPressed: _saving ? null : _submit,

                  style: FilledButton.styleFrom(

                    backgroundColor: AppColors.buttonPurple,

                    foregroundColor: Colors.white,

                    shape: RoundedRectangleBorder(

                      borderRadius: BorderRadius.circular(17),

                    ),

                  ),

                  child: _saving

                      ? const SizedBox(

                          width: 21,

                          height: 21,

                          child: CircularProgressIndicator(

                            strokeWidth: 2,

                            color: Colors.white,

                          ),

                        )

                      : const Text(

                          'Invia per approvazione',

                          style: TextStyle(fontWeight: FontWeight.w700),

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

class _IdentityHeader extends StatelessWidget {

  final AppState state;

  const _IdentityHeader({required this.state});

  @override

  Widget build(BuildContext context) {

    final initials =

        '${state.name.isNotEmpty ? state.name[0] : ''}${state.surname.isNotEmpty ? state.surname[0] : ''}'

            .toUpperCase();

    return Row(

      children: [

        Container(

          width: 58,

          height: 58,

          alignment: Alignment.center,

          decoration: BoxDecoration(

            color: AppColors.buttonPurple,

            borderRadius: BorderRadius.circular(19),

          ),

          child: Text(

            initials,

            style: const TextStyle(

              fontSize: 19,

              fontWeight: FontWeight.w800,

              color: Colors.white,

            ),

          ),

        ),

        const SizedBox(width: 14),

        Expanded(

          child: Column(

            crossAxisAlignment: CrossAxisAlignment.start,

            children: [

              Text(

                state.fullName,

                style: const TextStyle(

                  fontSize: 22,

                  fontWeight: FontWeight.w800,

                  letterSpacing: -0.3,

                ),

              ),

              const SizedBox(height: 4),

              Text(

                state.email,

                maxLines: 1,

                overflow: TextOverflow.ellipsis,

                style: TextStyle(

                  fontSize: 13,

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

class _PendingRequestCard extends StatelessWidget {

  final Map<String, dynamic> request;

  const _PendingRequestCard({required this.request});

  @override

  Widget build(BuildContext context) {

    final requestedAt = DateTime.tryParse(

      request['requested_at']?.toString() ?? '',

    )?.toLocal();

    final dateLabel = requestedAt == null

        ? null

        : '${requestedAt.day.toString().padLeft(2, '0')}/'

            '${requestedAt.month.toString().padLeft(2, '0')}/'

            '${requestedAt.year}';

    return Container(

      width: double.infinity,

      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(

        color: _infoSurfaceColor(context),

        borderRadius: BorderRadius.circular(19),

        border: Border.all(

          color: _accentColor(context).withValues(alpha: 0.18),

        ),

      ),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          Row(

            children: [

              Icon(

                Icons.schedule_rounded,

                size: 19,

                color: _accentColor(context),

              ),

              const SizedBox(width: 9),

              const Expanded(

                child: Text(

                  'Modifica in attesa di approvazione',

                  style: TextStyle(

                    fontSize: 14,

                    fontWeight: FontWeight.w700,

                  ),

                ),

              ),

            ],

          ),

          const SizedBox(height: 12),

          Text(

            '${request['requested_first_name'] ?? ''} '

            '${request['requested_last_name'] ?? ''}'.trim(),

            style: const TextStyle(

              fontSize: 14,

              fontWeight: FontWeight.w600,

            ),

          ),

          const SizedBox(height: 3),

          Text(

            request['requested_email']?.toString() ?? '',

            style: TextStyle(

              fontSize: 12.5,

              color: _secondaryTextColor(context),

            ),

          ),

          if (dateLabel != null) ...[

            const SizedBox(height: 9),

            Text(

              'Richiesta inviata il $dateLabel',

              style: TextStyle(

                fontSize: 11.5,

                color: _secondaryTextColor(context),

              ),

            ),

          ],

        ],

      ),

    );

  }

}

class _DetailRow extends StatelessWidget {

  final IconData icon;

  final String label;

  final String value;

  const _DetailRow({

    required this.icon,

    required this.label,

    required this.value,

  });

  @override

  Widget build(BuildContext context) {

    return Padding(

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

                  label,

                  style: TextStyle(

                    fontSize: 11.5,

                    color: _secondaryTextColor(context),

                  ),

                ),

                const SizedBox(height: 3),

                Text(

                  value,

                  style: const TextStyle(

                    fontSize: 14.5,

                    fontWeight: FontWeight.w600,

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

class _StatCard extends StatelessWidget {

  final IconData icon;

  final int value;

  final String label;

  const _StatCard({

    required this.icon,

    required this.value,

    required this.label,

  });

  @override

  Widget build(BuildContext context) {

    return Container(

      padding: const EdgeInsets.fromLTRB(12, 13, 10, 12),

      decoration: BoxDecoration(

        color: _surfaceColor(context),

        borderRadius: BorderRadius.circular(17),

        border: Border.all(color: _borderColor(context)),

      ),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          Icon(

            icon,

            size: 19,

            color: _accentColor(context),

          ),

          const SizedBox(height: 10),

          Text(

            '$value',

            style: const TextStyle(

              fontSize: 20,

              fontWeight: FontWeight.w800,

            ),

          ),

          const SizedBox(height: 2),

          Text(

            label,

            maxLines: 1,

            overflow: TextOverflow.ellipsis,

            style: TextStyle(

              fontSize: 11,

              color: _secondaryTextColor(context),

            ),

          ),

        ],

      ),

    );

  }

}

class _SectionTitle extends StatelessWidget {

  final String text;

  const _SectionTitle(this.text);

  @override

  Widget build(BuildContext context) {

    return Text(

      text,

      style: const TextStyle(

        fontSize: 18,

        fontWeight: FontWeight.w800,

        letterSpacing: -0.15,

      ),

    );

  }

}

class _AdaptiveFieldLabel extends StatelessWidget {

  final String text;

  const _AdaptiveFieldLabel(this.text);

  @override

  Widget build(BuildContext context) {

    return Padding(

      padding: const EdgeInsets.only(bottom: 7),

      child: Text(

        text,

        style: TextStyle(

          fontSize: 13,

          fontWeight: FontWeight.w700,

          color: _secondaryTextColor(context),

        ),

      ),

    );

  }

}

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

        borderRadius: BorderRadius.circular(18),

        border: Border.all(color: _borderColor(context)),

      ),

      child: child,

    );

  }

}

String _roleLabel(String role) {

  switch (role) {

    case 'admin':

      return 'Amministratore';

    case 'responsible':

      return 'Responsabile';

    default:

      return 'Membro';

  }

}
