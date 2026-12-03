package com.frecu.frecu

import android.content.Context
import android.content.pm.ApplicationInfo
import android.util.Log
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import kotlin.math.roundToInt

/**
 * Captura del micrófono para calibrar el supresor de viento, solo en
 * compilaciones debuggables y si existe la petición `files/[REQUEST]`
 * (`adb shell run-as com.frecu.frecu touch files/wind-capture-request`).
 * [arm] (fuera del hilo de audio) borra la petición y reserva dos búferes de
 * [SECONDS] s; [write] copia cada tramo sin asignar memoria (la entrada
 * después de WebRTC y antes del supresor, y la salida final, alineadas) y,
 * al llenarse, un hilo aparte escribe `files/[INPUT]` y `files/[OUTPUT]`
 * (WAV PCM de 16 bits, mono, a la frecuencia del procesador). Los eventos
 * `start` y `done`/`failed` quedan pendientes hasta que [takeEvent] los
 * entrega al registro de diagnóstico.
 */
internal object WindCapture {
    const val REQUEST = "wind-capture-request"
    const val INPUT = "wind-capture.wav"
    const val OUTPUT = "wind-capture-out.wav"
    private const val SECONDS = 60
    private const val MAX_RATE = 48000
    private const val TAG = "FrecuWindCapture"

    private var dir: File? = null
    private var debuggable = false

    private var input: ShortArray? = null
    private var output: ShortArray? = null
    private var writer: ExecutorService? = null
    private var rate = 0
    private var target = 0
    private var count = 0

    /** Eventos pendientes para el registro. */
    private var startPending = false
    @Volatile private var finished: String? = null
    @Volatile private var finishedFrames = 0
    @Volatile private var finishedRate = 0

    fun install(context: Context) {
        dir = context.filesDir
        debuggable = context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
    }

    /** Si hay una captura en curso. */
    val active get() = input != null

    /** Si se pidió y la app es debuggable, prepara la captura (una vez por petición). */
    fun arm() {
        if (!debuggable || input != null) return
        val request = File(dir ?: return, REQUEST)
        if (!request.exists()) return
        request.delete()
        input = ShortArray(SECONDS * MAX_RATE)
        output = ShortArray(SECONDS * MAX_RATE)
        writer = Executors.newSingleThreadExecutor()
        rate = 0
        count = 0
    }

    /** Si graba: guarda la entrada [inp] y la salida [out] del tramo. */
    fun write(inp: FloatArray, out: FloatArray, frames: Int, sampleRate: Int) {
        val a = input ?: return
        val b = output ?: return
        if (rate != sampleRate) {
            // Al empezar o si cambia la frecuencia, se graba de nuevo.
            if (sampleRate > MAX_RATE) return
            rate = sampleRate
            target = SECONDS * sampleRate
            count = 0
            startPending = true
        }
        val n = minOf(frames, target - count)
        for (i in 0 until n) {
            a[count + i] = toShort(inp[i])
            b[count + i] = toShort(out[i])
        }
        count += n
        if (count >= target) finish()
    }

    private fun finish() {
        val a = input ?: return
        val b = output ?: return
        val pool = writer ?: return
        val frames = count
        val sampleRate = rate
        val folder = dir ?: return
        input = null
        output = null
        writer = null
        pool.execute {
            finished = try {
                writeWav(File(folder, INPUT), a, frames, sampleRate)
                writeWav(File(folder, OUTPUT), b, frames, sampleRate)
                "done"
            } catch (e: Exception) {
                Log.w(TAG, "No se pudo escribir la captura", e)
                "failed"
            }
            finishedFrames = frames
            finishedRate = sampleRate
        }
        pool.shutdown()
    }

    /** El siguiente evento pendiente (`start` antes que `done`), o null. */
    fun takeEvent(): Map<String, Any>? {
        if (startPending) {
            startPending = false
            return mapOf("state" to "start", "rate" to rate, "frames" to target)
        }
        val state = finished ?: return null
        finished = null
        return mapOf("state" to state, "rate" to finishedRate, "frames" to finishedFrames)
    }

    private fun toShort(v: Float): Short = v.roundToInt().coerceIn(-32768, 32767).toShort()

    private fun writeWav(file: File, samples: ShortArray, frames: Int, sampleRate: Int) {
        val dataBytes = frames * 2
        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        header.put("RIFF".toByteArray()).putInt(36 + dataBytes).put("WAVE".toByteArray())
        header.put("fmt ".toByteArray()).putInt(16).putShort(1).putShort(1)
        header.putInt(sampleRate).putInt(sampleRate * 2).putShort(2).putShort(16)
        header.put("data".toByteArray()).putInt(dataBytes)
        val body = ByteBuffer.allocate(dataBytes).order(ByteOrder.LITTLE_ENDIAN)
        body.asShortBuffer().put(samples, 0, frames)
        BufferedOutputStream(FileOutputStream(file)).use {
            it.write(header.array())
            it.write(body.array())
        }
    }
}
