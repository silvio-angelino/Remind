import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../widgets/common.dart';
import 'shell_screen.dart';
import 'pending_approval_screen.dart';
import '../services/account_approval_notice_service.dart';
import 'tutorial_screen.dart';

bool _isDarkAuthTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _authBackground(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor;

Color _authPrimaryTextColor(BuildContext context) =>
    _isDarkAuthTheme(context) ? Colors.white : const Color(0xFF241F27);

Color _authSecondaryTextColor(BuildContext context) =>
    _isDarkAuthTheme(context)
        ? AppColors.textSecondary
        : const Color(0xFF5F5664);

Color _authAccentColor(BuildContext context) =>
    _isDarkAuthTheme(context) ? AppColors.lightPurple : AppColors.purple;

Color _authIconSurfaceColor(BuildContext context) =>
    _isDarkAuthTheme(context)
        ? const Color(0xFF2C2830)
        : const Color(0xFFF0EAF3);

Color _authFieldIconColor(BuildContext context) =>
    _isDarkAuthTheme(context)
        ? const Color(0xFFC6C6C6)
        : const Color(0xFF554A5A);

// ==========================================================
// BENVENUTO
// ==========================================================

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _authBackground(context),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: AppColors.purple,
              padding: const EdgeInsets.fromLTRB(24, 30, 24, 28),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _LogoBox(),
                      SizedBox(width: 12),
                      Text(
                        'Remind',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 24),
                  Text(
                    'Benvenuto',
                    style: TextStyle(
                      fontSize: 34,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'I tuoi incarichi e i tuoi promemoria, in un unico posto.',
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.45,
                      color: Color(0xFFD8D0DC),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                child: Column(
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ACCESSO RISERVATO',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.3,
                              color: _authAccentColor(context),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Per entrare devi essere stato invitato',
                            style: TextStyle(
                              fontSize: 21,
                              height: 1.15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Usa il codice fornito dalla tua congregazione.',
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.45,
                              color: _authSecondaryTextColor(context),
                            ),
                          ),
                          const SizedBox(height: 20),
                          const _IntroRow(
                            icon: Icons.mail_outline_rounded,
                            text: 'Inserisci il codice ricevuto',
                          ),
                          const SizedBox(height: 16),
                          const _IntroRow(
                            icon: Icons.person_outline_rounded,
                            text: 'Crea il tuo profilo personale',
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    PrimaryButton(
                      text: 'Inserisci codice',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const CodeScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ExistingLoginScreen(),
                          ),
                        );
                      },
                      child: Text(
                        'Ho già un profilo',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _authAccentColor(context),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "L'accesso non è pubblico.",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _authSecondaryTextColor(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogoBox extends StatelessWidget {
  const _LogoBox();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(30),
        borderRadius: BorderRadius.circular(15),
      ),
      child: const Icon(
        Icons.calendar_month_outlined,
        color: Colors.white,
        size: 24,
      ),
    );
  }
}

class _IntroRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _IntroRow({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: _authIconSurfaceColor(context),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            size: 19,
            color: _authAccentColor(context),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: _authPrimaryTextColor(context),
            ),
          ),
        ),
      ],
    );
  }
}

// ==========================================================
// CODICE CONGREGAZIONE
// ==========================================================

class CodeScreen extends StatefulWidget {
  const CodeScreen({super.key});

  @override
  State<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends State<CodeScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  bool _hidden = true;
  bool _hasFocus = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    _focusNode.addListener(() {
      if (!mounted) return;

      setState(() {
        _hasFocus = _focusNode.hasFocus;
      });
    });
  }

  Future<void> _verify() async {
    FocusScope.of(context).unfocus();

    final code = _controller.text.trim();

    if (code.length != 6) {
      setState(() {
        _error = 'Codice non valido.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await Supabase.instance.client.rpc(
        'validate_registration_code',
        params: {
          'p_code': code,
        },
      );

      if ((result as List).isEmpty) {
        throw const PostgrestException(
          message: 'Codice congregazione non valido',
        );
      }

      if (!mounted) return;

      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RegistrationScreen(
            inviteCode: code,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'Codice non valido.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _authBackground(context),
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(
              title: 'Inserisci il codice',
              subtitle: 'Digita il codice che ti è stato comunicato.',
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel(
                      'Codice congregazione *',
                    ),
                    TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      obscureText: _hidden,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      textAlign: TextAlign.center,
                      autocorrect: false,
                      enableSuggestions: false,
                      cursorColor: _authAccentColor(context),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      onChanged: (_) {
                        if (_error != null) {
                          setState(() {
                            _error = null;
                          });
                        }
                      },
                      style: TextStyle(
                        fontSize: 23,
                        letterSpacing: 10,
                        fontWeight: FontWeight.w700,
                        color: _authPrimaryTextColor(context),
                      ),
                      decoration: darkFieldDecoration(
                        hint: _hasFocus ? '' : '••••••',
                        error: _error != null,
                        suffixIcon: IconButton(
                          onPressed: () {
                            setState(() {
                              _hidden = !_hidden;
                            });
                          },
                          icon: Icon(
                            _hidden
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: _authFieldIconColor(context),
                          ),
                        ),
                      ).copyWith(
                        counterText: '',
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: _authAccentColor(context),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    AppCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 19,
                            color: _authAccentColor(context),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              'Nel passaggio successivo potrai creare il tuo profilo.',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                fontWeight: FontWeight.w500,
                                color: _isDarkAuthTheme(context)
                                    ? _authSecondaryTextColor(context)
                                    : _authPrimaryTextColor(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: FilledButton(
                        onPressed: _loading ? null : _verify,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.buttonPurple,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(17),
                          ),
                        ),
                        child: _loading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Continua',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================================
// REGISTRAZIONE SEMPLICE
// ==========================================================

class RegistrationScreen extends StatefulWidget {
  final String inviteCode;

  const RegistrationScreen({
    super.key,
    required this.inviteCode,
  });

  @override
  State<RegistrationScreen> createState() =>
      _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _name = TextEditingController();
  final _surname = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _hidePassword = true;
  bool _nameError = false;
  bool _surnameError = false;
  bool _emailError = false;
  bool _passwordError = false;

  bool _validEmail(String value) {
    return RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    ).hasMatch(value);
  }

  void _continue() {
    FocusScope.of(context).unfocus();

    final name = _name.text.trim();
    final surname = _surname.text.trim();
    final email = _email.text.trim();
    final password = _password.text;

    setState(() {
      _nameError = name.isEmpty;
      _surnameError = surname.isEmpty;
      _emailError = !_validEmail(email);
      _passwordError = password.length < 6;
    });

    if (_nameError ||
        _surnameError ||
        _emailError ||
        _passwordError) {
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReviewProfileScreen(
          inviteCode: widget.inviteCode,
          name: name,
          surname: surname,
          email: email,
          password: password,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _surname.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _authBackground(context),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                title: 'Crea il tuo profilo',
                subtitle:
                    'Inserisci i tuoi dati.',
                onBack: () => Navigator.pop(context),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '* Campi obbligatori',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _authSecondaryTextColor(context),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const FieldLabel('Nome *'),
                    TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (_) {
                        if (_nameError) {
                          setState(() {
                            _nameError = false;
                          });
                        }
                      },
                      decoration: darkFieldDecoration(
                        hint: 'Nome',
                        error: _nameError,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const FieldLabel('Cognome *'),
                    TextField(
                      controller: _surname,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (_) {
                        if (_surnameError) {
                          setState(() {
                            _surnameError = false;
                          });
                        }
                      },
                      decoration: darkFieldDecoration(
                        hint: 'Cognome',
                        error: _surnameError,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const FieldLabel('Indirizzo e-mail *'),
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      enableSuggestions: false,
                      onChanged: (_) {
                        if (_emailError) {
                          setState(() {
                            _emailError = false;
                          });
                        }
                      },
                      decoration: darkFieldDecoration(
                        hint: 'nome@email.it',
                        error: _emailError,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const FieldLabel('Crea una password *'),
                    TextField(
                      controller: _password,
                      obscureText: _hidePassword,
                      autocorrect: false,
                      enableSuggestions: false,
                      onChanged: (_) {
                        if (_passwordError) {
                          setState(() {
                            _passwordError = false;
                          });
                        }
                      },
                      decoration: darkFieldDecoration(
                        hint: 'Almeno 6 caratteri',
                        error: _passwordError,
                        suffixIcon: IconButton(
                          onPressed: () {
                            setState(() {
                              _hidePassword = !_hidePassword;
                            });
                          },
                          icon: Icon(
                            _hidePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: _authFieldIconColor(context),
                          ),
                        ),
                      ),
                    ),
                    if (_nameError ||
                        _surnameError ||
                        _emailError ||
                        _passwordError) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Completa correttamente i campi evidenziati. La password deve contenere almeno 6 caratteri.',
                        style: TextStyle(
                          color: _authAccentColor(context),
                          fontSize: 12,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    AppCard(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Francavilla in Sinni',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: _authPrimaryTextColor(context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Se il nominativo non corrisponde all’elenco della congregazione, il responsabile potrà verificare e approvare la registrazione.',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: _authSecondaryTextColor(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    PrimaryButton(
                      text: 'Continua',
                      onPressed: _continue,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================================

// CONTROLLO DATI + CREAZIONE ACCOUNT SUPABASE
// ==========================================================

class ReviewProfileScreen extends StatefulWidget {
  final String inviteCode;
  final String name;
  final String surname;
  final String email;
  final String password;

  const ReviewProfileScreen({
    super.key,
    required this.inviteCode,
    required this.name,
    required this.surname,
    required this.email,
    required this.password,
  });

  @override
  State<ReviewProfileScreen> createState() =>
      _ReviewProfileScreenState();
}

class _ReviewProfileScreenState extends State<ReviewProfileScreen> {
  bool _loading = false;
  String? _error;

  Future<void> _createProfile() async {
    if (_loading) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final client = Supabase.instance.client;
      final email = widget.email.trim().toLowerCase();

      // I nomi riconosciuti conservano l'accesso immediato.
      // Per un nominativo sconosciuto o ambiguo creiamo invece una
      // richiesta in attesa: l'identita' sara' verificata dal responsabile.
      String? memberId;
      try {
        final result = await client.rpc(
          'resolve_registration_member',
          params: {
            'p_code': widget.inviteCode,
            'p_name': widget.name,
            'p_surname': widget.surname,
          },
        );
        final rows = result as List<dynamic>;
        if (rows.isNotEmpty) {
          final member = Map<String, dynamic>.from(rows.first as Map);
          memberId = member['member_id']?.toString();
        }
      } on PostgrestException catch (error) {
        final message = error.message.toLowerCase();
        final isIdentityMismatch =
            message.contains('nome e cognome non trovati') ||
            message.contains('più persone con questo nome');
        if (!isIdentityMismatch) rethrow;
      }

      final response = await client.auth.signUp(
        email: email,
        password: widget.password,
        data: {
          if (memberId != null && memberId.isNotEmpty)
            'remind_member_id': memberId,
          'remind_invite_code': widget.inviteCode,
          'remind_first_name': widget.name.trim(),
          'remind_last_name': widget.surname.trim(),
        },
      );

      if (response.user == null) {
        throw const AuthException(
          'Impossibile creare l’account.',
        );
      }

      if (client.auth.currentSession == null) {
        final loginResponse =
            await client.auth.signInWithPassword(
          email: email,
          password: widget.password,
        );

        if (loginResponse.user == null) {
          throw const AuthException(
            'Account creato, ma non è stato possibile effettuare l’accesso.',
          );
        }
      }

      if (!mounted) return;

      // Non c'e' ancora un profilo associato: mostra la schermata
      // di attesa, non tentare il caricamento degli incarichi.
      if (memberId == null || memberId.isEmpty) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const PendingApprovalScreen()),
          (_) => false,
        );
        return;
      }

      final loaded =
          await AppScope.of(context).loadCurrentUserData();

      if (!loaded) {
        throw const AuthException(
          'Il profilo è stato creato, ma non è stato possibile caricarlo.',
        );
      }

      try {
        await client.rpc('touch_last_seen');
      } catch (_) {
        // Non bloccare la registrazione se l'ultima attività
        // non può essere aggiornata.
      }

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => ReadyScreen(
            name: widget.name,
          ),
        ),
        (_) => false,
      );
    } on PostgrestException catch (error) {
      if (!mounted) return;

      var message = error.message;
      final lower = message.toLowerCase();

      if (lower.contains('nome e cognome')) {
        message =
            'Nome e cognome non risultano nell’elenco della congregazione. Controlla i dati inseriti.';
      } else if (lower.contains('più persone')) {
        message =
            'Esistono più persone con questo nome e cognome. Contatta un responsabile.';
      } else if (lower.contains('già un account') ||
          lower.contains('possiede già')) {
        message =
            'Per questa persona esiste già un account Remind.';
      } else if (lower.contains('codice congregazione')) {
        message =
            'Codice congregazione non valido.';
      }

      setState(() {
        _loading = false;
        _error = message;
      });
    } on AuthException catch (error) {
      if (!mounted) return;

      var message = error.message;
      final lower = message.toLowerCase();

      if (lower.contains('already registered') ||
          lower.contains('already been registered') ||
          lower.contains('user already registered')) {
        message =
            'Esiste già un account con questa e-mail.';
      } else if (lower.contains('email not confirmed')) {
        message =
            'La conferma e-mail è ancora attiva su Supabase. Disattivala per consentire l’accesso automatico dopo la registrazione.';
      }

      setState(() {
        _loading = false;
        _error = message;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error =
            'Non è stato possibile completare la registrazione.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final initials =
        '${widget.name.isNotEmpty ? widget.name[0] : ''}'
        '${widget.surname.isNotEmpty ? widget.surname[0] : ''}'
            .toUpperCase();

    return Scaffold(
      backgroundColor: _authBackground(context),
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(
              title: 'Controlla i tuoi dati',
              subtitle:
                  'Assicurati che le informazioni siano corrette prima di creare il profilo.',
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                child: Column(
                  children: [
                    AppCard(
                      child: Row(
                        children: [
                          Container(
                            width: 58,
                            height: 58,
                            decoration: const BoxDecoration(
                              color: AppColors.tile,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              initials,
                              style: const TextStyle(
                                color: AppColors.purple,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${widget.name} ${widget.surname}',
                                  style: const TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Francavilla in Sinni',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: _authSecondaryTextColor(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 15),
                    AppCard(
                      child: Column(
                        children: [
                          _ReviewRow(
                            icon: Icons.mail_outline_rounded,
                            label: 'E-mail',
                            value: widget.email,
                          ),
                          const SizedBox(height: 20),
                          const _ReviewRow(
                            icon: Icons.lock_outline_rounded,
                            label: 'Password',
                            value: 'Configurato',
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _authAccentColor(context),
                          fontSize: 12,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const Spacer(),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: FilledButton(
                        onPressed:
                            _loading ? null : _createProfile,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.buttonPurple,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(17),
                          ),
                        ),
                        child: _loading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Crea profilo',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    TextButton(
                      onPressed: _loading
                          ? null
                          : () => Navigator.pop(context),
                      child: Text(
                        'Modifica i dati',
                        style: TextStyle(
                          color: _authAccentColor(context),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ReviewRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: _authIconSurfaceColor(context),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            size: 20,
            color: _authAccentColor(context),
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: _authSecondaryTextColor(context),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}


// ==========================================================
// ACCESSO REALE SUPABASE
// ==========================================================

class ExistingLoginScreen extends StatefulWidget {
  const ExistingLoginScreen({super.key});

  @override
  State<ExistingLoginScreen> createState() =>
      _ExistingLoginScreenState();
}

class _ExistingLoginScreenState
    extends State<ExistingLoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _hidePassword = true;
  bool _loading = false;
  String? _error;

  Future<void> _login() async {
    FocusScope.of(context).unfocus();

    final email = _email.text.trim().toLowerCase();
    final password = _password.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _error = 'Inserisci e-mail e password.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final client = Supabase.instance.client;

      final response = await client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      final user = response.user;

      if (user == null) {
        throw const AuthException('Accesso non riuscito.');
      }

      final profile = await client
          .from('profiles')
          .select('member_id, role')
          .eq('auth_user_id', user.id)
          .maybeSingle();

      if (profile == null) {
        // Una persona in attesa resta autenticata, senza accesso
        // alla Home o agli incarichi finche' non e' approvata.
        final raw = await client.rpc('remind_my_link_status_v2');
        final status = raw is Map ? raw['status']?.toString() : null;

        if (!mounted) return;
        if (status == 'pending' || status == 'rejected') {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const PendingApprovalScreen()),
            (_) => false,
          );
          return;
        }

        await client.auth.signOut();
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = 'Questo account non è collegato a un profilo Remind.';
        });
        return;
      }

      if (!mounted) return;

      final loaded =
          await AppScope.of(context).loadCurrentUserData();

      if (!loaded) {
        await client.auth.signOut();

        if (!mounted) return;

        setState(() {
          _loading = false;
          _error =
              'Questo account non è associato a un membro della congregazione.';
        });
        return;
      }

      try {
        await client.rpc('touch_last_seen');
      } catch (_) {
        // L'accesso non deve fallire solo perché non è stato possibile
        // aggiornare l'ultimo accesso.
      }

      if (!mounted) return;

      // La conferma di approvazione compare una sola volta, anche
      // se l'utente ha aperto Remind dopo che era stata approvata.
      try {
        await showAccountApprovalNotice(context);
      } catch (_) {
        // Un problema temporaneo di notifiche non blocca l'accesso.
      }
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const ShellScreen(),
        ),
        (_) => false,
      );
    } on AuthException {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'E-mail o password non corrette.';
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error =
            'Errore nel caricamento del profilo: ${error.message}';
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'Non è stato possibile completare l’accesso.';
      });
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _authBackground(context),
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(
              title: 'Bentornato',
              subtitle: 'Accedi con la tua e-mail e la tua password.',
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('E-mail'),
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      enableSuggestions: false,
                      onChanged: (_) {
                        if (_error != null) {
                          setState(() {
                            _error = null;
                          });
                        }
                      },
                      decoration: darkFieldDecoration(
                        hint: 'nome@email.it',
                        error: _error != null,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const FieldLabel('Password'),
                    TextField(
                      controller: _password,
                      obscureText: _hidePassword,
                      autocorrect: false,
                      enableSuggestions: false,
                      onChanged: (_) {
                        if (_error != null) {
                          setState(() {
                            _error = null;
                          });
                        }
                      },
                      decoration: darkFieldDecoration(
                        hint: 'Password',
                        error: _error != null,
                        suffixIcon: IconButton(
                          onPressed: () {
                            setState(() {
                              _hidePassword = !_hidePassword;
                            });
                          },
                          icon: Icon(
                            _hidePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: _authFieldIconColor(context),
                          ),
                        ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: _authAccentColor(context),
                          fontSize: 12,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const ForgotPasswordScreen(),
                            ),
                          );
                        },
                        child: Text(
                          'Password dimenticata?',
                          style: TextStyle(
                            color: _authAccentColor(context),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: FilledButton(
                        onPressed: _loading ? null : _login,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.buttonPurple,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(17),
                          ),
                        ),
                        child: _loading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Accedi',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================================

// ==========================================================
// RECUPERO PASSWORD
// ==========================================================

enum _PasswordRecoveryStep {
  email,
  code,
  newPassword,
  success,
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
  });

  @override
  State<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState
    extends State<ForgotPasswordScreen> {
  final TextEditingController _emailController =
      TextEditingController();

  final TextEditingController _codeController =
      TextEditingController();

  final TextEditingController _passwordController =
      TextEditingController();

  final TextEditingController _confirmPasswordController =
      TextEditingController();

  _PasswordRecoveryStep _step =
      _PasswordRecoveryStep.email;

  bool _loading = false;

  bool _hidePassword = true;

  bool _hideConfirmPassword = true;

  String? _error;

  String get _email =>
      _emailController.text.trim().toLowerCase();

  bool _validEmail(String value) {
    return RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    ).hasMatch(value);
  }

  Future<void> _sendCode({
    bool resend = false,
  }) async {
    FocusScope.of(context).unfocus();

    final email = _email;

    if (!_validEmail(email)) {
      setState(() {
        _error =
            'Inserisci un indirizzo e-mail valido.';
      });

      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await Supabase.instance.client.auth
          .resetPasswordForEmail(
        email,
      );

      if (!mounted) {
        return;
      }

      if (resend) {
        _codeController.clear();

        setState(() {
          _loading = false;
        });

        ScaffoldMessenger.of(context)
            .showSnackBar(
          const SnackBar(
            content: Text(
              'Nuovo codice inviato. Controlla la tua e-mail.',
            ),
          ),
        );

        return;
      }

      setState(() {
        _loading = false;
        _step = _PasswordRecoveryStep.code;
      });
    } on AuthException catch (error) {
      if (!mounted) {
        return;
      }

      final lower =
          error.message.toLowerCase();

      String message =
          'Non è stato possibile inviare il codice. Riprova.';

      if (lower.contains('rate') ||
          lower.contains('limit') ||
          lower.contains('too many')) {
        message =
            'Hai richiesto troppi codici in poco tempo. Attendi qualche secondo e riprova.';
      }

      setState(() {
        _loading = false;
        _error = message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
        _error =
            'Non è stato possibile inviare il codice. Controlla la connessione e riprova.';
      });
    }
  }

  Future<void> _verifyCode() async {
    FocusScope.of(context).unfocus();

    final code =
        _codeController.text.trim();

    if (code.length < 6 ||
        code.length > 8 ||
        !RegExp(r'^\d{6,8}$')
            .hasMatch(code)) {
      setState(() {
        _error =
            'Inserisci il codice di verifica ricevuto via e-mail.';
      });

      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response =
          await Supabase.instance.client.auth
              .verifyOTP(
        email: _email,
        token: code,
        type: OtpType.recovery,
      );

      if (response.user == null ||
          response.session == null) {
        throw const AuthException(
          'Codice non valido.',
        );
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
        _step =
            _PasswordRecoveryStep.newPassword;
      });
    } on AuthException catch (error) {
      if (!mounted) {
        return;
      }

      final lower =
          error.message.toLowerCase();

      String message =
          'Il codice inserito non è corretto.';

      if (lower.contains('expired') ||
          lower.contains('scad')) {
        message =
            'Il codice è scaduto. Richiedine uno nuovo.';
      }

      setState(() {
        _loading = false;
        _error = message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
        _error =
            'Non è stato possibile verificare il codice. Riprova.';
      });
    }
  }

  Future<void> _updatePassword() async {
    FocusScope.of(context).unfocus();

    final password =
        _passwordController.text;

    final confirmation =
        _confirmPasswordController.text;

    if (password.length < 6) {
      setState(() {
        _error =
            'La password deve contenere almeno 6 caratteri.';
      });

      return;
    }

    if (password != confirmation) {
      setState(() {
        _error =
            'Le due password non coincidono.';
      });

      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await Supabase.instance.client.auth
          .updateUser(
        UserAttributes(
          password: password,
        ),
      );

      // Il codice OTP crea temporaneamente
      // una sessione autenticata.
      // Dopo il cambio password effettuiamo il logout
      // così l'utente torna all'accesso normale.
      await Supabase.instance.client.auth
          .signOut();

      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
        _step =
            _PasswordRecoveryStep.success;
      });
    } on AuthException catch (error) {
      if (!mounted) {
        return;
      }

      var message =
          'Non è stato possibile aggiornare la password.';

      final lower =
          error.message.toLowerCase();

      if (lower.contains('same') &&
          lower.contains('password')) {
        message =
            'Scegli una password diversa da quella precedente.';
      }

      setState(() {
        _loading = false;
        _error = message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
        _error =
            'Non è stato possibile aggiornare la password. Riprova.';
      });
    }
  }

  void _goBack() {
    FocusScope.of(context).unfocus();

    switch (_step) {
      case _PasswordRecoveryStep.email:
        Navigator.pop(context);
        return;

      case _PasswordRecoveryStep.code:
        setState(() {
          _step = _PasswordRecoveryStep.email;
          _codeController.clear();
          _error = null;
        });
        return;

      case _PasswordRecoveryStep.newPassword:
        _cancelRecovery();
        return;

      case _PasswordRecoveryStep.success:
        Navigator.pop(context);
        return;
    }
  }

  Future<void> _cancelRecovery() async {
    try {
      await Supabase.instance.client.auth
          .signOut();
    } catch (_) {
      // Il logout qui è soltanto precauzionale.
    }

    if (!mounted) {
      return;
    }

    Navigator.pop(context);
  }

  String get _headerTitle {
    switch (_step) {
      case _PasswordRecoveryStep.email:
        return 'Recupera la password';

      case _PasswordRecoveryStep.code:
        return 'Controlla la tua e-mail';

      case _PasswordRecoveryStep.newPassword:
        return 'Nuova password';

      case _PasswordRecoveryStep.success:
        return 'Password aggiornata';
    }
  }

  String get _headerSubtitle {
    switch (_step) {
      case _PasswordRecoveryStep.email:
        return 'Inserisci l’e-mail associata al tuo profilo.';

      case _PasswordRecoveryStep.code:
        return 'Inserisci il codice ricevuto.';

      case _PasswordRecoveryStep.newPassword:
        return 'Scegli una nuova password per il tuo account.';

      case _PasswordRecoveryStep.success:
        return 'La modifica è stata completata.';
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _authBackground(context),
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(
              title: _headerTitle,
              subtitle: _headerSubtitle,
              onBack:
                  _step ==
                          _PasswordRecoveryStep
                              .success
                      ? null
                      : _goBack,
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration:
                    const Duration(
                  milliseconds: 220,
                ),
                child: switch (_step) {
                  _PasswordRecoveryStep
                        .email =>
                    _buildEmailStep(),

                  _PasswordRecoveryStep
                        .code =>
                    _buildCodeStep(),

                  _PasswordRecoveryStep
                        .newPassword =>
                    _buildPasswordStep(),

                  _PasswordRecoveryStep
                        .success =>
                    _buildSuccessStep(),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmailStep() {
    return Padding(
      key: const ValueKey(
        'recovery-email',
      ),
      padding:
          const EdgeInsets.fromLTRB(
        22,
        26,
        22,
        22,
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          const FieldLabel(
            'Indirizzo e-mail',
          ),
          TextField(
            controller: _emailController,
            keyboardType:
                TextInputType.emailAddress,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction:
                TextInputAction.done,
            onSubmitted: (_) {
              if (!_loading) {
                _sendCode();
              }
            },
            onChanged: (_) {
              if (_error != null) {
                setState(() {
                  _error = null;
                });
              }
            },
            decoration:
                darkFieldDecoration(
              hint: 'nome@email.it',
              error: _error != null,
            ),
          ),
          if (_error != null)
            _RecoveryError(
              message: _error!,
            ),
          const SizedBox(
            height: 18,
          ),
          AppCard(
            padding:
                const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons
                      .mail_outline_rounded,
                  size: 20,
                  color:
                      _authAccentColor(context),
                ),
                const SizedBox(
                  width: 11,
                ),
                Expanded(
                  child: Text(
                    'Ti invieremo un codice di verifica via e-mail.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: _authSecondaryTextColor(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          _RecoveryPrimaryButton(
            loading: _loading,
            text: 'Invia codice',
            onPressed: () =>
                _sendCode(),
          ),
        ],
      ),
    );
  }

  Widget _buildCodeStep() {
    return SingleChildScrollView(
      key: const ValueKey(
        'recovery-code',
      ),
      padding:
          const EdgeInsets.fromLTRB(
        22,
        26,
        22,
        22,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight:
              MediaQuery.sizeOf(context)
                      .height -
                  220,
        ),
        child: IntrinsicHeight(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 70,
                  height: 70,
                  decoration:
                      BoxDecoration(
                    color:
                        _authIconSurfaceColor(context),
                    borderRadius:
                        BorderRadius.circular(
                      22,
                    ),
                  ),
                  child: Icon(
                    Icons
                        .mark_email_read_outlined,
                    size: 34,
                    color:
                        _authAccentColor(context),
                  ),
                ),
              ),
              const SizedBox(
                height: 20,
              ),
              const Center(
                child: Text(
                  'Inserisci il codice',
                  textAlign:
                      TextAlign.center,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(
                height: 8,
              ),
              Center(
                child: Text(
                  'Abbiamo inviato un codice di verifica a\n$_email',
                  textAlign:
                      TextAlign.center,
                  style:
                      const TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: AppColors
                        .textSecondary,
                  ),
                ),
              ),
              const SizedBox(
                height: 28,
              ),
              TextField(
                controller:
                    _codeController,
                keyboardType:
                    TextInputType.number,
                textAlign:
                    TextAlign.center,
                maxLength: 8,
                autofocus: true,
                autofillHints: const [
                  AutofillHints
                      .oneTimeCode,
                ],
                inputFormatters: [
                  FilteringTextInputFormatter
                      .digitsOnly,
                ],
                textInputAction:
                    TextInputAction.done,
                style:
                    TextStyle(
                  fontSize: 25,
                  letterSpacing: 12,
                  fontWeight:
                      FontWeight.w700,
                  color:
                      _authPrimaryTextColor(context),
                ),
                onSubmitted: (_) {
                  if (!_loading) {
                    _verifyCode();
                  }
                },
                onChanged: (value) {
                  if (_error != null) {
                    setState(() {
                      _error = null;
                    });
                  }

                  if (value.length ==
                          6 &&
                      !_loading) {
                    _verifyCode();
                  }
                },
                decoration:
                    darkFieldDecoration(
                  hint: '••••••••',
                  error:
                      _error != null,
                ).copyWith(
                  counterText: '',
                ),
              ),
              if (_error != null)
                _RecoveryError(
                  message: _error!,
                ),
              const SizedBox(
                height: 8,
              ),
              Center(
                child: TextButton(
                  onPressed: _loading
                      ? null
                      : () {
                          _sendCode(
                            resend: true,
                          );
                        },
                  child: Text(
                    'Non hai ricevuto il codice? Invia di nuovo',
                    textAlign:
                        TextAlign.center,
                    style: TextStyle(
                      color:
                          _authAccentColor(context),
                      fontWeight:
                          FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              _RecoveryPrimaryButton(
                loading: _loading,
                text: 'Verifica',
                onPressed:
                    _verifyCode,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordStep() {
    return SingleChildScrollView(
      key: const ValueKey(
        'recovery-password',
      ),
      padding:
          const EdgeInsets.fromLTRB(
        22,
        26,
        22,
        22,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight:
              MediaQuery.sizeOf(context)
                      .height -
                  220,
        ),
        child: IntrinsicHeight(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              const AppCard(
                padding:
                    EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons
                          .verified_user_outlined,
                      size: 20,
                      color: AppColors
                          .lightPurple,
                    ),
                    SizedBox(
                      width: 11,
                    ),
                    Expanded(
                      child: Text(
                        'E-mail verificata. Ora puoi scegliere una nuova password per il tuo account Remind.',
                        style:
                            TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: AppColors
                              .textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(
                height: 24,
              ),
              const FieldLabel(
                'Nuova password',
              ),
              TextField(
                controller:
                    _passwordController,
                obscureText:
                    _hidePassword,
                autocorrect: false,
                enableSuggestions:
                    false,
                textInputAction:
                    TextInputAction.next,
                onChanged: (_) {
                  if (_error != null) {
                    setState(() {
                      _error = null;
                    });
                  }
                },
                decoration:
                    darkFieldDecoration(
                  hint:
                      'Almeno 6 caratteri',
                  error:
                      _error != null,
                  suffixIcon:
                      IconButton(
                    onPressed: () {
                      setState(() {
                        _hidePassword =
                            !_hidePassword;
                      });
                    },
                    icon: Icon(
                      _hidePassword
                          ? Icons
                              .visibility_outlined
                          : Icons
                              .visibility_off_outlined,
                      color:
                          _authFieldIconColor(context),
                    ),
                  ),
                ),
              ),
              const SizedBox(
                height: 16,
              ),
              const FieldLabel(
                'Conferma password',
              ),
              TextField(
                controller:
                    _confirmPasswordController,
                obscureText:
                    _hideConfirmPassword,
                autocorrect: false,
                enableSuggestions:
                    false,
                textInputAction:
                    TextInputAction.done,
                onSubmitted: (_) {
                  if (!_loading) {
                    _updatePassword();
                  }
                },
                onChanged: (_) {
                  if (_error != null) {
                    setState(() {
                      _error = null;
                    });
                  }
                },
                decoration:
                    darkFieldDecoration(
                  hint:
                      'Ripeti la password',
                  error:
                      _error != null,
                  suffixIcon:
                      IconButton(
                    onPressed: () {
                      setState(() {
                        _hideConfirmPassword =
                            !_hideConfirmPassword;
                      });
                    },
                    icon: Icon(
                      _hideConfirmPassword
                          ? Icons
                              .visibility_outlined
                          : Icons
                              .visibility_off_outlined,
                      color:
                          _authFieldIconColor(context),
                    ),
                  ),
                ),
              ),
              if (_error != null)
                _RecoveryError(
                  message: _error!,
                ),
              const Spacer(),
              _RecoveryPrimaryButton(
                loading: _loading,
                text:
                    'Aggiorna password',
                onPressed:
                    _updatePassword,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSuccessStep() {
    return Padding(
      key: const ValueKey(
        'recovery-success',
      ),
      padding:
          const EdgeInsets.fromLTRB(
        22,
        26,
        22,
        22,
      ),
      child: Column(
        children: [
          const Spacer(),
          Container(
            width: 78,
            height: 78,
            decoration:
                const BoxDecoration(
              color:
                  AppColors.buttonPurple,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: 40,
            ),
          ),
          const SizedBox(
            height: 22,
          ),
          const Text(
            'Password aggiornata',
            textAlign:
                TextAlign.center,
            style: TextStyle(
              fontSize: 25,
              fontWeight:
                  FontWeight.w800,
            ),
          ),
          const SizedBox(
            height: 9,
          ),
          const Text(
            'La password del tuo account Remind è stata modificata correttamente. Ora puoi accedere utilizzando la nuova password.',
            textAlign:
                TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppColors
                  .textSecondary,
            ),
          ),
          const Spacer(),
          PrimaryButton(
            text: 'Torna all’accesso',
            onPressed: () {
              Navigator.of(context)
                  .pop();
            },
          ),
        ],
      ),
    );
  }
}

class _RecoveryError
    extends StatelessWidget {
  final String message;

  const _RecoveryError({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          const EdgeInsets.only(
        top: 9,
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Icon(
            Icons
                .error_outline_rounded,
            size: 17,
            color:
                _authAccentColor(context),
          ),
          const SizedBox(
            width: 7,
          ),
          Expanded(
            child: Text(
              message,
              style:
                  TextStyle(
                color:
                    _authAccentColor(context),
                fontSize: 12,
                height: 1.4,
                fontWeight:
                    FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecoveryPrimaryButton
    extends StatelessWidget {
  final bool loading;

  final String text;

  final VoidCallback onPressed;

  const _RecoveryPrimaryButton({
    required this.loading,
    required this.text,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton(
        onPressed:
            loading ? null : onPressed,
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
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child:
                    CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                text,
                style:
                    const TextStyle(
                  fontSize: 16,
                  fontWeight:
                      FontWeight.w700,
                ),
              ),
      ),
    );
  }
}

// Manteniamo ReadyScreen perché può essere richiamata
// da eventuali percorsi/tutorial già presenti nel progetto.

class ReadyScreen extends StatelessWidget {
  final String name;

  const ReadyScreen({
    super.key,
    required this.name,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _authBackground(context),
      body: SafeArea(
        child: Padding(
          padding:
              const EdgeInsets.fromLTRB(
            22,
            32,
            22,
            24,
          ),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 74,
                height: 74,
                decoration:
                    const BoxDecoration(
                  color:
                      AppColors.buttonPurple,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 38,
                ),
              ),
              const SizedBox(
                height: 22,
              ),
              Text(
                'Ciao, $name',
                textAlign:
                    TextAlign.center,
                style:
                    const TextStyle(
                  fontSize: 26,
                  fontWeight:
                      FontWeight.w800,
                ),
              ),
              const SizedBox(
                height: 10,
              ),
              const Text(
                'Prima di entrare, scopri in pochi secondi le funzioni che userai più spesso.',
                textAlign:
                    TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: AppColors
                      .textSecondary,
                ),
              ),
              const Spacer(),
              PrimaryButton(
                text:
                    'Scopri come funziona',
                onPressed: () {
                  Navigator.of(context)
                      .pushReplacement(
                    MaterialPageRoute(
                      builder: (_) =>
                          const TutorialScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}