import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Quello che solo il telefono sa dire: la parte Android è in
/// MainActivity.kt.
class PhoneService {
  PhoneService._();

  static const _channel = MethodChannel('remind/telefono');

  /// Vero se la persona (o il telefono) ha messo la batteria di Remind su
  /// «Limitata»: con l'app chiusa Android non consegna gli avvisi.
  static Future<bool> limitedInBackground() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('limitedInBackground') ?? false;
    } catch (_) {
      // Nel dubbio non si segnala un problema che forse non c'è.
      return false;
    }
  }

  /// La pagina di Remind nelle impostazioni del telefono, dove si trova la
  /// batteria.
  static Future<bool> openAppSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openAppSettings') ?? false;
    } catch (_) {
      return false;
    }
  }
}
