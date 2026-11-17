package com.frecu.frecu

import android.content.Context
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.annotation.RequiresApi
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Salida de la voz por `frecu/audio_route` (`setRoute {route, name}`).
 *
 * flutter_webrtc usa el `AudioSwitch` heredado de audioswitch, que en
 * Android 12+ pide el Bluetooth con `startBluetoothSco`: si ese enlace no se
 * activa (pasa en Samsung o con LE Audio), la voz en `MODE_IN_COMMUNICATION`
 * cae al auricular, y el audio compartido con ella. Aquí, después de
 * audioswitch, se fija el dispositivo de comunicación con
 * `setCommunicationDevice`: `bluetooth` (el de nombre `name` si está),
 * `earpiece` (audífonos de cable si los hay) o `speaker`. Responde `true`
 * si quedó fijado y `false` si no aplica (Android < 12 o sin ese
 * dispositivo); entonces queda lo que hizo audioswitch. `none` suelta el
 * dispositivo fijado (`clearCommunicationDevice`) al salir de la frecu.
 */
object FrecuAudioRoute {
    private const val METHODS = "frecu/audio_route"

    private val BLUETOOTH = listOf(
        AudioDeviceInfo.TYPE_BLE_HEADSET,
        AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
        AudioDeviceInfo.TYPE_BLE_SPEAKER,
    )
    private val EARPIECE = listOf(
        AudioDeviceInfo.TYPE_WIRED_HEADSET,
        AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
        AudioDeviceInfo.TYPE_USB_HEADSET,
        AudioDeviceInfo.TYPE_BUILTIN_EARPIECE,
    )
    private val SPEAKER = listOf(AudioDeviceInfo.TYPE_BUILTIN_SPEAKER)

    private val main = Handler(Looper.getMainLooper())
    private var audio: AudioManager? = null

    fun install(context: Context, messenger: BinaryMessenger) {
        audio = context.applicationContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        MethodChannel(messenger, METHODS).setMethodCallHandler { call, result ->
            when (call.method) {
                "setRoute" -> {
                    val route = call.argument<String>("route")
                    val name = call.argument<String>("name")
                    // Detrás de lo que audioswitch dejó en cola en el hilo
                    // principal, para quedar como la última palabra.
                    main.post { result.success(setRoute(route, name)) }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun setRoute(route: String?, name: String?): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return false
        val manager = audio ?: return false
        if (route == "none") return clear(manager)
        val types = when (route) {
            "bluetooth" -> BLUETOOTH
            "earpiece" -> EARPIECE
            "speaker" -> SPEAKER
            else -> return false
        }
        return try {
            val devices = manager.availableCommunicationDevices
            val named = name?.trim()?.takeIf { it.isNotEmpty() }?.let { wanted ->
                devices.firstOrNull { it.type in types && it.productName?.toString()?.trim() == wanted }
            }
            val device = named ?: types.firstNotNullOfOrNull { type -> devices.firstOrNull { it.type == type } }
                ?: return false
            if (manager.communicationDevice?.id == device.id) true else manager.setCommunicationDevice(device)
        } catch (e: RuntimeException) {
            false
        }
    }

    /** Suelta el dispositivo de comunicación fijado (al salir de la frecu). */
    @RequiresApi(Build.VERSION_CODES.S)
    private fun clear(manager: AudioManager): Boolean = try {
        manager.clearCommunicationDevice()
        true
    } catch (e: RuntimeException) {
        false
    }
}
