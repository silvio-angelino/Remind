import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Una parte dei dati salvata sul telefono, con il momento in cui è
/// stata scaricata.
class OfflineCopy {
  final DateTime savedAt;
  final Object? data;

  const OfflineCopy({required this.savedAt, required this.data});
}

/// Copia sul telefono degli ultimi dati scaricati (profilo, incarichi,
/// impegni personali).
///
/// Senza connessione Remind mostra questi dati invece di una schermata
/// di errore. Ogni copia è legata all'account che l'ha scaricata e si
/// cancella quando si esce dall'account.
class OfflineCache {
  OfflineCache._();

  static const String _prefix = 'remind.offline.';

  static const String profile = 'profile';
  static const String assignments = 'assignments';
  static const String personalEvents = 'personal_events';

  static String _key(String userId, String part) => '$_prefix$userId.$part';

  /// Salva [data] (già nel formato JSON ricevuto dal server).
  /// Un errore di salvataggio non deve mai bloccare l'app.
  static Future<void> save(String userId, String part, Object? data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key(userId, part),
        jsonEncode({
          'saved_at': DateTime.now().toIso8601String(),
          'data': data,
        }),
      );
    } catch (_) {
      // Senza copia, senza connessione si vedrà l'errore come prima.
    }
  }

  /// L'ultima copia di [part] per questo account, se c'è.
  static Future<OfflineCopy?> read(String userId, String part) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(userId, part));
      if (raw == null) {
        return null;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return null;
      }
      final savedAt = DateTime.tryParse(decoded['saved_at']?.toString() ?? '');
      if (savedAt == null) {
        return null;
      }
      return OfflineCopy(savedAt: savedAt, data: decoded['data']);
    } catch (_) {
      return null;
    }
  }

  /// Cancella tutte le copie (all'uscita dall'account).
  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs
          .getKeys()
          .where((key) => key.startsWith(_prefix))
          .toList();
      for (final key in keys) {
        await prefs.remove(key);
      }
    } catch (_) {
      // Niente da fare: al prossimo accesso le copie vengono sostituite.
    }
  }
}
