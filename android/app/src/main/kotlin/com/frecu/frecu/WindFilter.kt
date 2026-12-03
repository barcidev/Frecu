package com.frecu.frecu

import android.content.Context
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
 * el filtro de viento ([WindSuppressor], opcional: paso alto a 250 Hz que
 * sube con viento y baja el soplido sin voz) y después [VoiceEq]
 * (ecualización y limitador, siempre). `stats` devuelve y pone a cero
 * cuántos tramos hubo, cuántos con viento y la energía de entrada y salida
 * en estos, para el registro de diagnóstico, y los histogramas de
 * [WindFeatures] (rasgos para calibrar el supresor). En debug, si se pidió,
 * [WindCapture] graba la entrada y la salida de la cadena (`captureEvent`
 * entrega sus eventos al registro).
 */
object WindFilter : AudioProcessingAdapter.ExternalAudioFrameProcessing {
    private const val CHANNEL = "frecu/wind_filter"

    private var wind: WindSuppressor? = null
    private var features: WindFeatures? = null
    private var frame = FloatArray(0)
    private var raw = FloatArray(0)
    private var processed = FloatArray(0)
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

    fun install(context: Context, messenger: BinaryMessenger, webrtc: FlutterWebRTCPlugin?) {
        plugin = webrtc
        WindCapture.install(context)
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "setEnabled" -> result.success(setEnabled(call.arguments as? Boolean ?: false))
                "stats" -> result.success(stats())
                "captureEvent" -> result.success(captureEvent())
                else -> result.notImplemented()
            }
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
        WindCapture.arm()
        if (hookedTo.get() !== capture) {
            capture.addProcessor(this)
            hookedTo = WeakReference(capture)
        }
        // Al volver a encender, el supresor empieza sin estado viejo.
        if (on && !windOn && sampleRate > 0) configure(sampleRate)
        windOn = on
        return true
    }

    @Synchronized
    private fun captureEvent(): Map<String, Any>? = WindCapture.takeEvent()

    /** Tramos, tramos con viento y energía en estos desde la última lectura. */
    @Synchronized
    private fun stats(): Map<String, Any> {
        val w = wind
        val f = features
        val out = mutableMapOf<String, Any>(
            "frames" to if (windOn && w != null) w.frames else 0L,
            "windFrames" to (w?.windFrames ?: 0L),
            "inEnergy" to (w?.inEnergy ?: 0.0),
            "outEnergy" to (w?.outEnergy ?: 0.0),
        )
        if (windOn && f != null && f.frames > 0) {
            out["featureFrames"] = f.frames
            out["voicedFrames"] = f.voicedFrames
            out["lowHist"] = f.lowHist.copyOf()
            out["pitchHist"] = f.pitchHist.copyOf()
            out["highHist"] = f.highHist.copyOf()
            out["zcrHist"] = f.zcrHist.copyOf()
            out["levelHist"] = f.levelHist.copyOf()
            out["levelMinDb"] = WindFeatures.LEVEL_MIN_DB
            out["levelMax"] = f.levelMax
        }
        w?.resetStats()
        f?.reset()
        return out
    }

    override fun initialize(sampleRateHz: Int, numChannels: Int) = configure(sampleRateHz)

    override fun reset(newRate: Int) = configure(newRate)

    @Synchronized
    private fun configure(sampleRateHz: Int) {
        if (sampleRateHz <= 0) return
        sampleRate = sampleRateHz
        val rate = sampleRateHz.toDouble()
        wind = WindSuppressor(rate)
        features = WindFeatures(rate)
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
        if (frame.size < count) frame = FloatArray(count)
        for (i in 0 until count) frame[i] = samples.get(i)
        val capturing = WindCapture.active
        if (capturing) keepRaw(count)
        if (windOn) suppress(count)
        for (i in 0 until count) {
            val y = eq.next(frame[i].toDouble()).toFloat()
            samples.put(i, y)
            if (capturing) processed[i] = y
        }
        if (capturing) WindCapture.write(raw, processed, count, rate)
    }

    /** Copia el tramo antes del supresor para la captura. */
    private fun keepRaw(count: Int) {
        if (raw.size < count) {
            raw = FloatArray(count)
            processed = FloatArray(count)
        }
        System.arraycopy(frame, 0, raw, 0, count)
    }

    /** Mide los rasgos y pasa el supresor de viento por el tramo. */
    private fun suppress(count: Int) {
        val w = wind ?: return
        val f = features ?: return
        f.measure(frame, count)
        w.process(frame, count)
        f.record(w.lastLowRatio, w.lastPitch, w.lastVoice, w.lastLevelDb)
    }
}
