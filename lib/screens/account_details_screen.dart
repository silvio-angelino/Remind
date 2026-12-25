import 'package:flutter/material.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../state/app_state.dart';

import '../theme/app_colors.dart';
import '../widgets/common.dart';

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

InputDecoration _adaptiveFieldDecoration(
  BuildContext context, {
  required String hint,
}) {
  OutlineInputBorder outline(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: width),
  );

  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: _secondaryTextColor(context)),
    filled: true,
    fillColor: _surfaceColor(context),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    border: outline(Colors.transparent, 0),
    enabledBorder: outline(Colors.transparent, 0),
    focusedBorder: outline(_accentColor(context), 1.5),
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

  /// L'ultima richiesta già esaminata, se è recente: com'è andata.
  Map<String, dynamic>? _reviewedRequest;

  @override
  void initState() {
    super.initState();

    _loadPendingRequest();
  }

  Future<void> _loadPendingRequest() async {
    final user = _client.auth.currentUser;
    Map<String, dynamic>? latest;

    if (user != null) {
      try {
        // L'ultima richiesta: quella in attesa, oppure (se non ce n'è una)
        // quella a cui il responsabile ha già risposto.
        latest = await _client
            .from('profile_change_requests')
            .select(
              'requested_first_name, requested_last_name, requested_email, '
              'requested_at, status, reason, reviewed_at',
            )
            .eq('auth_user_id', user.id)
            .inFilter('status', ['pending', 'approved', 'rejected'])
            .order('requested_at', ascending: false)
            .limit(1)
            .maybeSingle();
      } catch (_) {
        // Restano i dati dell'account: la richiesta si vedrà più tardi.
      }
    }

    if (!mounted) return;

    final pending = latest?['status'] == 'pending';
    final reviewedAt = DateTime.tryParse(
      latest?['reviewed_at']?.toString() ?? '',
    );
    final recent =
        reviewedAt != null &&
        DateTime.now().difference(reviewedAt) < const Duration(days: 14);

    setState(() {
      _pendingRequest = pending ? latest : null;
      _reviewedRequest = !pending && recent ? latest : null;
      _loadingRequest = false;
    });
  }

  Future<void> _openEditRequest(AppState state) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProfileChangeRequestScreen(
          initialName:
              _pendingRequest?['requested_first_name']?.toString() ??
              state.name,

          initialSurname:
              _pendingRequest?['requested_last_name']?.toString() ??
              state.surname,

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

    return Scaffold(
      backgroundColor: _pageBackground(context),

      body: HeaderSafeArea(
        child: HeaderScrollView(
          onRefresh: () async {
            await Future.wait([
              _loadPendingRequest(),
              state.loadCurrentUserData(),
            ]);
          },
          header: PageHeader(
            title: 'Il mio account',
            onBack: () => Navigator.of(context).pop(),
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 38),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _IdentityHeader(state: state),
                const SizedBox(height: 26),
                GroupedSection(
                  title: 'Dati personali',
                  dividerIndent: GroupedRow.iconIndent,
                  children: [
                    _DetailRow(
                      icon: Icons.badge_outlined,
                      label: 'Nome e cognome',
                      value: state.fullName,
                    ),
                    _DetailRow(
                      icon: Icons.mail_outline_rounded,
                      label: 'E-mail',
                      value: state.email.isEmpty
                          ? 'Non disponibile'
                          : state.email,
                    ),
                    _DetailRow(
                      icon: Icons.groups_outlined,
                      label: 'Congregazione',
                      value: state.congregation,
                    ),
                    _DetailRow(
                      icon: Icons.verified_user_outlined,
                      label: 'Tipo di profilo',
                      value: _roleLabel(state.role),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _loadingRequest
                        ? null
                        : () => _openEditRequest(state),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.buttonPurple,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(kCardRadius),
                      ),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 19),
                    label: Text(
                      _pendingRequest == null
                          ? 'Richiedi modifica dati'
                          : 'Modifica richiesta',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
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
                  _RequestCard(request: _pendingRequest!),
                ] else if (_reviewedRequest != null) ...[
                  const SizedBox(height: 24),
                  _RequestCard(request: _reviewedRequest!),
                ],
              ],
            ),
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
    closeKeyboard();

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
        const SnackBar(content: Text('Richiesta inviata al responsabile.')),
      );
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _saving = false;

        _error = friendlyErrorMessage(
          error,
          fallback: 'Non è stato possibile inviare la richiesta. Riprova.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return HeaderPage(
      backgroundColor: _pageBackground(context),
      title: widget.editingPendingRequest
          ? 'Modifica richiesta'
          : 'Modifica i tuoi dati',

      body: SafeArea(
        top: false,

        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),

          padding: const EdgeInsets.fromLTRB(22, 24, 22, 34),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              const FootnoteText(
                'La modifica non è immediata: il responsabile la controlla e la approva.',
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

                decoration: _adaptiveFieldDecoration(
                  context,
                  hint: 'nome@email.it',
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 12),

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

              const SizedBox(height: 28),

              PrimaryButton(
                text: 'Invia per approvazione',
                loading: _saving,
                onPressed: _submit,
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

            shape: BoxShape.circle,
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

                  fontWeight: FontWeight.w700,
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

/// La richiesta di modifica: in attesa, oppure com'è andata.
class _RequestCard extends StatelessWidget {
  final Map<String, dynamic> request;

  const _RequestCard({required this.request});

  static String? _dateLabel(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    return date == null
        ? null
        : '${date.day.toString().padLeft(2, '0')}/'
              '${date.month.toString().padLeft(2, '0')}/'
              '${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final secondary = TextStyle(
      fontSize: 13.5,
      height: 1.4,
      color: _secondaryTextColor(context),
    );
    final status = request['status']?.toString();
    final sentAt = _dateLabel(request['requested_at']);
    final reason = request['reason']?.toString().trim() ?? '';
    final email = request['requested_email']?.toString().trim() ?? '';

    final (IconData icon, String title) = switch (status) {
      'approved' => (Icons.check_circle_outline_rounded, 'Dati aggiornati'),
      'rejected' => (Icons.info_outline_rounded, 'Modifica non approvata'),
      _ => (Icons.schedule_rounded, 'Modifica in attesa di approvazione'),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: _accentColor(context)),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${request['requested_first_name'] ?? ''} '
                    '${request['requested_last_name'] ?? ''}'
                .trim(),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          if (email.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(email, style: secondary),
          ],
          if (status == 'rejected') ...[
            const SizedBox(height: 9),
            Text(
              reason.isEmpty
                  ? 'Per saperne di più, parlane con il responsabile.'
                  : 'Motivo: $reason',
              style: secondary,
            ),
          ] else if (status != 'approved' && sentAt != null) ...[
            const SizedBox(height: 9),
            Text('Richiesta inviata il $sentAt', style: secondary),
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
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Icon(icon, size: 22, color: _accentColor(context)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      color: _secondaryTextColor(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: primaryTextColorOf(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
