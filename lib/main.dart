import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'services/notification_service.dart';
import 'services/push_notification_service.dart';
import 'services/timeout_client.dart';
import 'state/app_state.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Il tema scelto si legge prima di disegnare la prima schermata: chi usa
  // quello chiaro non vede un lampo di quello scuro.
  try {
    await ThemeController.instance.load();
  } catch (_) {
    // Resta il tema scuro.
  }

  // ========================================================
  // FIREBASE
  //
  // Serve solo agli avvisi: se il telefono non lo supporta (per esempio
  // senza i servizi di Google), Remind si apre lo stesso.
  // ========================================================

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (error) {
    debugPrint('Remind: Firebase non disponibile: $error');
  }

  // ========================================================
  // SUPABASE
  // ========================================================

  const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://nnxsskdvaotomwdrebao.supabase.co',
  );

  const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_dBuc9GPyxXk82Izqhv7PxQ_1F0Sle7c',
  );

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
    httpClient: TimeoutClient(),
    // Con la rete debole una richiesta bloccata si ferma dopo 12
    // secondi invece di restare appesa per sempre; senza rete si
    // riprova una volta sola (dopo 1 secondo), così Remind passa
    // subito agli ultimi dati salvati sul telefono.
    postgrestOptions: const PostgrestClientOptions(
      requestTimeout: Duration(seconds: 12),
      retryCount: 1,
    ),
  );

  // ========================================================
  // STATO APP
  // ========================================================

  final state = AppState();

  // All'uscita dall'account (dalle impostazioni, da un altro
  // dispositivo o perché la sessione è scaduta) si cancellano i dati in
  // memoria e la copia sul telefono. Se non è stato l'utente a uscire,
  // si torna alla schermata di accesso spiegando perché.
  Supabase.instance.client.auth.onAuthStateChange.listen((data) {
    if (data.event != AuthChangeEvent.signedOut) {
      return;
    }
    final reason = data.signOutReason;
    state.sessionEnded =
        reason == SignOutReason.sessionExpired ||
        reason == SignOutReason.sessionMissing;
    state.clearRemoteData();
    // Se è uscita la persona ci pensa la pagina da cui l'ha chiesto. Senza
    // un motivo si è usciti da un'altra scheda del browser.
    if (reason != SignOutReason.userInitiated) {
      RemindApp.showSessionEnded();
    }
  }, onError: (_) {});

  runApp(RemindApp(state: state));

  // Gli avvisi si preparano mentre l'app è già aperta.
  unawaited(_prepareNotifications());
}

Future<void> _prepareNotifications() async {
  try {
    await NotificationService.instance.initialize();
    await PushNotificationService.instance.initialize();
  } catch (error) {
    debugPrint('Remind: avvisi non disponibili: $error');
  }
}
