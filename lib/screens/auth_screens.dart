import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../widgets/common.dart';

import 'pending_approval_screen.dart';
import 'startup_screen.dart';
import '../services/account_approval_notice_service.dart';
import 'tutorial_screen.dart';

bool _isDarkAuthTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _authBackground(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor;

Color _authPrimaryTextColor(BuildContext context) =>
    _isDarkAuthTheme(context) ? Colors.white : const Color(0xFF241F27);

Color _authSecondaryTextColor(BuildContext context) => _isDarkAuthTheme(context)
    ? AppColors.textSecondary
    : const Color(0xFF5F5664);

Color _authAccentColor(BuildContext context) =>
    _isDarkAuthTheme(context) ? AppColors.lightPurple : AppColors.purple;

Color _authIconSurfaceColor(BuildContext context) => _isDarkAuthTheme(context)
    ? const Color(0xFF2C2830)
    : const Color(0xFFF0EAF3);

Color _authFieldIconColor(BuildContext context) => _isDarkAuthTheme(context)
    ? const Color(0xFFC6C6C6)
    : const Color(0xFF554A5A);

// ==========================================================
// BENVENUTO
// ==========================================================

/// Quando un'operazione di accesso non riesce per un motivo che non
/// dipende da ciò che è stato scritto (rete assente, troppi
/// tentativi), lo si dice chiaramente invece di "codice/password non
/// corretti". Null negli altri casi.
String? authProblemMessage(Object error) {
  if (error is AuthRetryableFetchException) {
    // Il server ha risposto con un errore suo: la connessione c'è.
    return (error.statusCode ?? '').startsWith('5')
        ? 'Il servizio non risponde. Riprova tra poco.'
        : 'Controlla la connessione a Internet e riprova.';
  }
  if (error is AuthException) {
    final code = error.code ?? '';
    final message = error.message.toLowerCase();
    if (error.statusCode == '429' ||
        code.contains('rate_limit') ||
        message.contains('rate limit') ||
        message.contains('too many')) {
      return 'Troppi tentativi in poco tempo. Attendi qualche minuto e riprova.';
    }
    return null;
  }
  if (error is PostgrestException) {
    return null;
  }
  // Errori di rete o di tempo (ClientException, SocketException,
  // TimeoutException).
  final raw = error.toString().toLowerCase();
  if (raw.contains('clientexception') ||
      raw.contains('socketexception') ||
      raw.contains('failed host lookup') ||
      raw.contains('timeout')) {
    return 'Controlla la connessione a Internet e riprova.';
  }
  return null;
}

/// Dopo molti codici sbagliati il server chiede di aspettare: si dice
/// questo, invece di "Codice non valido".
bool tooManyCodes(Object error) =>
    error is PostgrestException && error.message.startsWith('Troppi tentativi');

/// Perché il codice per cambiare la password non è partito. Se il server
/// non può scrivere a quell'indirizzo, riprovare subito non serve.
String recoveryEmailErrorMessage(Object error) {
  const notSent =
      'Non è stato possibile inviarti l’e-mail. Riprova più tardi, oppure '
      'chiedi aiuto al responsabile della congregazione.';
  if (error is AuthException) {
    if (error.code == 'validation_failed' ||
        error.code == 'email_address_invalid') {
      return 'Inserisci un indirizzo e-mail valido.';
    }
    // È la posta del server a non funzionare, non la rete.
    if (error.message.toLowerCase().contains('sending recovery email')) {
      return notSent;
    }
  }
  return authProblemMessage(error) ?? notSent;
}

/// Perché una password nuova non è stata accettata.
String newPasswordErrorMessage(Object error) {
  if (error is AuthException) {
    if (error.code == 'same_password') {
      return 'Scegli una password diversa da quella usata finora.';
    }
    if (error.code == 'weak_password' || error is AuthWeakPasswordException) {
      return 'La password è troppo debole: scegline un’altra.';
    }
  }
  return authProblemMessage(error) ??
      'Non è stato possibile aggiornare la password. Riprova.';
}

/// Il testo sotto i campi quando qualcosa non va: rosso, come il bordo
/// del campo, e uguale in tutte le schermate di accesso.
class _AuthError extends StatelessWidget {
  final String message;

  const _AuthError(this.message);

  @override
  Widget build(BuildContext context) {
    final color = destructiveColorOf(context);

    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(Icons.error_outline_rounded, size: 17, color: color),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: color,
                  fontSize: 14,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _openCode(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const CodeScreen()));
  }

  void _openLogin(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const ExistingLoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _authBackground(context),
      body: HeaderSafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Sui telefoni bassi (o nel browser, con la barra degli
            // indirizzi) tutto si compatta e, se serve, scorre: il
            // pulsante non resta mai attaccato al riquadro.
            final compact = constraints.maxHeight < 660;

            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      _WelcomeHeader(compact: compact),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            compact ? 18 : 24,
                            20,
                            14,
                          ),
                          child: Column(
                            children: [
                              // Ci si ritrova qui senza averlo chiesto.
                              if (AppScope.of(context).sessionEnded) ...[
                                const _WelcomeNotice(
                                  'La sessione è scaduta. Accedi di nuovo.',
                                ),
                                const SizedBox(height: 14),
                              ],
                              const _AccessCard(),
                              SizedBox(height: compact ? 24 : 32),
                              const Spacer(),
                              PrimaryButton(
                                text: 'Inserisci codice',
                                onPressed: () => _openCode(context),
                              ),
                              const SizedBox(height: 6),
                              TextButton(
                                onPressed: () => _openLogin(context),
                                style: TextButton.styleFrom(
                                  foregroundColor: _authAccentColor(context),
                                  minimumSize: const Size(0, 44),
                                ),
                                child: const Text(
                                  'Ho già un profilo',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                "L'accesso non è pubblico.",
                                style: TextStyle(
                                  fontSize: 13.5,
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
              ),
            );
          },
        ),
      ),
    );
  }
}

class _WelcomeNotice extends StatelessWidget {
  final String text;

  const _WelcomeNotice(this.text);

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Row(
        children: [
          SizedBox(
            width: 25,
            child: Icon(
              Icons.lock_clock_outlined,
              size: 22,
              color: _authAccentColor(context),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 15,
                height: 1.35,
                color: _authPrimaryTextColor(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeHeader extends StatelessWidget {
  final bool compact;

  const _WelcomeHeader({required this.compact});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: double.infinity,
          color: AppColors.purple,
          padding: EdgeInsets.fromLTRB(
            24,
            compact ? 16 : 26,
            24,
            compact ? 22 : 30,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Lo stesso logo della schermata di caricamento.
              const Row(
                children: [
                  RemindLogo(size: 44, onPurple: true),
                  SizedBox(width: 12),
                  Text(
                    'Remind',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 18 : 26),
              const Text(
                'Benvenuto',
                style: TextStyle(
                  fontSize: 32,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'I tuoi incarichi e i tuoi promemoria, in un unico posto.',
                style: TextStyle(
                  fontSize: 15.5,
                  height: 1.4,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AccessCard extends StatelessWidget {
  const _AccessCard();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Accesso riservato',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: _authPrimaryTextColor(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Per entrare ti basta il codice ricevuto dalla tua congregazione.',
            style: TextStyle(
              fontSize: 15,
              height: 1.4,
              color: _authSecondaryTextColor(context),
            ),
          ),
          const SizedBox(height: 8),
          const _IntroRow(
            icon: Icons.mail_outline_rounded,
            text: 'Inserisci il codice ricevuto',
          ),
          Padding(
            padding: const EdgeInsets.only(left: 39),
            child: Container(height: 0.7, color: separatorColor(context)),
          ),
          const _IntroRow(
            icon: Icons.person_outline_rounded,
            text: 'Crea il tuo profilo personale',
          ),
        ],
      ),
    );
  }
}

class _IntroRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _IntroRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          SizedBox(
            width: 25,
            child: Icon(icon, size: 22, color: _authAccentColor(context)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 15.5,
                color: _authPrimaryTextColor(context),
              ),
            ),
          ),
        ],
      ),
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
    closeKeyboard();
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
        params: {'p_code': code},
      );

      if ((result as List).isEmpty) {
        throw const PostgrestException(
          message: 'Codice congregazione non valido',
        );
      }

      if (!mounted) return;

      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => RegistrationScreen(inviteCode: code)),
      );
    } catch (error) {
      if (!mounted) return;
      // "Codice non valido" lo dice il server; se invece è il server
      // a non funzionare, il codice può essere giusto.
      final wrongCode =
          error is PostgrestException &&
          (error.code == null || error.code == 'P0001');
      setState(() {
        _error =
            authProblemMessage(error) ??
            (tooManyCodes(error)
                ? friendlyErrorMessage(error)
                : wrongCode
                ? 'Codice non valido.'
                : 'Non è stato possibile verificare il codice. Riprova.');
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
      body: HeaderSafeArea(
        child: Column(
          children: [
            PageHeader(
              title: 'Inserisci il codice',
              subtitle: 'Digita il codice che ti è stato comunicato.',
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: FillOrScroll(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Codice congregazione *'),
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
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (value) {
                        if (_error != null) {
                          setState(() {
                            _error = null;
                          });
                        }
                        // Appena il codice è completo lo verifichiamo,
                        // senza dover toccare "Continua".
                        if (value.length == 6 && !_loading) {
                          _verify();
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
                          tooltip: _hidden
                              ? 'Mostra codice'
                              : 'Nascondi codice',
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
                      ).copyWith(counterText: ''),
                    ),
                    if (_error != null) _AuthError(_error!),
                    const SizedBox(height: 12),
                    const FootnoteText(
                      'Nel passaggio successivo potrai creare il tuo profilo.',
                    ),
                    const Spacer(),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: _loading ? null : _verify,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.buttonPurple,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(kCardRadius),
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

  const RegistrationScreen({super.key, required this.inviteCode});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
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

  /// Messaggio preciso: indica proprio i campi da sistemare.
  String _registrationErrorText() {
    final problems = <String>[
      if (_nameError) 'il nome',
      if (_surnameError) 'il cognome',
      if (_emailError) 'un indirizzo e-mail valido',
      if (_passwordError) 'una password di almeno 6 caratteri',
    ];
    if (problems.isEmpty) {
      return '';
    }
    if (problems.length == 1) {
      return 'Inserisci ${problems.first}.';
    }
    final head = problems.sublist(0, problems.length - 1).join(', ');
    return 'Inserisci $head e ${problems.last}.';
  }

  bool _validEmail(String value) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
  }

  void _continue() {
    closeKeyboard();

    final name = _name.text.trim();
    final surname = _surname.text.trim();
    final email = _email.text.trim();
    final password = _password.text;

    setState(() {
      // Il server chiede almeno due lettere.
      _nameError = name.length < 2;
      _surnameError = surname.length < 2;
      _emailError = !_validEmail(email);
      _passwordError = password.length < 6;
    });

    if (_nameError || _surnameError || _emailError || _passwordError) {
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
      body: HeaderSafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                title: 'Crea il tuo profilo',
                subtitle: 'Inserisci i tuoi dati.',
                onBack: () => Navigator.pop(context),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
                child: AutofillGroup(
                  // La password si salva sul telefono solo quando il
                  // profilo è stato creato davvero.
                  onDisposeAction: AutofillContextAction.cancel,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '* Campi obbligatori',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: _authSecondaryTextColor(context),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const FieldLabel('Nome *'),
                      TextField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.givenName],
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
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.familyName],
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
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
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
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.newPassword],
                        onSubmitted: (_) => _continue(),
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
                          hint: 'Password',
                          error: _passwordError,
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
                              color: _authFieldIconColor(context),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _password,
                        builder: (context, value, _) {
                          final ok = value.text.length >= 6;
                          return Row(
                            children: [
                              Icon(
                                ok
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 16,
                                color: ok
                                    ? _authAccentColor(context)
                                    : _authSecondaryTextColor(context),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Almeno 6 caratteri',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: ok
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: ok
                                      ? _authAccentColor(context)
                                      : _authSecondaryTextColor(context),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      if (_nameError ||
                          _surnameError ||
                          _emailError ||
                          _passwordError)
                        _AuthError(_registrationErrorText()),
                      const SizedBox(height: 18),
                      AppCard(
                        padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Icon(
                                Icons.groups_outlined,
                                size: 22,
                                color: _authAccentColor(context),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Congregazione di Francavilla in Sinni',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      color: _authPrimaryTextColor(context),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Se il nominativo non corrisponde all’elenco della congregazione, il responsabile potrà verificare e approvare la registrazione.',
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.4,
                                      color: _authSecondaryTextColor(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      PrimaryButton(text: 'Continua', onPressed: _continue),
                    ],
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
  State<ReviewProfileScreen> createState() => _ReviewProfileScreenState();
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
        throw const AuthException('Impossibile creare l’account.');
      }

      if (client.auth.currentSession == null) {
        final loginResponse = await client.auth.signInWithPassword(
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

      // Il telefono può proporre di ricordare e-mail e password.
      TextInput.finishAutofillContext();

      final loaded = await AppScope.of(context).loadCurrentUserData();

      if (!mounted) return;

      if (!loaded) {
        // Il profilo è stato creato, ma i dati non arrivano (rete): da
        // qui si può riprovare senza registrarsi di nuovo.
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const StartupScreen()),
          (_) => false,
        );
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => ReadyScreen(name: widget.name)),
        (_) => false,
      );
    } on PostgrestException catch (error) {
      if (!mounted) return;

      // Le spiegazioni scritte dal server si mostrano come sono; un
      // errore tecnico, invece, non direbbe niente a chi si registra.
      var message = friendlyErrorMessage(
        error,
        fallback: 'Non è stato possibile completare la registrazione. Riprova.',
      );
      final lower = error.message.toLowerCase();

      if (lower.contains('nome e cognome')) {
        message =
            'Nome e cognome non risultano nell’elenco della congregazione. Controlla i dati inseriti.';
      } else if (lower.contains('più persone')) {
        message =
            'Esistono più persone con questo nome e cognome. Contatta un responsabile.';
      } else if (lower.contains('già un account') ||
          lower.contains('possiede già')) {
        message =
            'Per questa persona esiste già un account Remind. Se è il tuo, '
            'torna all’inizio e tocca «Ho già un profilo».';
      } else if (lower.contains('codice congregazione')) {
        message = 'Codice congregazione non valido.';
      }

      setState(() {
        _loading = false;
        _error = message;
      });
    } on AuthException catch (error) {
      if (!mounted) return;
      final lower = error.message.toLowerCase();
      final code = error.code ?? '';
      String message;
      if (code == 'user_already_exists' ||
          code == 'email_exists' ||
          lower.contains('already registered') ||
          lower.contains('already been registered')) {
        message =
            'Esiste già un account con questa e-mail: torna all’inizio e tocca «Ho già un profilo».';
      } else if (error is AuthWeakPasswordException ||
          code == 'weak_password') {
        message = 'La password è troppo debole: usa almeno 6 caratteri.';
      } else if (code == 'email_address_invalid' ||
          lower.contains('invalid') && lower.contains('email')) {
        message = 'Indirizzo e-mail non valido.';
      } else if (code == 'email_not_confirmed' ||
          lower.contains('email not confirmed')) {
        message = 'Devi ancora confermare il tuo indirizzo e-mail.';
      } else {
        message =
            authProblemMessage(error) ??
            'Non è stato possibile completare la registrazione. Riprova.';
      }
      setState(() {
        _loading = false;
        _error = message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            authProblemMessage(error) ??
            'Non è stato possibile completare la registrazione. Riprova.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final initials =
        '${widget.name.isNotEmpty ? widget.name[0] : ''}'
                '${widget.surname.isNotEmpty ? widget.surname[0] : ''}'
            .toUpperCase();

    return PopScope(
      canPop: !_loading,
      child: Scaffold(
        backgroundColor: _authBackground(context),
        body: HeaderSafeArea(
          child: Column(
            children: [
              PageHeader(
                title: 'Controlla i tuoi dati',
                subtitle:
                    'Assicurati che le informazioni siano corrette prima di creare il profilo.',
                onBack: () {
                  if (!_loading) {
                    Navigator.pop(context);
                  }
                },
              ),
              Expanded(
                child: FillOrScroll(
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
                                crossAxisAlignment: CrossAxisAlignment.start,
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
                              value: 'Impostata',
                            ),
                          ],
                        ),
                      ),
                      if (_error != null) _AuthError(_error!),
                      const SizedBox(height: 18),
                      const Spacer(),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton(
                          onPressed: _loading ? null : _createProfile,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.buttonPurple,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(kCardRadius),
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
        SizedBox(
          width: 26,
          child: Icon(icon, size: 21, color: _authAccentColor(context)),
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
  State<ExistingLoginScreen> createState() => _ExistingLoginScreenState();
}

class _ExistingLoginScreenState extends State<ExistingLoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _hidePassword = true;
  bool _loading = false;
  String? _error;

  Future<void> _login() async {
    closeKeyboard();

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

      if (!mounted) return;

      final loaded = await AppScope.of(context).loadCurrentUserData();

      if (!mounted) return;

      if (!loaded) {
        // Tre casi diversi: la registrazione è ancora in attesa (si resta
        // collegati, senza vedere incarichi), l'account non è collegato a
        // nessuno, oppure i dati non sono arrivati.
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

        if (status == 'none') {
          await signOutOfRemind();
          if (!mounted) return;
          setState(() {
            _loading = false;
            _error = 'Questo account non è collegato a un profilo Remind.';
          });
          return;
        }

        setState(() {
          _loading = false;
          _error =
              'Non è stato possibile caricare i tuoi dati. Riprova tra poco.';
        });
        return;
      }

      // Il telefono può proporre di ricordare e-mail e password.
      TextInput.finishAutofillContext();

      // La conferma di approvazione compare una sola volta, anche
      // se l'utente ha aperto Remind dopo che era stata approvata.
      try {
        await showAccountApprovalNotice(context);
      } catch (_) {
        // Un problema temporaneo di notifiche non blocca l'accesso.
      }
      if (!mounted) return;
      final next = await screenAfterLogin(AppScope.of(context));
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => next),
        (_) => false,
      );
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _loginErrorMessage(error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = friendlyErrorMessage(
          error,
          fallback: 'Non è stato possibile completare l’accesso. Riprova.',
        );
      });
    }
  }

  /// Senza connessione o dopo troppi tentativi non si dice
  /// "password non corretta": si spiega cosa è successo davvero.
  static String _loginErrorMessage(AuthException error) {
    final problem = authProblemMessage(error);
    if (problem != null) {
      return problem;
    }
    final code = error.code ?? '';
    final message = error.message.toLowerCase();
    if (code == 'email_not_confirmed' ||
        message.contains('email not confirmed')) {
      return 'Devi ancora confermare il tuo indirizzo e-mail.';
    }
    return 'E-mail o password non corrette.';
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
      body: HeaderSafeArea(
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
                child: AutofillGroup(
                  onDisposeAction: AutofillContextAction.cancel,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FieldLabel('E-mail'),
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [
                          AutofillHints.email,
                          AutofillHints.username,
                        ],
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
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) {
                          if (!_loading) {
                            _login();
                          }
                        },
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
                              color: _authFieldIconColor(context),
                            ),
                          ),
                        ),
                      ),
                      if (_error != null) _AuthError(_error!),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () async {
                            // Torna con l'indirizzo solo se la password è
                            // cambiata davvero: resta da scrivere quella nuova.
                            final changedFor = await Navigator.of(context)
                                .push<String>(
                                  MaterialPageRoute<String>(
                                    builder: (_) => ForgotPasswordScreen(
                                      initialEmail: _email.text.trim(),
                                    ),
                                  ),
                                );
                            if (!mounted) return;
                            setState(() {
                              _error = null;
                              if (changedFor != null) {
                                _email.text = changedFor;
                                _password.clear();
                              }
                            });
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
                        height: 52,
                        child: FilledButton(
                          onPressed: _loading ? null : _login,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.buttonPurple,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(kCardRadius),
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

enum _PasswordRecoveryStep { email, code, newPassword, success }

class ForgotPasswordScreen extends StatefulWidget {
  /// L'indirizzo già scritto nella pagina di accesso.
  final String initialEmail;

  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final TextEditingController _emailController = TextEditingController(
    text: widget.initialEmail,
  );

  final TextEditingController _codeController = TextEditingController();

  final TextEditingController _passwordController = TextEditingController();

  final TextEditingController _confirmPasswordController =
      TextEditingController();

  _PasswordRecoveryStep _step = _PasswordRecoveryStep.email;

  bool _loading = false;

  bool _hidePassword = true;

  bool _hideConfirmPassword = true;

  String? _error;

  String get _email => _emailController.text.trim().toLowerCase();

  bool _validEmail(String value) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
  }

  Future<void> _sendCode({bool resend = false}) async {
    closeKeyboard();

    final email = _email;

    if (!_validEmail(email)) {
      setState(() {
        _error = 'Inserisci un indirizzo e-mail valido.';
      });

      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email);

      if (!mounted) {
        return;
      }

      if (resend) {
        _codeController.clear();

        setState(() {
          _loading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nuovo codice inviato. Controlla la tua e-mail.'),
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

      setState(() {
        _loading = false;
        _error = recoveryEmailErrorMessage(error);
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
        _error = recoveryEmailErrorMessage(error);
      });
    }
  }

  Future<void> _verifyCode() async {
    closeKeyboard();

    final code = _codeController.text.trim();

    if (!RegExp(r'^\d{6,8}$').hasMatch(code)) {
      setState(() {
        _error = 'Inserisci il codice di verifica ricevuto via e-mail.';
      });

      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await Supabase.instance.client.auth.verifyOTP(
        email: _email,
        token: code,
        type: OtpType.recovery,
      );

      if (response.user == null || response.session == null) {
        throw const AuthException('Codice non valido.');
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
        _step = _PasswordRecoveryStep.newPassword;
      });
    } on AuthException catch (error) {
      if (!mounted) {
        return;
      }

      // Il server risponde allo stesso modo per un codice sbagliato e per
      // uno scaduto.
      setState(() {
        _loading = false;
        _error =
            authProblemMessage(error) ??
            'Il codice non è corretto oppure è scaduto. '
                'Controllalo o fattene inviare uno nuovo.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
        _error =
            authProblemMessage(error) ??
            'Non è stato possibile verificare il codice. Riprova.';
      });
    }
  }

  Future<void> _updatePassword() async {
    closeKeyboard();

    final password = _passwordController.text;

    final confirmation = _confirmPasswordController.text;

    if (password.length < 6) {
      setState(() {
        _error = 'La password deve contenere almeno 6 caratteri.';
      });

      return;
    }

    if (password != confirmation) {
      setState(() {
        _error = 'Le due password non coincidono.';
      });

      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: password),
      );

      // Il codice OTP crea temporaneamente
      // una sessione autenticata.
      // Dopo il cambio password effettuiamo il logout
      // così l'utente torna all'accesso normale.
      try {
        await signOutOfRemind();
      } catch (_) {
        // La password è comunque cambiata.
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
        _step = _PasswordRecoveryStep.success;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
        _error = newPasswordErrorMessage(error);
      });
    }
  }

  /// Chi ha già ricevuto il codice (per esempio ha riaperto Remind dopo
  /// aver guardato la posta) non deve chiederne un altro.
  void _openCodeStep() {
    closeKeyboard();

    if (!_validEmail(_email)) {
      setState(() {
        _error = 'Scrivi l’e-mail a cui hai ricevuto il codice.';
      });
      return;
    }

    setState(() {
      _error = null;
      _step = _PasswordRecoveryStep.code;
    });
  }

  void _goBack() {
    if (_loading) {
      return;
    }
    closeKeyboard();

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
        Navigator.pop(context, _email);
        return;
    }
  }

  Future<void> _cancelRecovery() async {
    setState(() {
      _loading = true;
    });
    try {
      await signOutOfRemind();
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
    return PopScope(
      // Il tasto indietro fa come la freccia: torna al passo precedente e,
      // alla fine, riporta l'indirizzo nella pagina di accesso.
      canPop: !_loading && _step == _PasswordRecoveryStep.email,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _goBack();
        }
      },
      child: Scaffold(
        backgroundColor: _authBackground(context),
        body: HeaderSafeArea(
          child: Column(
            children: [
              PageHeader(
                title: _headerTitle,
                subtitle: _headerSubtitle,
                onBack: _step == _PasswordRecoveryStep.success ? null : _goBack,
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: switch (_step) {
                    _PasswordRecoveryStep.email => _buildEmailStep(),

                    _PasswordRecoveryStep.code => _buildCodeStep(),

                    _PasswordRecoveryStep.newPassword => _buildPasswordStep(),

                    _PasswordRecoveryStep.success => _buildSuccessStep(),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmailStep() {
    return FillOrScroll(
      key: const ValueKey('recovery-email'),
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('Indirizzo e-mail'),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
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
            decoration: darkFieldDecoration(
              hint: 'nome@email.it',
              error: _error != null,
            ),
          ),
          if (_error != null) _AuthError(_error!),
          const SizedBox(height: 18),
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.mail_outline_rounded,
                  size: 20,
                  color: _authAccentColor(context),
                ),
                const SizedBox(width: 11),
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
          const SizedBox(height: 18),
          const Spacer(),
          _RecoveryPrimaryButton(
            loading: _loading,
            text: 'Invia codice',
            onPressed: () => _sendCode(),
          ),
          Center(
            child: TextButton(
              onPressed: _loading ? null : _openCodeStep,
              style: TextButton.styleFrom(
                foregroundColor: _authAccentColor(context),
                minimumSize: const Size(0, 44),
              ),
              child: const Text(
                'Ho già un codice',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCodeStep() {
    return FillOrScroll(
      key: const ValueKey('recovery-code'),
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: _authIconSurfaceColor(context),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(
                Icons.mark_email_read_outlined,
                size: 34,
                color: _authAccentColor(context),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Center(
            child: Text(
              'Inserisci il codice',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Abbiamo inviato un codice di verifica a\n$_email',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: _authSecondaryTextColor(context),
              ),
            ),
          ),
          const SizedBox(height: 28),
          TextField(
            controller: _codeController,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 8,
            autofocus: true,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textInputAction: TextInputAction.done,
            style: TextStyle(
              fontSize: 25,
              letterSpacing: 12,
              fontWeight: FontWeight.w700,
              color: _authPrimaryTextColor(context),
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

              // Il codice può avere da 6 a 8 cifre: si verifica
              // quando lo si conferma, non appena ne ha 6.
            },
            decoration: darkFieldDecoration(
              hint: '••••••••',
              error: _error != null,
            ).copyWith(counterText: ''),
          ),
          if (_error != null) _AuthError(_error!),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _loading
                  ? null
                  : () {
                      _sendCode(resend: true);
                    },
              child: Text(
                'Non hai ricevuto il codice? Invia di nuovo',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _authAccentColor(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const FootnoteText(
            'Se non arriva, guarda anche nella posta indesiderata e controlla che l’e-mail sia giusta.',
          ),
          const SizedBox(height: 18),
          const Spacer(),
          _RecoveryPrimaryButton(
            loading: _loading,
            text: 'Verifica',
            onPressed: _verifyCode,
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordStep() {
    return FillOrScroll(
      key: const ValueKey('recovery-password'),
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  size: 20,
                  color: _authAccentColor(context),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    'E-mail verificata. Ora puoi scegliere una nuova password per il tuo account Remind.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: _authSecondaryTextColor(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const FieldLabel('Nuova password'),
          TextField(
            controller: _passwordController,
            obscureText: _hidePassword,
            autofillHints: const [AutofillHints.newPassword],
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              if (_error != null) {
                setState(() {
                  _error = null;
                });
              }
            },
            decoration: darkFieldDecoration(
              hint: 'Almeno 6 caratteri',
              error: _error != null,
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
                  color: _authFieldIconColor(context),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const FieldLabel('Conferma password'),
          TextField(
            controller: _confirmPasswordController,
            obscureText: _hideConfirmPassword,
            autofillHints: const [AutofillHints.newPassword],
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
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
            decoration: darkFieldDecoration(
              hint: 'Ripeti la password',
              error: _error != null,
              suffixIcon: IconButton(
                tooltip: _hideConfirmPassword
                    ? 'Mostra password'
                    : 'Nascondi password',
                onPressed: () {
                  setState(() {
                    _hideConfirmPassword = !_hideConfirmPassword;
                  });
                },
                icon: Icon(
                  _hideConfirmPassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: _authFieldIconColor(context),
                ),
              ),
            ),
          ),
          if (_error != null) _AuthError(_error!),
          const SizedBox(height: 18),
          const Spacer(),
          _RecoveryPrimaryButton(
            loading: _loading,
            text: 'Aggiorna password',
            onPressed: _updatePassword,
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessStep() {
    return FillOrScroll(
      key: const ValueKey('recovery-success'),
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
      child: Column(
        children: [
          const Spacer(),
          Container(
            width: 78,
            height: 78,
            decoration: const BoxDecoration(
              color: AppColors.buttonPurple,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: 40,
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Password aggiornata',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 9),
          Text(
            'La password del tuo account Remind è stata modificata correttamente. Ora puoi accedere utilizzando la nuova password.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.5,
              color: _authSecondaryTextColor(context),
            ),
          ),
          const Spacer(),
          PrimaryButton(text: 'Torna all’accesso', onPressed: _goBack),
        ],
      ),
    );
  }
}

class _RecoveryPrimaryButton extends StatelessWidget {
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
      height: 52,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.buttonPurple,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(kCardRadius),
          ),
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                text,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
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

  const ReadyScreen({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final firstName = trimmed.isEmpty
        ? ''
        : trimmed.split(RegExp(r'\s+')).first;

    // Come nella versione originale: un saluto semplice e
    // l'invito a scoprire le funzioni principali.
    return Scaffold(
      backgroundColor: _authBackground(context),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 32, 22, 24),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 74,
                height: 74,
                decoration: const BoxDecoration(
                  color: AppColors.buttonPurple,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 38,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                firstName.isEmpty ? 'Ciao' : 'Ciao, $firstName',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: _authPrimaryTextColor(context),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Prima di entrare, scopri in pochi secondi le funzioni che userai più spesso.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: _authSecondaryTextColor(context),
                ),
              ),
              const Spacer(),
              PrimaryButton(
                text: 'Scopri come funziona',
                onPressed: () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const TutorialScreen()),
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
