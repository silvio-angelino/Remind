import 'dart:async';

import 'package:http/http.dart' as http;

/// Il client delle richieste a Supabase, con un tempo massimo: se la rete
/// è agganciata ma non risponde, la richiesta si ferma invece di restare
/// appesa (accesso, codice, recupero password…).
class TimeoutClient extends http.BaseClient {
  TimeoutClient({http.Client? inner, this.limit = const Duration(seconds: 15)})
    : _inner = inner ?? http.Client();

  final http.Client _inner;
  final Duration limit;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return _inner.send(request).timeout(_limitFor(request.url.path));
  }

  /// Le funzioni del server lavorano di più; la lettura dei programmi dal
  /// Padlet può durare anche qualche minuto.
  Duration _limitFor(String path) {
    if (path.endsWith('/functions/v1/padlet-sync')) return limit * 12;
    if (path.contains('/functions/v1/')) return limit * 3;
    return limit;
  }

  @override
  void close() => _inner.close();
}
