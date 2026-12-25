import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show FunctionException, PostgrestException;

import '../theme/app_colors.dart';

import '../theme/theme_controller.dart';
import '../utils/date_labels.dart';
import 'remind_icon.dart';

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

Color _secondaryTextColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.textSecondary : const Color(0xFF5F5664);

Color _accentColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;

// ==========================================================
// AREA SICURA CON INTESTAZIONE
//
// Sostituisce SafeArea nelle schermate che iniziano con
// un'intestazione viola: colora anche l'area della barra di
// stato (notch / isola dinamica), così l'intestazione arriva
// fino al bordo superiore invece di lasciare una striscia grigia.
// Imposta anche le icone della barra di stato (chiare o scure)
// in base al colore.
// ==========================================================

/// Le barre del telefono: in alto l'ora e la batteria, in basso i tasti
/// (o la linea) di Android. In basso prendono il colore dell'app, così
/// non resta una striscia nera sotto il tema chiaro.
SystemUiOverlayStyle systemBarsStyle(
  BuildContext context, {
  required bool lightStatusIcons,
}) {
  final dark = _isDarkTheme(context);
  return (lightStatusIcons
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark)
      .copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Theme.of(context).scaffoldBackgroundColor,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      );
}

class HeaderSafeArea extends StatelessWidget {
  final Widget child;
  final bool bottom;
  final Color? statusBarColor;

  const HeaderSafeArea({
    super.key,
    required this.child,
    this.bottom = true,
    this.statusBarColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = statusBarColor ?? AppColors.purple;
    final top = MediaQuery.paddingOf(context).top;
    final darkBackground =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBarsStyle(context, lightStatusIcons: darkBackground),
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: top,
            color: color,
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: SafeArea(top: false, bottom: bottom, child: child),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================================
// RISPOSTA AL TOCCO (stile iOS)
//
// Mentre si tiene premuto, la scheda si abbassa appena (scale)
// oppure, per le righe delle liste, lo sfondo si illumina
// (highlight). Nessuna onda in stile Material.
// ==========================================================

class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool highlight;
  final BorderRadius? borderRadius;

  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.highlight = false,
    this.borderRadius,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value && mounted) {
      setState(() {
        _pressed = value;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    Widget child = widget.child;

    if (widget.highlight) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      child = AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: _pressed
              ? (dark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.black.withValues(alpha: 0.045))
              : Colors.transparent,
          borderRadius: widget.borderRadius,
        ),
        child: child,
      );
    } else {
      child = AnimatedScale(
        scale: _pressed ? 0.975 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: child,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _setPressed(true) : null,
      onTapUp: enabled ? (_) => _setPressed(false) : null,
      onTapCancel: enabled ? () => _setPressed(false) : null,
      onTap: widget.onTap,
      child: child,
    );
  }
}

class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;

  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: double.infinity,
          color: AppColors.purple,
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (onBack != null || trailing != null) ...[
                Row(
                  children: [
                    if (onBack != null)
                      TextButton.icon(
                        onPressed: onBack,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.chevron_left_rounded, size: 22),
                        label: const Text('Indietro'),
                      ),
                    const Spacer(),
                    ?trailing,
                  ],
                ),
                const SizedBox(height: 12),
              ],
              LayoutBuilder(
                builder: (context, constraints) => Text(
                  title,
                  style: fitLongestWord(
                    context,
                    title,
                    const TextStyle(
                      fontSize: 32,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.7,
                      color: Colors.white,
                    ),
                    constraints.maxWidth,
                  ),
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 9),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.45,
                    color: Color(0xFFE6E0EA),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Pagina secondaria con l'intestazione di tutta l'app: «‹ Indietro»,
/// titolo grande e, a destra, un'azione (per esempio «Aggiorna»).
/// Sotto il titolo può stare una barra (per esempio le schede).
class HeaderPage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final PreferredSizeWidget? bottom;
  final Widget body;
  final Color? backgroundColor;
  final Widget? floatingActionButton;

  /// Falso per le pagine da cui non si torna indietro.
  final bool showBack;

  const HeaderPage({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.bottom,
    required this.body,
    this.backgroundColor,
    this.floatingActionButton,
    this.showBack = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          backgroundColor ?? Theme.of(context).scaffoldBackgroundColor,
      floatingActionButton: floatingActionButton,
      body: HeaderSafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: title,
              subtitle: subtitle,
              onBack: showBack ? () => Navigator.of(context).maybePop() : null,
              trailing: trailing == null
                  ? null
                  : IconTheme.merge(
                      data: const IconThemeData(color: Colors.white),
                      child: trailing!,
                    ),
            ),
            if (bottom != null)
              ColoredBox(color: AppColors.purple, child: bottom),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;

  /// Mentre si aspetta una risposta: non si può toccare di nuovo.
  final bool loading;

  const PrimaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.loading = false,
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
          disabledBackgroundColor: AppColors.buttonPurple.withValues(
            alpha: 0.6,
          ),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(kCardRadius),
          ),
        ),
        child: loading
            ? Semantics(
                label: text,
                child: const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              )
            // Con i caratteri grandi il testo si stringe, non si taglia.
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
      ),
    );
  }
}

/// Larghezza di [value] su una sola riga, con lo stile e la grandezza del
/// testo scelta sul telefono.
double textLineWidth(BuildContext context, String value, TextStyle? style) {
  final painter = TextPainter(
    text: TextSpan(
      text: value,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    maxLines: 1,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// Larghezza della parola più lunga di [text].
double longestWordWidth(BuildContext context, String text, TextStyle? style) {
  var longest = 0.0;
  for (final word in text.split(RegExp(r'\s+'))) {
    longest = math.max(longest, textLineWidth(context, word, style));
  }
  return longest;
}

/// Lo stile, rimpicciolito quanto basta perché con i caratteri molto
/// grandi nessuna parola si spezzi a metà.
TextStyle fitLongestWord(
  BuildContext context,
  String text,
  TextStyle style,
  double maxWidth,
) {
  final size = style.fontSize;
  if (size == null || !maxWidth.isFinite || maxWidth <= 0) {
    return style;
  }
  final longest = longestWordWidth(context, text, style);
  return longest <= maxWidth
      ? style
      : style.copyWith(fontSize: size * maxWidth / longest * 0.99);
}

/// Chiude la tastiera e la lascia chiusa: togliendo il cursore proprio dal
/// campo, non ricompare quando si torna da un pannello o da una finestra.
void closeKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

/// Riempie lo schermo, con il pulsante in basso; quando non ci sta tutto
/// (tastiera aperta, caratteri grandi, telefono piccolo) scorre.
class FillOrScroll extends StatelessWidget {
  final EdgeInsets padding;
  final Widget child;

  const FillOrScroll({super.key, required this.padding, required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight,
            minWidth: constraints.maxWidth,
          ),
          child: IntrinsicHeight(
            child: Padding(padding: padding, child: child),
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
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: cardDecoration(context),
      child: child,
    );
  }
}

class FieldLabel extends StatelessWidget {
  final String text;

  const FieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 7),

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

  final hintColor = dark
      ? Colors.white.withValues(alpha: 0.38)
      : const Color(0xFF8A828E);

  final fillColor = dark ? AppColors.surface : Colors.white;

  final focusColor = dark ? AppColors.lightPurple : AppColors.purple;

  final errorColor = dark ? const Color(0xFFE59A9A) : const Color(0xFFB04848);

  OutlineInputBorder outline(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: width),
  );

  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: hintColor),
    filled: true,
    fillColor: fillColor,
    suffixIcon: suffixIcon,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    // Nessun contorno a riposo: il campo si distingue per il
    // colore. Il contorno compare solo mentre si scrive o se
    // c'è un errore.
    border: outline(Colors.transparent, 0),
    enabledBorder: error
        ? outline(errorColor, 1.2)
        : outline(Colors.transparent, 0),
    focusedBorder: outline(error ? errorColor : focusColor, 1.5),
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
    return GroupedRow(
      icon: icon,
      title: title,
      subtitle: subtitle,
      trailing: trailing,
      onTap: onTap,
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

  // Messaggi scritti apposta per l'utente: quelli del database
  // (RAISE EXCEPTION, sempre in italiano), quelli delle funzioni del
  // server ({ok: false, error: '...'}) e quelli dell'app
  // (Exception('...')). Si mostrano così come sono.
  if (error is PostgrestException && error.code == 'P0001') {
    final message = error.message.trim();
    if (message.isNotEmpty) {
      return message.endsWith('.') ? message : '$message.';
    }
  }
  if (error is FunctionException && error.status >= 400 && error.status < 500) {
    final details = error.details;
    final message = details is Map ? details['error'] : null;
    if (message is String && message.trim().isNotEmpty) {
      return message.trim();
    }
  }
  final text = error.toString();
  if (error is Exception && text.startsWith('Exception: ')) {
    final message = text.substring('Exception: '.length).trim();
    if (message.isNotEmpty) {
      return message;
    }
  }

  final raw = text.toLowerCase();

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
  final message = friendlyErrorMessage(error, fallback: fallback);

  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

// ==========================================================
// RIQUADRI E LISTE
//
// Un solo modo di disegnare i riquadri in tutta l'app, come
// nelle app di sistema: superficie piena senza bordo, angoli
// moderati, separatori sottili allineati al testo e icone
// semplici, senza quadratini colorati intorno.
// ==========================================================

const double kCardRadius = 14;

Color cardSurfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.surface : Colors.white;

Color separatorColor(BuildContext context) => _isDarkTheme(context)
    ? Colors.white.withValues(alpha: 0.09)
    : const Color(0xFF3C3C43).withValues(alpha: 0.14);

Color primaryTextColorOf(BuildContext context) =>
    _isDarkTheme(context) ? Colors.white : const Color(0xFF241F27);

Color secondaryTextColorOf(BuildContext context) =>
    _secondaryTextColor(context);

Color tertiaryTextColorOf(BuildContext context) => _isDarkTheme(context)
    ? Colors.white.withValues(alpha: 0.32)
    : const Color(0xFF3C3C43).withValues(alpha: 0.32);

Color accentColorOf(BuildContext context) => _accentColor(context);

Color destructiveColorOf(BuildContext context) =>
    _isDarkTheme(context) ? const Color(0xFFFF8A80) : const Color(0xFFC62828);

/// Lo sfondo del pulsante che conferma un'eliminazione o un rifiuto.
const Color kDestructiveButtonColor = Color(0xFF9E4545);

BoxDecoration cardDecoration(
  BuildContext context, {
  double radius = kCardRadius,
}) {
  return BoxDecoration(
    color: cardSurfaceColor(context),
    borderRadius: BorderRadius.circular(radius),
  );
}

/// Titolo di sezione ("Notifiche", "In arrivo"...), con un
/// eventuale elemento sulla destra (per esempio un collegamento).
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const SectionHeader(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              height: 1.15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: primaryTextColorOf(context),
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Collegamento testuale accanto a un titolo di sezione.
class SectionLink extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const SectionLink({super.key, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Padding(
        // Area comoda da toccare, più grande del testo.
        padding: const EdgeInsets.fromLTRB(12, 11, 0, 11),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: accentColorOf(context),
          ),
        ),
      ),
    );
  }
}

/// Testo esplicativo sotto un gruppo, al posto dei riquadri
/// informativi con l'icona "i".
class FootnoteText extends StatelessWidget {
  final String text;
  final TextAlign textAlign;

  const FootnoteText(this.text, {super.key, this.textAlign = TextAlign.start});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: textAlign,
      style: TextStyle(
        fontSize: 13,
        height: 1.38,
        color: secondaryTextColorOf(context),
      ),
    );
  }
}

/// Gruppo di righe su un'unica superficie, con titolo e nota
/// facoltativi (lo schema delle impostazioni di sistema).
class GroupedSection extends StatelessWidget {
  final String? title;
  final Widget? titleTrailing;
  final String? footer;
  final List<Widget> children;

  /// Da dove partono i separatori: allineati al testo delle righe.
  final double dividerIndent;

  const GroupedSection({
    super.key,
    this.title,
    this.titleTrailing,
    this.footer,
    required this.children,
    this.dividerIndent = 16,
  });

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(
          Padding(
            padding: EdgeInsets.only(left: dividerIndent),
            child: Container(height: 0.7, color: separatorColor(context)),
          ),
        );
      }
      rows.add(children[i]);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[
          SectionHeader(title!, trailing: titleTrailing),
          const SizedBox(height: 10),
        ],
        DecoratedBox(
          decoration: cardDecoration(context),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(kCardRadius),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows,
            ),
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: FootnoteText(footer!),
          ),
      ],
    );
  }
}

/// Riga di una lista: icona semplice, titolo, sottotitolo e a
/// destra un valore, un interruttore oppure la freccia.
class GroupedRow extends StatelessWidget {
  final IconData? icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final int subtitleMaxLines;
  final String? value;
  final Widget? trailing;
  final bool? showChevron;
  final bool destructive;

  /// Fa qualcosa subito, senza aprire una pagina: titolo viola, niente
  /// freccia.
  final bool action;
  final VoidCallback? onTap;

  const GroupedRow({
    super.key,
    this.icon,
    this.iconColor,
    required this.title,
    this.subtitle,
    this.subtitleMaxLines = 2,
    this.value,
    this.trailing,
    this.showChevron,
    this.destructive = false,
    this.action = false,
    this.onTap,
  });

  /// Rientro dei separatori quando le righe hanno l'icona.
  static const double iconIndent = 56;

  @override
  Widget build(BuildContext context) {
    final titleColor = destructive
        ? destructiveColorOf(context)
        : action
        ? accentColorOf(context)
        : primaryTextColorOf(context);
    final chevron =
        showChevron ?? (onTap != null && trailing == null && !action);
    final titleStyle = TextStyle(
      fontSize: 16,
      height: 1.25,
      fontWeight: FontWeight.w500,
      color: titleColor,
    );

    return Pressable(
      highlight: true,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 11, 14, 11),
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                if (icon != null) ...[
                  SizedBox(
                    width: 26,
                    child: Icon(
                      icon,
                      size: 22,
                      color: destructive
                          ? titleColor
                          : (iconColor ?? accentColorOf(context)),
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: titleStyle),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          maxLines: subtitleMaxLines,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.3,
                            color: secondaryTextColorOf(context),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (value != null) ...[
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      // Metà riga, o meno se il titolo ha una parola lunga:
                      // il titolo non si spezza a metà parola.
                      maxWidth: math.max(
                        64,
                        math.min(
                          constraints.maxWidth / 2,
                          constraints.maxWidth -
                              longestWordWidth(context, title, titleStyle) -
                              (icon == null ? 0 : 40) -
                              (chevron ? 30 : 0) -
                              14,
                        ),
                      ),
                    ),
                    child: Text(
                      value!,
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        color: secondaryTextColorOf(context),
                      ),
                    ),
                  ),
                ],
                if (trailing != null) ...[const SizedBox(width: 12), trailing!],
                if (chevron) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                    color: tertiaryTextColorOf(context),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Interruttore dell'app: la forma a capsula è quella classica, ma
/// è piatto (senza ombre), il pallino cresce quando si accende e
/// mostra una piccola spunta viola.
class AppSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  const AppSwitch({super.key, required this.value, required this.onChanged});

  static const double _width = 52;
  static const double _height = 32;
  static const double _inset = 3;
  static const double _knob = _height - _inset * 2;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final dark = _isDarkTheme(context);

    // Viola come "Conferma" quando è acceso, grigio quando è spento.
    // Quando è acceso, sul pallino compare una spunta.
    final trackColor = value
        ? AppColors.buttonPurple
        : (dark
              ? Colors.white.withValues(alpha: 0.16)
              : const Color(0xFFDCD5E1));

    const duration = Duration(milliseconds: 220);

    return Semantics(
      toggled: value,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                onChanged!(!value);
              }
            : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOut,
            width: _width,
            height: _height,
            padding: const EdgeInsets.all(_inset),
            decoration: BoxDecoration(
              color: trackColor,
              borderRadius: BorderRadius.circular(_height / 2),
            ),
            child: AnimatedAlign(
              duration: duration,
              curve: Curves.easeOutBack,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: _knob,
                height: _knob,
                decoration: BoxDecoration(
                  color: value || !dark
                      ? Colors.white
                      : const Color(0xFFE2E2E6),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: AnimatedSwitcher(
                  duration: duration,
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: animation,
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: value
                      ? const Icon(
                          Icons.check_rounded,
                          key: ValueKey(true),
                          size: 16,
                          color: AppColors.buttonPurple,
                        )
                      : const SizedBox.shrink(key: ValueKey(false)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Logo dell'app: lo stesso riquadro viola con il calendario che
/// compare durante il caricamento.
class RemindLogo extends StatelessWidget {
  final double size;

  /// Sul viola dell'intestazione il riquadro viene appena
  /// schiarito, altrimenti si confonderebbe con lo sfondo.
  final bool onPurple;

  const RemindLogo({super.key, this.size = 78, this.onPurple = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: onPurple
            ? Colors.white.withValues(alpha: 0.16)
            : AppColors.purple,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Center(child: RemindIcon(size: size * 0.54)),
    );
  }
}

/// Pagina con l'intestazione viola che scorre insieme al contenuto:
/// la barra non resta fissa in alto. Quando si tira verso il basso
/// dalla cima, l'intestazione resta attaccata al bordo superiore.
class HeaderScrollView extends StatefulWidget {
  final Widget header;
  final Widget body;
  final Future<void> Function()? onRefresh;

  const HeaderScrollView({
    super.key,
    required this.header,
    required this.body,
    this.onRefresh,
  });

  @override
  State<HeaderScrollView> createState() => _HeaderScrollViewState();
}

class _HeaderScrollViewState extends State<HeaderScrollView> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget view = SingleChildScrollView(
      controller: _controller,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [widget.header, widget.body],
      ),
    );

    if (widget.onRefresh != null) {
      view = RefreshIndicator(
        onRefresh: widget.onRefresh!,
        color: AppColors.purple,
        backgroundColor: Colors.white,
        child: view,
      );
    }

    return Stack(
      children: [
        PullStretchFill(controller: _controller),
        view,
      ],
    );
  }
}

/// Scelta del tema con un tocco: tre riquadri (scuro, chiaro,
/// automatico), ognuno con la sua icona.
class ThemeModePicker extends StatelessWidget {
  const ThemeModePicker({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance,
      builder: (context, mode, _) {
        Widget tile(ThemeMode value, String label, _ThemeArtKind art) {
          return Expanded(
            child: _ThemeTile(
              label: label,
              art: art,
              selected: mode == value,
              onTap: () {
                HapticFeedback.selectionClick();
                ThemeController.instance.setThemeMode(value);
              },
            ),
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            tile(ThemeMode.dark, 'Scuro', _ThemeArtKind.night),
            const SizedBox(width: 10),
            tile(ThemeMode.light, 'Chiaro', _ThemeArtKind.day),
            const SizedBox(width: 10),
            tile(ThemeMode.system, 'Automatico', _ThemeArtKind.auto),
          ],
        );
      },
    );
  }
}

enum _ThemeArtKind { night, day, auto }

class _ThemeTile extends StatelessWidget {
  final String label;
  final _ThemeArtKind art;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeTile({
    required this.label,
    required this.art,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = accentColorOf(context);
    final dark = _isDarkTheme(context);

    return Semantics(
      button: true,
      selected: selected,
      label: 'Tema $label',
      onTap: onTap,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.fromLTRB(6, 13, 6, 10),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: dark ? 0.14 : 0.10)
                : cardSurfaceColor(context),
            borderRadius: BorderRadius.circular(kCardRadius),
            border: Border.all(
              color: selected ? accent : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              _ThemeArt(kind: art),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected
                      ? primaryTextColorOf(context)
                      : secondaryTextColorOf(context),
                ),
              ),
              const SizedBox(height: 6),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 16,
                color: selected ? accent : tertiaryTextColorOf(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icona del tema: luna, sole o cerchio a metà, viola e semplice
/// come le icone delle altre voci dell'app.
class _ThemeArt extends StatelessWidget {
  final _ThemeArtKind kind;

  const _ThemeArt({required this.kind});

  @override
  Widget build(BuildContext context) {
    final icon = switch (kind) {
      _ThemeArtKind.night => Icons.dark_mode_outlined,
      _ThemeArtKind.day => Icons.light_mode_outlined,
      _ThemeArtKind.auto => Icons.contrast_rounded,
    };

    return Icon(icon, size: 24, color: accentColorOf(context));
  }
}

/// pagina. Non occupa spazio: si disegna dietro al contenuto che
/// segue, così la barra si fonde con il resto della schermata.

/// Quando si tira la pagina verso il basso dalla cima, tutta la
/// schermata scende: lo spazio che si apre sopra l'intestazione
/// viene colorato di viola, così la barra sembra allungarsi.
/// Va messo in uno Stack, sotto la pagina che scorre.
class PullStretchFill extends StatelessWidget {
  final ScrollController controller;
  final Color color;

  const PullStretchFill({
    super.key,
    required this.controller,
    this.color = AppColors.purple,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final offset = controller.hasClients ? controller.offset : 0.0;
          return SizedBox(
            height: offset < 0 ? -offset + 1 : 0,
            child: ColoredBox(color: color),
          );
        },
      ),
    );
  }
}

/// Titolo di un incarico che va a capo nel punto giusto: se
/// "Parte n. 7 · Vita cristiana" non sta su una riga, diventa
/// "Parte n. 7" / "Vita cristiana" invece di spezzare il nome della
/// sezione; e l'ultima parola non resta mai da sola ("di Dio"),
/// purché le ultime due parole insieme stiano su una riga: con il
/// testo ingrandito non si spezza mai una parola a metà.
class HeadingText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final int? maxLines;

  const HeadingText(this.text, {super.key, this.style, this.maxLines});

  /// [balancedTitle] lega le ultime due parole; lo fa solo se
  /// insieme stanno in [maxWidth].
  String _balanced(BuildContext context, String value, double maxWidth) {
    final balanced = balancedTitle(value);
    if (balanced == value) {
      return value;
    }
    final tail = balanced.substring(balanced.lastIndexOf(' ') + 1);
    return textLineWidth(context, tail, style) <= maxWidth ? balanced : value;
  }

  @override
  Widget build(BuildContext context) {
    final separator = text.indexOf(' · ');
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final style = this.style;
        Text build(String value) => Text(
          value,
          style: style == null
              ? null
              : fitLongestWord(context, text, style, maxWidth),
          maxLines: maxLines,
          overflow: maxLines == null ? null : TextOverflow.ellipsis,
        );
        if (separator < 0) {
          return build(_balanced(context, text, maxWidth));
        }
        if (textLineWidth(context, text, style) <= maxWidth) {
          return build(text);
        }
        final first = text.substring(0, separator);
        final rest = text.substring(separator + 3);
        return build('$first\n${_balanced(context, rest, maxWidth)}');
      },
    );
  }
}
