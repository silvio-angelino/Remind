import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'services/notification_service.dart';
import 'services/push_notification_service.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ========================================================
  // FIREBASE
  // ========================================================

  await Firebase.initializeApp(
    options:
        DefaultFirebaseOptions
            .currentPlatform,
  );

  // ========================================================
  // SUPABASE
  // ========================================================

  const supabaseUrl =
      String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue:
        'https://nnxsskdvaotomwdrebao.supabase.co',
  );

  const supabasePublishableKey =
      String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue:
        'sb_publishable_dBuc9GPyxXk82Izqhv7PxQ_1F0Sle7c',
  );

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey:
        supabasePublishableKey,
  );

  // ========================================================
  // NOTIFICHE
  // ========================================================

  await NotificationService
      .instance
      .initialize();

  await PushNotificationService
      .instance
      .initialize();

  // ========================================================
  // STATO APP
  // ========================================================

  final state =
      AppState();

  runApp(
    RemindApp(
      state: state,
    ),
  );
}