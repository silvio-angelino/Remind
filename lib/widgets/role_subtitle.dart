import 'package:flutter/material.dart';

import '../models/assignment.dart';
import 'common.dart';

/// Tiene uniti nomi e cognomi ("Luca\u00A0Bianchi") e i capitoli della
/// lettura ("Geremia\u00A049–50"): se la riga va a capo, non li spezza.
/// Un nome più lungo di [longest] caratteri va a capo tra le parole.
String keepNamesTogether(String text, {int longest = 22}) {
  var result = text;
  // Due o tre parole con l'iniziale maiuscola: un nome e cognome.
  final pair = RegExp(
    r"(\p{Lu}[\p{L}'’.\-]*) (?=\p{Lu}[\p{L}'’.\-]*)",
    unicode: true,
  );
  for (var i = 0; i < 2; i++) {
    result = result.replaceAllMapped(pair, (m) => '${m.group(1)}\u00A0');
  }
  // Libro e capitoli: "Geremia 49–50", anche dopo il trattino.
  result = result
      .replaceAllMapped(
        RegExp(r'(\p{Lu}[\p{L}]+) (?=\d)', unicode: true),
        (m) => '${m.group(1)}\u00A0',
      )
      .replaceAllMapped(RegExp(r'(\d)–(?=\d)'), (m) => '${m.group(1)}–\u2060');
  return result.replaceAllMapped(RegExp(r'\S+(?:\u00A0\S+)+'), (m) {
    final words = m.group(0)!.split('\u00A0');
    final joined = StringBuffer(words.first);
    var length = words.first.length;
    for (final word in words.skip(1)) {
      final fits = length + 1 + word.length <= longest;
      joined
        ..write(fits ? '\u00A0' : ' ')
        ..write(word);
      length = fits ? length + 1 + word.length : word.length;
    }
    return joined.toString();
  });
}

/// La descrizione sotto il titolo di un incarico. Quando comincia con il
/// tuo ruolo ("Conduci tu", "Sei il lettore", "Avvii tu", "Sei al PC"),
/// il ruolo è messo in evidenza nel colore dell'app; il resto
/// ("Assistente: Giulia Neri") resta nel colore secondario. Se non sta
/// su una riga, il ruolo resta sopra e il resto va sotto, intero.
class RoleSubtitle extends StatelessWidget {
  final Assignment assignment;
  final String text;
  final double fontSize;
  final int? maxLines;

  const RoleSubtitle({
    super.key,
    required this.assignment,
    required this.text,
    this.fontSize = 15,
    this.maxLines,
  });

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontSize: fontSize,
      height: 1.25,
      color: secondaryTextColorOf(context),
    );
    final overflow = maxLines == null ? null : TextOverflow.ellipsis;
    final lead = assignment.roleLead;
    if (lead == null || !text.startsWith(lead)) {
      return Text(
        keepNamesTogether(text),
        style: base,
        maxLines: maxLines,
        overflow: overflow,
      );
    }
    final rest = text.substring(lead.length);
    final leadStyle = TextStyle(
      color: accentColorOf(context),
      fontWeight: FontWeight.w600,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(
            style: DefaultTextStyle.of(context).style.merge(base),
            children: [
              TextSpan(text: lead, style: leadStyle),
              TextSpan(text: rest),
            ],
          ),
          maxLines: 1,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final fits = !painter.didExceedMaxLines;
        painter.dispose();
        final tail = fits
            ? rest
            : '\n${keepNamesTogether(rest.replaceFirst(RegExp(r'^\s*·\s*'), ''))}';
        return Text.rich(
          TextSpan(
            children: [
              TextSpan(text: lead, style: leadStyle),
              TextSpan(text: tail),
            ],
          ),
          style: base,
          maxLines: maxLines == null ? null : maxLines! + (fits ? 0 : 1),
          overflow: overflow,
        );
      },
    );
  }
}
