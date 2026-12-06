package com.frecu.frecu

import android.app.Activity
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * `FLAG_SECURE` en la ventana por el canal `frecu/secure_screen` mientras se
 * muestra el QR de la invitación (con el código y la clave de la red): las
 * capturas, las grabaciones y la vista de recientes salen en negro.
 */
object FrecuSecureScreen {
    private const val CHANNEL = "frecu/secure_screen"

    fun install(activity: Activity, messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method != "setSecure") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val secure = call.arguments as? Boolean ?: false
            activity.runOnUiThread {
                if (secure) {
                    activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                } else {
                    activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
                result.success(null)
            }
        }
    }
}
