import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/auth_screens.dart';
import 'screens/startup_screen.dart';
import 'state/app_state.dart';
import 'theme/app_colors.dart';
import 'theme/theme_controller.dart';
import 'widgets/common.dart';

class RemindApp extends StatefulWidget {
  final AppState state;

  const RemindApp({super.key, required this.state});

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  /// La sessione è finita senza che l'utente sia uscito: qualunque pagina
  /// sia aperta, si torna all'accesso, che spiega perché. (All'avvio ci
  /// pensa la schermata iniziale.)
  static void showSessionEnded() {
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()),
      (_) => false,
    );
  }

  static ThemeData darkTheme() => _RemindAppState.darkTheme();
  static ThemeData lightTheme() => _RemindAppState.lightTheme();

  @override
  State<RemindApp> createState() => _RemindAppState();
}

class _RemindAppState extends State<RemindApp> {
  // Temi esposti anche ai test tramite RemindApp.darkTheme/lightTheme.

  static ThemeData darkTheme() {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.purple,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.buttonPurple,
          secondary: AppColors.lightPurple,
          surface: AppColors.surface,
          onSurface: Colors.white,
        );

    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: AppColors.background,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.white.withValues(alpha: 0.06),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
        },
      ),
      canvasColor: AppColors.surface,
      colorScheme: colorScheme,
      cardColor: AppColors.surface,
      dividerColor: Colors.white.withValues(alpha: 0.10),
      disabledColor: Colors.white.withValues(alpha: 0.32),
      textTheme: const TextTheme().apply(
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),
      iconTheme: const IconThemeData(color: Colors.white),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.purple,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.buttonPurple,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.buttonPurple.withValues(
            alpha: 0.34,
          ),
          disabledForegroundColor: Colors.white.withValues(alpha: 0.56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.lightPurple),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.surfaceAlt,
        elevation: 0,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: AppColors.lightPurple,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        modalBackgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      popupMenuTheme: const PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        textStyle: TextStyle(color: Colors.white),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        hintStyle: const TextStyle(color: AppColors.textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: AppColors.lightPurple,
            width: 1.5,
          ),
        ),
      ),
      datePickerTheme: const DatePickerThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      timePickerTheme: const TimePickerThemeData(
        backgroundColor: AppColors.surface,
      ),
      cupertinoOverrideTheme: const CupertinoThemeData(
        brightness: Brightness.dark,
        primaryColor: AppColors.lightPurple,
        textTheme: CupertinoTextThemeData(
          primaryColor: AppColors.lightPurple,
          textStyle: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 17,
            color: Colors.white,
          ),
          actionTextStyle: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 17,
            color: AppColors.lightPurple,
          ),
        ),
      ),
    );
  }

  static ThemeData lightTheme() {
    const background = Color(0xFFF2EFF4);
    const surface = Color(0xFFFFFFFF);
    const surfaceAlt = Color(0xFFF4F0F6);
    const text = Color(0xFF241F27);
    const secondaryText = Color(0xFF6C6570);
    const border = Color(0xFFD9CFDE);
    const divider = Color(0xFFE6DFE9);

    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.purple,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.purple,
          secondary: AppColors.buttonPurple,
          surface: surface,
          onSurface: text,
        );

    return ThemeData(
      brightness: Brightness.light,
      useMaterial3: true,
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: background,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.black.withValues(alpha: 0.05),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
        },
      ),
      canvasColor: surface,
      colorScheme: colorScheme,
      cardColor: surface,
      dividerColor: divider,
      disabledColor: const Color(0xFFA8A0AB),
      textTheme: const TextTheme().apply(bodyColor: text, displayColor: text),
      iconTheme: const IconThemeData(color: text),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.purple,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.buttonPurple,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.buttonPurple.withValues(
            alpha: 0.30,
          ),
          disabledForegroundColor: Colors.white.withValues(alpha: 0.72),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          backgroundColor: surface,
          side: const BorderSide(color: border, width: 1.15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.purple),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF342F37),
        elevation: 0,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: AppColors.lightPurple,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        modalBackgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      popupMenuTheme: const PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        textStyle: TextStyle(color: text),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: const TextStyle(color: secondaryText),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.purple, width: 1.5),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        textColor: text,
        iconColor: secondaryText,
      ),
      datePickerTheme: const DatePickerThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: surfaceAlt,
        headerForegroundColor: text,
      ),
      timePickerTheme: const TimePickerThemeData(backgroundColor: surface),
      tooltipTheme: const TooltipThemeData(
        decoration: BoxDecoration(
          color: Color(0xFF342F37),
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
        textStyle: TextStyle(color: Colors.white),
      ),
      cupertinoOverrideTheme: const CupertinoThemeData(
        brightness: Brightness.light,
        primaryColor: AppColors.purple,
        textTheme: CupertinoTextThemeData(
          primaryColor: AppColors.purple,
          textStyle: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 17,
            color: Color(0xFF241F27),
          ),
          actionTextStyle: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 17,
            color: AppColors.purple,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      notifier: widget.state,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: ThemeController.instance,
        builder: (context, themeMode, _) {
          return MaterialApp(
            navigatorKey: RemindApp.navigatorKey,
            debugShowCheckedModeBanner: false,
            title: 'Remind',
            locale: const Locale('it', 'IT'),
            supportedLocales: const [Locale('it', 'IT')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            themeMode: themeMode,
            theme: _RemindAppState.lightTheme(),
            darkTheme: _RemindAppState.darkTheme(),
            builder: (context, child) => _PhoneFrame(child: child!),
            home: const StartupScreen(),
          );
        },
      ),
    );
  }
}

/// Le cose che riguardano tutto lo schermo: i colori delle barre del
/// telefono e l'orientamento. Sui telefoni Remind resta in verticale, come
/// è disegnata; sui tablet gira liberamente.
class _PhoneFrame extends StatefulWidget {
  final Widget child;

  const _PhoneFrame({required this.child});

  @override
  State<_PhoneFrame> createState() => _PhoneFrameState();
}

class _PhoneFrameState extends State<_PhoneFrame> {
  bool? _portraitOnly;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }

    final side = MediaQuery.sizeOf(context).shortestSide;
    // All'avvio Android può non aver ancora detto quanto è grande.
    if (side == 0) {
      return;
    }

    final portraitOnly = side < 600;
    if (portraitOnly != _portraitOnly) {
      _portraitOnly = portraitOnly;
      SystemChrome.setPreferredOrientations([
        if (portraitOnly) DeviceOrientation.portraitUp,
      ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBarsStyle(
        context,
        lightStatusIcons: Theme.of(context).brightness == Brightness.dark,
      ),
      child: widget.child,
    );
  }
}
