import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../state/app_state.dart';
import 'auth_screens.dart';
import 'shell_screen.dart';
import 'pending_approval_screen.dart';
import '../services/account_approval_notice_service.dart';

class StartupScreen extends StatefulWidget {
  const StartupScreen({
    super.key,
  });

  @override
  State<StartupScreen> createState() =>
      _StartupScreenState();
}

class _StartupScreenState
    extends State<StartupScreen> {
  Widget? _destination;

  bool _showLoadError = false;
  bool _retrying = false;
  bool _bootstrapping = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback(
      (_) {
        _bootstrap(
          showMinimumSplash: true,
        );
      },
    );
  }

  // ========================================================
  // AVVIO APP
  // ========================================================

  Future<void> _bootstrap({
    required bool showMinimumSplash,
  }) async {
    if (_bootstrapping) {
      return;
    }

    _bootstrapping = true;

    if (mounted) {
      setState(() {
        _showLoadError = false;
      });
    }

    final minimumSplash =
        showMinimumSplash
            ? Future<void>.delayed(
                const Duration(
                  milliseconds: 1200,
                ),
              )
            : Future<void>.value();

    Widget? destination;

    bool loadFailed = false;

    try {
      final client =
          Supabase.instance.client;

      final session =
          client.auth.currentSession;

      // ====================================================
      // NESSUNA SESSIONE
      //
      // In questo caso l'utente non ha effettuato l'accesso,
      // quindi mostriamo normalmente la schermata Welcome.
      // ====================================================

      if (session == null) {
        destination =
            const WelcomeScreen();
      } else {
        // ==================================================
        // SESSIONE PRESENTE
        //
        // Proviamo a caricare i dati dell'utente.
        //
        // IMPORTANTE:
        // se il caricamento fallisce NON facciamo signOut().
        //
        // Un problema di rete o Supabase non deve essere
        // interpretato come account non valido.
        // ==================================================

        try {
          final loaded =
              await AppScope.of(
            context,
          ).loadCurrentUserData();

          if (loaded) {
            destination =
                const ShellScreen();
          } else {
            // Non confondere un profilo in attesa con un errore
            // di rete o con una sessione non valida.
            final result = await client.rpc('remind_my_link_status_v2');
            final status = result is Map ? result['status']?.toString() : null;
            if (status == 'pending' || status == 'rejected') {
              destination = const PendingApprovalScreen();
            } else {
              loadFailed = true;
            }
          }
        } catch (_) {
          loadFailed = true;
        }
      }
    } catch (_) {
      // ====================================================
      // Anche un errore generale durante lo startup
      // NON deve cancellare la sessione.
      // ====================================================

      final session =
          Supabase
              .instance
              .client
              .auth
              .currentSession;

      if (session == null) {
        destination =
            const WelcomeScreen();
      } else {
        loadFailed = true;
      }
    }

    await minimumSplash;

    _bootstrapping = false;

    if (!mounted) {
      return;
    }

    if (loadFailed) {
      setState(() {
        _destination = null;
        _showLoadError = true;
        _retrying = false;
      });

      return;
    }

    setState(() {
      _destination =
          destination ??
              const WelcomeScreen();

      _showLoadError = false;
      _retrying = false;
    });

    if (destination is ShellScreen) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        try {
          await showAccountApprovalNotice(context);
        } catch (_) {
          // Se la lettura fallisce, il messaggio resta non letto.
        }
      });
    }
  }

  // ========================================================
  // RIPROVA
  // ========================================================

  Future<void> _retry() async {
    if (_retrying ||
        _bootstrapping) {
      return;
    }

    setState(() {
      _retrying = true;
    });

    await _bootstrap(
      showMinimumSplash: false,
    );
  }

  // ========================================================
  // LOGOUT ESPLICITO
  //
  // Il logout viene eseguito SOLO quando l'utente lo chiede.
  // ========================================================

  Future<void> _logout() async {
    if (_retrying ||
        _bootstrapping) {
      return;
    }

    setState(() {
      _retrying = true;
    });

    try {
      await Supabase
          .instance
          .client
          .auth
          .signOut();
    } catch (_) {
      if (mounted) {
        setState(() {
          _retrying = false;
        });
      }

      return;
    }

    if (!mounted) {
      return;
    }

    AppScope.of(
      context,
    ).clearRemoteData();

    setState(() {
      _destination =
          const WelcomeScreen();

      _showLoadError = false;
      _retrying = false;
    });
  }

  // ========================================================
  // BUILD
  // ========================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    Widget child;

    if (_destination != null) {
      child =
          _destination!;
    } else if (_showLoadError) {
      child =
          _StartupLoadErrorView(
        retrying:
            _retrying,
        onRetry:
            _retry,
        onLogout:
            _logout,
      );
    } else {
      child =
          const _SplashView(
        key:
            ValueKey(
          'remind-splash',
        ),
      );
    }

    return AnimatedSwitcher(
      duration:
          const Duration(
        milliseconds: 280,
      ),
      switchInCurve:
          Curves.easeOut,
      switchOutCurve:
          Curves.easeIn,
      child:
          child,
    );
  }
}

// ==========================================================
// SPLASH SCREEN ORIGINALE
// ==========================================================

class _SplashView
    extends StatelessWidget {
  const _SplashView({
    super.key,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final isDark =
        Theme.of(context)
                .brightness ==
            Brightness.dark;

    final backgroundColor =
        isDark
            ? const Color(
                0xFF232323,
              )
            : Theme.of(context)
                .scaffoldBackgroundColor;

    final remindColor =
        isDark
            ? const Color(
                0xFFDADADA,
              )
            : const Color(
                0xFF241F27,
              );

    return Scaffold(
      key:
          const ValueKey(
        'startup-splash',
      ),
      backgroundColor:
          backgroundColor,
      body:
          SafeArea(
        child:
            Stack(
          children: [
            Center(
              child:
                  Container(
                width:
                    78,
                height:
                    78,
                decoration:
                    BoxDecoration(
                  color:
                      const Color(
                    0xFF705789,
                  ),
                  borderRadius:
                      BorderRadius
                          .circular(
                    24,
                  ),
                ),
                child:
                    const Icon(
                  Icons
                      .calendar_month_outlined,
                  size:
                      39,
                  color:
                      Colors.white,
                ),
              ),
            ),
            Positioned(
              left:
                  0,
              right:
                  0,
              bottom:
                  70,
              child:
                  Text(
                'Remind',
                textAlign:
                    TextAlign
                        .center,
                style:
                    TextStyle(
                  color:
                      remindColor,
                  fontSize:
                      20,
                  fontWeight:
                      FontWeight
                          .w600,
                  fontStyle:
                      FontStyle
                          .italic,
                  letterSpacing:
                      -0.2,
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
// ERRORE TEMPORANEO DI CARICAMENTO
// ==========================================================

class _StartupLoadErrorView
    extends StatelessWidget {
  final bool retrying;

  final VoidCallback onRetry;

  final VoidCallback onLogout;

  const _StartupLoadErrorView({
    required this.retrying,
    required this.onRetry,
    required this.onLogout,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final isDark =
        Theme.of(context)
                .brightness ==
            Brightness.dark;

    final backgroundColor =
        isDark
            ? const Color(
                0xFF232323,
              )
            : Theme.of(context)
                .scaffoldBackgroundColor;

    final primaryTextColor =
        isDark
            ? Colors.white
            : const Color(
                0xFF241F27,
              );

    final secondaryTextColor =
        isDark
            ? const Color(
                0xFFBDB6C1,
              )
            : const Color(
                0xFF726B76,
              );

    final surfaceColor =
        isDark
            ? const Color(
                0xFF302D32,
              )
            : Colors.white;

    return Scaffold(
      key:
          const ValueKey(
        'startup-load-error',
      ),
      backgroundColor:
          backgroundColor,
      body:
          SafeArea(
        child:
            Padding(
          padding:
              const EdgeInsets
                  .fromLTRB(
            28,
            28,
            28,
            24,
          ),
          child:
              Column(
            children: [
              const Spacer(),

              // ==================================================
              // ICONA
              // ==================================================

              Container(
                width:
                    76,
                height:
                    76,
                decoration:
                    BoxDecoration(
                  color:
                      surfaceColor,
                  borderRadius:
                      BorderRadius
                          .circular(
                    24,
                  ),
                ),
                child:
                    const Icon(
                  Icons
                      .cloud_off_outlined,
                  size:
                      35,
                  color:
                      Color(
                    0xFF705789,
                  ),
                ),
              ),

              const SizedBox(
                height:
                    24,
              ),

              Text(
                'Non riusciamo a caricare i tuoi dati',
                textAlign:
                    TextAlign
                        .center,
                style:
                    TextStyle(
                  fontSize:
                      23,
                  height:
                      1.15,
                  fontWeight:
                      FontWeight
                          .w700,
                  color:
                      primaryTextColor,
                ),
              ),

              const SizedBox(
                height:
                    12,
              ),

              Text(
                'La tua sessione è ancora attiva. '
                'Potrebbe trattarsi di un problema temporaneo '
                'di connessione o del servizio. Riprova tra poco.',
                textAlign:
                    TextAlign
                        .center,
                style:
                    TextStyle(
                  fontSize:
                      14,
                  height:
                      1.5,
                  color:
                      secondaryTextColor,
                ),
              ),

              const Spacer(),

              // ==================================================
              // RIPROVA
              // ==================================================

              SizedBox(
                width:
                    double.infinity,
                height:
                    54,
                child:
                    FilledButton(
                  onPressed:
                      retrying
                          ? null
                          : onRetry,
                  style:
                      FilledButton
                          .styleFrom(
                    backgroundColor:
                        const Color(
                      0xFF705789,
                    ),
                    foregroundColor:
                        Colors.white,
                    shape:
                        RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius
                              .circular(
                        17,
                      ),
                    ),
                  ),
                  child:
                      retrying
                          ? const SizedBox(
                              width:
                                  22,
                              height:
                                  22,
                              child:
                                  CircularProgressIndicator(
                                strokeWidth:
                                    2,
                                color:
                                    Colors.white,
                              ),
                            )
                          : const Text(
                              'Riprova',
                              style:
                                  TextStyle(
                                fontSize:
                                    16,
                                fontWeight:
                                    FontWeight
                                        .w700,
                              ),
                            ),
                ),
              ),

              const SizedBox(
                height:
                    7,
              ),

              // ==================================================
              // LOGOUT MANUALE
              // ==================================================

              TextButton(
                onPressed:
                    retrying
                        ? null
                        : onLogout,
                child:
                    Text(
                  'Esci dall’account',
                  style:
                      TextStyle(
                    color:
                        isDark
                            ? const Color(
                                0xFFC7B0DB,
                              )
                            : const Color(
                                0xFF705789,
                              ),
                    fontWeight:
                        FontWeight
                            .w600,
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