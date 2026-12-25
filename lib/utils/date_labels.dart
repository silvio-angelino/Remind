// ==========================================================
// ETICHETTE DI DATA E TESTO
//
// Funzioni pure (senza dipendenze da Flutter) usate dalle
// schermate per saluti, conti alla rovescia e ricerche.
// Essendo pure, sono coperte da test unitari.
// ==========================================================

const List<String> italianMonths = [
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

const List<String> italianWeekdays = [
  'lunedì',
  'martedì',
  'mercoledì',
  'giovedì',
  'venerdì',
  'sabato',
  'domenica',
];

DateTime _dayOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// Saluto adatto all'ora del giorno.
String greetingFor(DateTime now) {
  final hour = now.hour;
  if (hour >= 5 && hour < 13) {
    return 'Buongiorno';
  }
  if (hour >= 13 && hour < 18) {
    return 'Buon pomeriggio';
  }
  return 'Buonasera';
}

/// Primo nome da mostrare nel saluto ("Mario Rossi" -> "Mario").
String firstNameOf(String fullName) {
  final trimmed = fullName.trim();
  if (trimmed.isEmpty) {
    return '';
  }
  return trimmed.split(RegExp(r'\s+')).first;
}

/// Giorni di calendario tra oggi e [target] (negativo se passato).
int daysUntil(DateTime target, DateTime now) {
  // Usiamo UTC per evitare scarti dovuti al cambio dell'ora legale.
  final a = _dayOnly(now);
  final b = _dayOnly(target);
  return DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
}

/// "Oggi", "Domani", "Tra 3 giorni", "Tra 2 settimane"...
String relativeDayLabel(DateTime target, DateTime now) {
  final days = daysUntil(target, now);
  if (days < 0) {
    return days == -1 ? 'Ieri' : '${-days} giorni fa';
  }
  if (days == 0) {
    return 'Oggi';
  }
  if (days == 1) {
    return 'Domani';
  }
  if (days < 14) {
    return 'Tra $days giorni';
  }
  if (days < 60) {
    final weeks = days ~/ 7;
    return 'Tra $weeks settimane';
  }
  final months = days ~/ 30;
  return 'Tra $months mesi';
}

/// Quando arriva un avviso: "oggi alle 10", "domani alle 8:05", "martedì 5
/// gennaio alle 10".
String reminderTimeLabel(DateTime when, DateTime now) {
  final day = switch (daysUntil(when, now)) {
    0 => 'oggi',
    1 => 'domani',
    _ =>
      '${italianWeekdays[when.weekday - 1]} ${when.day} '
          '${italianMonths[when.month - 1]}',
  };
  final minutes = when.minute == 0
      ? ''
      : ':${when.minute.toString().padLeft(2, '0')}';
  return '$day alle ${when.hour}$minutes';
}

/// Intestazione di gruppo per mese: "Novembre 2026".
String monthHeaderLabel(DateTime date) {
  final month = italianMonths[date.month - 1];
  return '${month[0].toUpperCase()}${month.substring(1)} ${date.year}';
}

/// Normalizza un testo per la ricerca: minuscolo, senza accenti
/// e senza spazi superflui.
String normalizeForSearch(String text) {
  const accents = {
    'à': 'a',
    'á': 'a',
    'è': 'e',
    'é': 'e',
    'ì': 'i',
    'í': 'i',
    'ò': 'o',
    'ó': 'o',
    'ù': 'u',
    'ú': 'u',
    '’': "'",
  };
  final buffer = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    buffer.write(accents[char] ?? char);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Vero se tutte le parole di [query] compaiono in almeno uno dei [fields].
bool matchesSearch(String query, Iterable<String?> fields) {
  final normalizedQuery = normalizeForSearch(query);
  if (normalizedQuery.isEmpty) {
    return true;
  }
  final haystack = normalizeForSearch(fields.whereType<String>().join(' '));
  return normalizedQuery.split(' ').every((word) => haystack.contains(word));
}

/// Un titolo che va a capo non lascia sola l'ultima parola dopo una
/// parola breve ("Tesori della Parola di / Dio"): le ultime due parole
/// restano insieme ("Tesori della Parola / di Dio").
String balancedTitle(String text) {
  final words = text.trim().split(' ');
  if (words.length < 3) {
    return text;
  }
  final last = words[words.length - 1];
  final beforeLast = words[words.length - 2];
  if (beforeLast.length > 3 && last.length > 2) {
    return text;
  }
  final head = words.sublist(0, words.length - 2).join(' ');
  return '$head $beforeLast\u00A0$last';
}

/// Sotto il nome nella Home, quando manca la connessione e i dati
/// vengono dalla copia sul telefono: "Senza connessione · dati delle
/// 14:30", "... · dati di ieri", "... · dati del 14 dicembre".
/// Se la rete c'è ma non risponde Remind: "Servizio fermo · ...".
String offlineLabel(
  DateTime savedAt,
  DateTime now, {
  bool serviceDown = false,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(savedAt.year, savedAt.month, savedAt.day);
  final String when;
  if (day == today) {
    final hh = savedAt.hour.toString().padLeft(2, '0');
    final mm = savedAt.minute.toString().padLeft(2, '0');
    when = savedAt.hour == 1 ? 'dati dell’$hh:$mm' : 'dati delle $hh:$mm';
  } else if (daysUntil(day, today) == -1) {
    when = 'dati di ieri';
  } else {
    final month = italianMonths[savedAt.month - 1];
    when = 'dati ${ofDayLabel(savedAt.day)} $month';
  }
  return '${serviceDown ? 'Servizio fermo' : 'Senza connessione'} · $when';
}

/// Davanti a 8 e 11 (otto, undici) l'articolo si elide:
/// "dall’8", "all’11"; altrimenti "dal 21", "al 27", "al 1°".
bool _elidesBefore(int day) => day == 8 || day == 11;

String _dayNumberText(int day) => day == 1 ? '1°' : '$day';

/// "del 21", "dell’8", "del 1°".
String ofDayLabel(int day) => _elidesBefore(day)
    ? 'dell’${_dayNumberText(day)}'
    : 'del ${_dayNumberText(day)}';

/// La prima lettera maiuscola: "l’8 gennaio" → "L’8 gennaio".
String toBeginningOfSentence(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// "il 21", "l’8", "il 1°".
String theDayLabel(int day) => _elidesBefore(day)
    ? 'l’${_dayNumberText(day)}'
    : 'il ${_dayNumberText(day)}';

/// "dal 21", "dall’8", "dal 1°".
String fromDayLabel(int day) => _elidesBefore(day)
    ? 'dall’${_dayNumberText(day)}'
    : 'dal ${_dayNumberText(day)}';

/// "al 27", "all’11", "al 1°".
String toDayLabel(int day) => _elidesBefore(day)
    ? 'all’${_dayNumberText(day)}'
    : 'al ${_dayNumberText(day)}';

/// L'anno si scrive solo quando la data è lontana: " 2027" se mancano più
/// di undici mesi, altrimenti niente.
String farYearSuffix(DateTime date, DateTime now) =>
    daysUntil(date, now) > 330 ? ' ${date.year}' : '';

/// Un periodo di indisponibilità, da leggere dopo "Non disponibile":
/// "oggi", "fino al 31 dicembre" (già cominciato), "il 24 dicembre",
/// "l’8 dicembre", "dal 24 al 31 dicembre", "dal 28 dicembre al
/// 3 gennaio". L'anno compare solo se è lontano.
String unavailabilityLabel(DateTime start, DateTime end, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final first = DateTime(start.year, start.month, start.day);
  final last = DateTime(end.year, end.month, end.day);
  String month(DateTime date) => italianMonths[date.month - 1];
  final year = farYearSuffix(last, now);

  if (!first.isAfter(today)) {
    return last == today
        ? 'oggi'
        : 'fino ${toDayLabel(last.day)} ${month(last)}$year';
  }
  if (first == last) {
    return '${theDayLabel(first.day)} ${month(first)}$year';
  }
  if (first.year == last.year && first.month == last.month) {
    return '${fromDayLabel(first.day)} ${toDayLabel(last.day)} '
        '${month(last)}$year';
  }
  return '${fromDayLabel(first.day)} ${month(first)} '
      '${toDayLabel(last.day)} ${month(last)}$year';
}
