package com.silvioangelino.remind

import android.app.ActivityManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    /**
     * Quando Android libera la memoria e poi ricrea Remind, le ridà il
     * comando della prima apertura: se era il tocco su un avviso, la sua
     * pagina si riaprirebbe ogni volta. Un tocco nuovo arriva a parte.
     */
    override fun onCreate(savedInstanceState: Bundle?) {
        if (savedInstanceState != null) intent = Intent(Intent.ACTION_MAIN)
        super.onCreate(savedInstanceState)
    }
    /**
     * Il tasto indietro dalla Home mette Remind da parte, senza chiuderla:
     * riaprendola si ritrova subito dove era, senza ripetere l'avvio.
     */
    override fun popSystemNavigator(): Boolean = moveTaskToBack(true)

    /** Le domande di Remind al telefono (lib/services/phone_service.dart). */
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "remind/telefono")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "limitedInBackground" -> result.success(limitedInBackground())
                    "openAppSettings" -> result.success(openAppSettings())
                    else -> result.notImplemented()
                }
            }
    }

    /** Batteria «Limitata»: con Remind chiusa gli avvisi non arrivano. */
    private fun limitedInBackground(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
            getSystemService(ActivityManager::class.java)?.isBackgroundRestricted == true

    private fun openAppSettings(): Boolean = try {
        startActivity(
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", packageName, null),
            ),
        )
        true
    } catch (_: Exception) {
        false
    }
}
