import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:remind/screens/auth_screens.dart';
import 'package:remind/widgets/common.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('messaggi di errore per l\'utente', () {
    test('senza rete si parla di connessione, non di dati sbagliati', () {
      final offline = http.ClientException(
        'Failed host lookup: prova.supabase.co',
      );
      expect(
        friendlyErrorMessage(offline),
        'Controlla la connessione a Internet e riprova.',
      );
      expect(
        authProblemMessage(offline),
        'Controlla la connessione a Internet e riprova.',
      );
      expect(
        authProblemMessage(AuthRetryableFetchException()),
        'Controlla la connessione a Internet e riprova.',
      );
      expect(
        authProblemMessage(TimeoutException('lenta')),
        'Controlla la connessione a Internet e riprova.',
      );
    });

    test('troppi tentativi', () {
      expect(
        authProblemMessage(
          const AuthException('Too many requests', statusCode: '429'),
        ),
        'Troppi tentativi in poco tempo. Attendi qualche minuto e riprova.',
      );
    });

    test('credenziali sbagliate: lo decide chi chiama', () {
      expect(
        authProblemMessage(
          const AuthException(
            'Invalid login credentials',
            statusCode: '400',
            code: 'invalid_credentials',
          ),
        ),
        isNull,
      );
    });

    test('i messaggi scritti per l\'utente si mostrano così come sono', () {
      // RAISE EXCEPTION nel database.
      expect(
        friendlyErrorMessage(
          const PostgrestException(
            message: 'Non hai modificato nessun dato',
            code: 'P0001',
          ),
        ),
        'Non hai modificato nessun dato.',
      );
      // Exception('...') nell'app.
      expect(
        friendlyErrorMessage(Exception('Incarico non trovato.')),
        'Incarico non trovato.',
      );
    });

    test('le funzioni del server spiegano il rifiuto', () {
      expect(
        friendlyErrorMessage(
          const FunctionsHttpException(
            status: 409,
            details: {'error': 'Sei l’unico amministratore.'},
          ),
        ),
        'Sei l’unico amministratore.',
      );
      // Un guasto del server non è un messaggio per chi usa l'app.
      expect(
        friendlyErrorMessage(
          const FunctionsHttpException(
            status: 500,
            details: {'error': 'null value in column'},
          ),
          fallback: 'Riprova.',
        ),
        'Riprova.',
      );
    });

    test('troppi codici sbagliati: si dice di aspettare, non «non valido»', () {
      const stop = PostgrestException(
        message:
            'Troppi tentativi con un codice sbagliato. Riprova tra un\'ora.',
        code: 'P0001',
      );
      expect(tooManyCodes(stop), isTrue);
      expect(
        friendlyErrorMessage(stop),
        'Troppi tentativi con un codice sbagliato. Riprova tra un\'ora.',
      );
      expect(
        tooManyCodes(
          const PostgrestException(message: 'Codice non valido', code: 'P0001'),
        ),
        isFalse,
      );
    });

    test('e-mail di recupero non spedita: si dice a chi chiedere', () {
      expect(
        recoveryEmailErrorMessage(
          const AuthApiException(
            'Email address "x" cannot be used as it is not authorized',
            statusCode: '400',
            code: 'email_address_not_authorized',
          ),
        ),
        contains('responsabile della congregazione'),
      );
      // La posta del server non funziona: riprovare subito non serve.
      expect(
        recoveryEmailErrorMessage(
          AuthRetryableFetchException(
            message: 'Error sending recovery email',
            statusCode: '500',
          ),
        ),
        contains('responsabile della congregazione'),
      );
      expect(
        recoveryEmailErrorMessage(
          const AuthApiException(
            'Unable to validate email address: invalid format',
            statusCode: '400',
            code: 'validation_failed',
          ),
        ),
        'Inserisci un indirizzo e-mail valido.',
      );
      expect(
        recoveryEmailErrorMessage(
          const AuthApiException(
            'For security purposes, you can only request this once',
            statusCode: '429',
            code: 'over_email_send_rate_limit',
          ),
        ),
        startsWith('Troppi tentativi'),
      );
    });

    test('gli errori tecnici non arrivano all\'utente', () {
      expect(
        friendlyErrorMessage(
          const PostgrestException(
            message: 'duplicate key value violates unique constraint',
            code: '23505',
          ),
          fallback: 'Riprova.',
        ),
        'Riprova.',
      );
      expect(
        friendlyErrorMessage(StateError('bug'), fallback: 'Riprova.'),
        'Riprova.',
      );
    });
  });
}
