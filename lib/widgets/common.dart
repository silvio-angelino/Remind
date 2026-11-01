import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';



import '../theme/app_colors.dart';

import '../theme/theme_controller.dart';



bool _isDarkTheme(BuildContext context) =>

    Theme.of(context).brightness == Brightness.dark;



bool _isDarkThemeWithoutContext() {

  final mode = ThemeController.instance.value;



  switch (mode) {

    case ThemeMode.dark:

      return true;

    case ThemeMode.light:

      return false;

    case ThemeMode.system:

      return WidgetsBinding.instance.platformDispatcher.platformBrightness ==

          Brightness.dark;

  }

}



Color _surfaceColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.surface : Colors.white;



Color _iconSurfaceColor(BuildContext context) =>

    _isDarkTheme(context) ? const Color(0xFF2C2830) : const Color(0xFFF0EAF3);



Color _secondaryTextColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF5F5664);



Color _accentColor(BuildContext context) =>

    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;



Color _borderColor(BuildContext context) =>

    _isDarkTheme(context)

        ? Colors.white.withValues(alpha: 0.11)

        : const Color(0xFFD3C7D8);



class PageHeader extends StatelessWidget {

  final String title;

  final String subtitle;

  final VoidCallback? onBack;



  const PageHeader({

    super.key,

    required this.title,

    required this.subtitle,

    this.onBack,

  });



  @override

  Widget build(BuildContext context) {

    return Container(

      width: double.infinity,

      color: AppColors.purple,

      padding: const EdgeInsets.fromLTRB(

        22,

        18,

        22,

        26,

      ),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          if (onBack != null)

            TextButton.icon(

              onPressed: onBack,

              style: TextButton.styleFrom(

                padding: EdgeInsets.zero,

                foregroundColor: Colors.white,

              ),

              icon: const Icon(

                Icons.chevron_left_rounded,

                size: 22,

              ),

              label: const Text('Indietro'),

            ),

          if (onBack != null)

            const SizedBox(height: 12),

          Text(

            title,

            style: const TextStyle(

              fontSize: 32,

              height: 1.05,

              fontWeight: FontWeight.w800,

              letterSpacing: -0.7,

              color: Colors.white,

            ),

          ),

          const SizedBox(height: 9),

          Text(

            subtitle,

            style: const TextStyle(

              fontSize: 15,

              height: 1.45,

              color: Color(0xFFD8D0DC),

            ),

          ),

        ],

      ),

    );

  }

}



class PrimaryButton extends StatelessWidget {

  final String text;

  final VoidCallback onPressed;



  const PrimaryButton({

    super.key,

    required this.text,

    required this.onPressed,

  });



  @override

  Widget build(BuildContext context) {

    return SizedBox(

      width: double.infinity,

      height: 55,

      child: FilledButton(

        onPressed: onPressed,

        style: FilledButton.styleFrom(

          backgroundColor: AppColors.buttonPurple,

          foregroundColor: Colors.white,

          shape: RoundedRectangleBorder(

            borderRadius: BorderRadius.circular(17),

          ),

        ),

        child: Text(

          text,

          style: const TextStyle(

            fontSize: 17,

            fontWeight: FontWeight.w700,

          ),

        ),

      ),

    );

  }

}



class AppCard extends StatelessWidget {

  final Widget child;

  final EdgeInsetsGeometry padding;



  const AppCard({

    super.key,

    required this.child,

    this.padding = const EdgeInsets.all(17),

  });



  @override

  Widget build(BuildContext context) {

    return Container(

      width: double.infinity,

      padding: padding,

      decoration: BoxDecoration(

        color: _surfaceColor(context),

        borderRadius: BorderRadius.circular(22),

        border: Border.all(

          color: _borderColor(context),

        ),

      ),

      child: child,

    );

  }

}



class FieldLabel extends StatelessWidget {

  final String text;



  const FieldLabel(

    this.text, {

    super.key,

  });



  @override

  Widget build(BuildContext context) {

    return Padding(

      padding: const EdgeInsets.only(

        left: 2,

        bottom: 7,

      ),

      child: Text(

        text,

        style: TextStyle(

          fontSize: 13,

          fontWeight: FontWeight.w600,

          color: _secondaryTextColor(context),

        ),

      ),

    );

  }

}



InputDecoration darkFieldDecoration({

  required String hint,

  bool error = false,

  Widget? suffixIcon,

}) {

  final dark = _isDarkThemeWithoutContext();



  final borderColor = error

      ? (dark ? AppColors.lightPurple : AppColors.purple)

      : dark

          ? Colors.white.withAlpha(34)

          : const Color(0xFFCFC3D4);



  final hintColor = dark

      ? Colors.white.withAlpha(105)

      : const Color(0xFF675D6B);



  final fillColor = dark

      ? AppColors.surfaceAlt

      : const Color(0xFFFAF8FB);



  final focusColor = dark

      ? AppColors.lightPurple

      : AppColors.purple;



  return InputDecoration(

    hintText: hint,

    hintStyle: TextStyle(

      color: hintColor,

    ),

    filled: true,

    fillColor: fillColor,

    suffixIcon: suffixIcon,

    contentPadding: const EdgeInsets.symmetric(

      horizontal: 15,

      vertical: 16,

    ),

    enabledBorder: OutlineInputBorder(

      borderRadius: BorderRadius.circular(15),

      borderSide: BorderSide(

        color: borderColor,

        width: 1.15,

      ),

    ),

    focusedBorder: OutlineInputBorder(

      borderRadius: BorderRadius.circular(15),

      borderSide: BorderSide(

        color: focusColor,

        width: 1.55,

      ),

    ),

  );

}



class SettingRow extends StatelessWidget {

  final IconData icon;

  final String title;

  final String? subtitle;

  final Widget? trailing;

  final VoidCallback? onTap;



  const SettingRow({

    super.key,

    required this.icon,

    required this.title,

    this.subtitle,

    this.trailing,

    this.onTap,

  });



  @override

  Widget build(BuildContext context) {

    return InkWell(

      onTap: onTap,

      borderRadius: BorderRadius.circular(15),

      child: Padding(

        padding: const EdgeInsets.symmetric(

          vertical: 12,

        ),

        child: Row(

          children: [

            Container(

              width: 38,

              height: 38,

              decoration: BoxDecoration(

                color: _iconSurfaceColor(context),

                borderRadius: BorderRadius.circular(12),

              ),

              child: Icon(

                icon,

                size: 20,

                color: _accentColor(context),

              ),

            ),

            const SizedBox(width: 12),

            Expanded(

              child: Column(

                crossAxisAlignment: CrossAxisAlignment.start,

                children: [

                  Text(

                    title,

                    style: const TextStyle(

                      fontSize: 15,

                      fontWeight: FontWeight.w600,

                    ),

                  ),

                  if (subtitle != null) ...[

                    const SizedBox(height: 3),

                    Text(

                      subtitle!,

                      style: TextStyle(

                        fontSize: 12,

                        color: _secondaryTextColor(context),

                      ),

                    ),

                  ],

                ],

              ),

            ),

            ?trailing,

          ],

        ),

      ),

    );

  }

}



// ==========================================================

// ERRORI MOSTRATI ALL'UTENTE

// ==========================================================



String friendlyErrorMessage(

  Object error, {

  String fallback = 'Si è verificato un problema. Riprova.',

}) {

  if (kDebugMode) {

    debugPrint('[Remind] $error');

  }



  final raw = error.toString().toLowerCase();



  if (raw.contains('socketexception') ||

      raw.contains('failed host lookup') ||

      raw.contains('network') ||

      raw.contains('network request failed') ||

      raw.contains('clientexception') ||

      raw.contains('connection refused') ||

      raw.contains('connection closed')) {

    return 'Controlla la connessione a Internet e riprova.';

  }



  if (raw.contains('timeout') ||

      raw.contains('timed out') ||

      raw.contains('deadline exceeded')) {

    return 'L’operazione sta impiegando troppo tempo. Riprova.';

  }



  if (raw.contains('jwt') ||

      raw.contains('session') && raw.contains('expired') ||

      raw.contains('refresh token') ||

      raw.contains('not authenticated')) {

    return 'La sessione è scaduta. Accedi nuovamente.';

  }



  if (raw.contains('rate limit') ||

      raw.contains('too many requests') ||

      raw.contains('too many attempts') ||

      raw.contains('statuscode: 429') ||

      raw.contains('status: 429')) {

    return 'Hai effettuato troppi tentativi in poco tempo. Attendi e riprova.';

  }



  if (raw.contains('permission denied') ||

      raw.contains('row level security') ||

      raw.contains('forbidden') ||

      raw.contains('statuscode: 403') ||

      raw.contains('status: 403')) {

    return 'Non hai i permessi per completare questa operazione.';

  }



  return fallback;

}



void showFriendlyErrorSnackBar(

  BuildContext context,

  Object error, {

  String fallback = 'Si è verificato un problema. Riprova.',

}) {

  final message = friendlyErrorMessage(

    error,

    fallback: fallback,

  );



  ScaffoldMessenger.of(context).showSnackBar(

    SnackBar(

      content: Text(message),

    ),

  );

}


