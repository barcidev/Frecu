package com.frecu.frecu

import android.content.Intent
import android.view.KeyEvent
import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        // Antes de la primera conexión de WebRTC: la voz también sale por la
        // zona Wi-Fi de este teléfono.
        HotspotNetworkDetector.install()
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        FrecuHaptics.install(this, messenger)
        VolumePtt.install(this, messenger)
        FrecuProximity.install(this, messenger)
        // La salida elegida también como dispositivo de comunicación (Android 12+).
        FrecuAudioRoute.install(this, messenger)
        WindFilter.install(
            this,
            messenger,
            flutterEngine.plugins.get(FlutterWebRTCPlugin::class.java) as? FlutterWebRTCPlugin,
        )
        // La red de la frecu: el anfitrión la crea y el invitado entra a ella.
        LocalHotspot.install(this, messenger)
        FrecuWifi.install(this, messenger)
        // Invitar por NFC: el teléfono como etiqueta con la invitación.
        FrecuNfcHostService.install(this, messenger)
        // Sin capturas ni recientes mientras se muestra el QR de la invitación.
        FrecuSecureScreen.install(this, messenger)
        // La frecu activa: servicio en primer plano y tarjeta de reproductor.
        FrecuRoomService.install(this, messenger)
        // Compartir el audio del teléfono y oír el que comparten otros.
        FrecuShareAudio.install(
            this,
            messenger,
            flutterEngine.plugins.get(FlutterWebRTCPlugin::class.java) as? FlutterWebRTCPlugin,
        )
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        // Sin motor no hay frecu: el audio compartido, el servicio y su
        // tarjeta se van con él, y el sensor de proximidad se apaga. Aunque
        // el proceso siga vivo (al deslizar la app desde recientes), el
        // volumen vuelve al sistema, la zona Wi-Fi local se apaga y la app
        // suelta la red de la frecu.
        FrecuShareAudio.uninstall()
        VolumePtt.uninstall()
        FrecuRoomService.uninstall(this)
        FrecuNfcHostService.uninstall()
        FrecuProximity.uninstall()
        LocalHotspot.uninstall()
        FrecuWifi.release(this)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    // Tocar la tarjeta de la frecu la trae al frente; con el anfitrión solo,
    // con el QR para invitar.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        FrecuRoomService.opened(intent.getStringExtra(FrecuRoomService.EXTRA_OPEN))
    }

    // El permiso de Android para captar el audio del teléfono.
    @Deprecated("Activity result API of FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (FrecuShareAudio.onActivityResult(requestCode, resultCode, data)) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    // El botón de volumen habla en la frecu si la persona lo activó.
    override fun dispatchKeyEvent(event: KeyEvent): Boolean =
        VolumePtt.onKey(event) || super.dispatchKeyEvent(event)
}
