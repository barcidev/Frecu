package com.frecu.frecu

import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioRouting
import android.os.Handler
import android.os.Looper
import android.util.Log
import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.webrtc.AudioTrackSink
import android.media.AudioTrack as OutputTrack

/**
 * Reproduce el audio compartido que recibe un enlace, ecualizado: es el
 * sumidero de la pista recibida (`org.webrtc.AudioTrack.addSink`), que da los
 * tramos decodificados (PCM 16 bits intercalado) antes de la ganancia de
 * salida, mientras la fábrica de recepción suena en silencio. Cada tramo pasa
 * a coma flotante estéreo, por [ShareAudioEq] y a un `AudioTrack` de música
 * propio, sin bloquear el hilo de WebRTC: su búfer (4 veces el mínimo) es la
 * cola, y si se llena se descarta el resto del tramo. Empieza a sonar con
 * 40 ms escritos. La curva sigue la salida real del `AudioTrack` propio.
 *
 * [usage] es el uso de ese `AudioTrack`: música (`USAGE_MEDIA`) en quien oye
 * a otra persona; voz (`USAGE_VOICE_COMMUNICATION`) en la escucha propia de
 * quien comparte ([ShareAudioMonitor]), con el volumen de llamada.
 */
internal class ShareAudioPlayer(
    val eq: ShareAudioEq,
    private val usage: Int = AudioAttributes.USAGE_MEDIA,
) : AudioTrackSink {
    private companion object {
        const val TAG = "FrecuShareAudio"
        const val PCM_16 = 16
        const val FULL_SCALE = 32768f
        const val START_S = 0.040
        const val BUFFER_FACTOR = 4

        /** Salidas del teléfono: la curva `builtIn`. */
        val BUILT_IN = setOf(
            AudioDeviceInfo.TYPE_BUILTIN_SPEAKER,
            AudioDeviceInfo.TYPE_BUILTIN_SPEAKER_SAFE,
            AudioDeviceInfo.TYPE_BUILTIN_EARPIECE,
        )
    }

    private val lock = Any()
    private val main = Handler(Looper.getMainLooper())
    private var output: OutputTrack? = null
    private var rate = 0
    private var written = 0
    private var playing = false
    private var released = false
    private var volume = 1f
    private var frames = FloatArray(0)

    private val routing = AudioRouting.OnRoutingChangedListener { router ->
        val device = router.routedDevice
        eq.setHeadphones(device != null && device.type !in BUILT_IN)
    }

    /** Volumen propio del audio compartido (0..1), después del limitador. */
    fun setVolume(value: Double) {
        synchronized(lock) {
            volume = value.coerceIn(0.0, 1.0).toFloat()
            output?.setVolume(volume)
        }
    }

    /** Suelta el `AudioTrack` propio; después no suena más. */
    fun release() {
        synchronized(lock) {
            released = true
            closeOutput()
        }
    }

    override fun onData(
        data: ByteBuffer,
        bitsPerSample: Int,
        sampleRate: Int,
        channels: Int,
        count: Int,
        timestamp: Long,
    ) {
        if (bitsPerSample != PCM_16 || channels < 1 || count <= 0 || sampleRate <= 0) return
        synchronized(lock) {
            if (released) return
            val track = outputFor(sampleRate) ?: return
            val samples = toStereo(data, channels, count)
            eq.process(samples, count, sampleRate)
            val done = track.write(samples, 0, count * 2, OutputTrack.WRITE_NON_BLOCKING)
            if (done > 0 && !playing) {
                written += done / 2
                if (written >= sampleRate * START_S) {
                    track.play()
                    playing = true
                }
            }
        }
    }

    /** El tramo en coma flotante estéreo intercalado (mono se duplica). */
    private fun toStereo(data: ByteBuffer, channels: Int, count: Int): FloatArray {
        if (frames.size < count * 2) frames = FloatArray(count * 2)
        val pcm = data.duplicate().order(ByteOrder.nativeOrder())
        val base = pcm.position()
        val right = if (channels > 1) 1 else 0
        for (i in 0 until count) {
            val at = base + i * channels * 2
            frames[2 * i] = pcm.getShort(at) / FULL_SCALE
            frames[2 * i + 1] = pcm.getShort(at + right * 2) / FULL_SCALE
        }
        return frames
    }

    /** El `AudioTrack` propio para [sampleRate]; se recrea si cambia. */
    private fun outputFor(sampleRate: Int): OutputTrack? {
        if (output != null && rate == sampleRate) return output
        closeOutput()
        rate = sampleRate
        output = create(sampleRate)
        return output
    }

    private fun create(sampleRate: Int): OutputTrack? {
        val minimum = OutputTrack.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_OUT_STEREO,
            AudioFormat.ENCODING_PCM_FLOAT,
        )
        if (minimum <= 0) return null
        val track = try {
            OutputTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(usage)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build(),
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_FLOAT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
                        .build(),
                )
                .setBufferSizeInBytes(minimum * BUFFER_FACTOR)
                .setTransferMode(OutputTrack.MODE_STREAM)
                .build()
        } catch (e: Exception) {
            Log.w(TAG, "Could not create the shared audio output", e)
            return null
        }
        if (track.state != OutputTrack.STATE_INITIALIZED) {
            track.release()
            return null
        }
        track.setVolume(volume)
        track.addOnRoutingChangedListener(routing, main)
        written = 0
        playing = false
        return track
    }

    private fun closeOutput() {
        val track = output ?: return
        output = null
        track.removeOnRoutingChangedListener(routing)
        try {
            track.pause()
            track.flush()
        } catch (e: IllegalStateException) {
            Log.w(TAG, "Could not stop the shared audio output", e)
        }
        track.release()
    }
}
