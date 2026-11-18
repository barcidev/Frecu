package com.frecu.frecu

import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import com.cloudwebrtc.webrtc.audio.AudioProcessingAdapter
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Cadena del micrófono por `frecu/wind_filter`, después del procesado de
 * WebRTC (eco, ruido, ganancia), en un solo procesador para fijar el orden:
 * el filtro de viento (paso alto Butterworth de 4.º orden a [CUTOFF_HZ],
 * opcional) y después [VoiceEq] (ecualización y limitador, siempre). El
 * viento quita el retumbo grave del viento y del motor sin tocar la voz,
 * cuya inteligibilidad está por encima de 300 Hz.
 */
object WindFilter : AudioProcessingAdapter.ExternalAudioFrameProcessing {
    private const val CHANNEL = "frecu/wind_filter"
    /**
     * 250 Hz: quita ~18 dB a 150 Hz y ~32 dB a 100 Hz, donde está casi todo
     * el viento y el motor, y menos de 1 dB a 300 Hz, donde empieza la banda
     * telefónica que hace inteligible la voz (a 150 Hz el viento saturaba el
     * micrófono en la moto).
     */
    private const val CUTOFF_HZ = 250.0

    /** Q de las dos secciones de un Butterworth de 4.º orden. */
    private val qs = doubleArrayOf(0.5411961, 1.3065630)

    private var wind = emptyArray<Biquad>()
    private var eq: VoiceEq? = null
    private var sampleRate = 0
    private var windOn = false

    /** El `capturePostProcessing` en el que está enganchada la cadena. */
    private var hookedTo = WeakReference<AudioProcessingAdapter>(null)

    /**
     * El plugin de WebRTC del motor de la app. No se usa
     * `FlutterWebRTCPlugin.sharedSingleton`: el servicio en primer plano
     * arranca un segundo motor que lo reemplaza por otro sin WebRTC.
     */
    private var plugin: FlutterWebRTCPlugin? = null

    fun install(messenger: BinaryMessenger, webrtc: FlutterWebRTCPlugin?) {
        plugin = webrtc
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method != "setEnabled") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            result.success(setEnabled(call.arguments as? Boolean ?: false))
        }
    }

    /**
     * Engancha la cadena si aún no lo está (también si el plugin creó otro
     * procesado) y enciende o apaga solo el viento; la ecualización sigue.
     * Devuelve si se pudo enganchar a WebRTC.
     */
    @Synchronized
    private fun setEnabled(on: Boolean): Boolean {
        val capture = plugin?.audioProcessingController?.capturePostProcessing ?: return false
        if (hookedTo.get() !== capture) {
            capture.addProcessor(this)
            hookedTo = WeakReference(capture)
        }
        // Al volver a encender, el paso alto empieza sin estado viejo.
        if (on && !windOn && sampleRate > 0) configure(sampleRate)
        windOn = on
        return true
    }

    override fun initialize(sampleRateHz: Int, numChannels: Int) = configure(sampleRateHz)

    override fun reset(newRate: Int) = configure(newRate)

    @Synchronized
    private fun configure(sampleRateHz: Int) {
        if (sampleRateHz <= 0) return
        sampleRate = sampleRateHz
        val rate = sampleRateHz.toDouble()
        wind = Array(qs.size) { Biquad.highPass(CUTOFF_HZ, rate, qs[it]) }
        eq = VoiceEq(rate)
    }

    /** Procesa en el sitio el tramo de [numFrames] muestras en coma flotante. */
    @Synchronized
    override fun process(numBands: Int, numFrames: Int, buffer: ByteBuffer) {
        // Cada tramo son 10 ms: la frecuencia sale de su largo, también si la
        // cadena se enganchó después de que WebRTC se inicializara.
        val rate = numFrames * 100
        if (rate != sampleRate) configure(rate)
        val eq = eq ?: return
        val samples = buffer.order(ByteOrder.nativeOrder()).asFloatBuffer()
        val count = minOf(numFrames, samples.capacity())
        for (i in 0 until count) {
            var x = samples.get(i).toDouble()
            if (windOn) for (section in wind) x = section.next(x)
            samples.put(i, eq.next(x).toFloat())
        }
    }
}
