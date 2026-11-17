package com.frecu.frecu

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.os.Build
import android.util.Log
import androidx.annotation.RequiresApi
import java.nio.ByteBuffer

/**
 * Escucha propia de quien comparte: oye su captura como los receptores, en
 * vez de la app de origen.
 *
 * Encendida ([setEnabled]), silencia el volumen multimedia (`ADJUST_MUTE`,
 * solo si no lo estaba: la captura de reproducción no depende de él) y pasa
 * cada tramo captado ([feed]) a un [ShareAudioPlayer] con
 * `USAGE_VOICE_COMMUNICATION`: la curva y el limitador de los receptores, y
 * el volumen y la salida de la voz (los botones de llamada mueven las dos).
 * Apagada, suelta el reproductor y devuelve el multimedia si lo silenció.
 * Mientras está silenciado por Frecu queda una marca en `SharedPreferences`:
 * si la app muere compartiendo, [restoreMedia] lo devuelve al volver.
 *
 * [setEnabled], [setVolume], [setTone] y [release] van en el hilo principal;
 * [feed], en el de captura.
 */
internal class ShareAudioMonitor(context: Context) {
    companion object {
        private const val TAG = "FrecuShareAudio"
        private const val PREFS = "frecu_share_audio"
        private const val MUTED_KEY = "media_muted"
        private const val PCM_16 = 16
        private const val SAMPLE_RATE = 48_000
        private const val CHANNELS = 2
        private const val BYTES_PER_FRAME = CHANNELS * 2

        /** Devuelve el multimedia si Frecu lo dejó silenciado (murió compartiendo). */
        fun restoreMedia(context: Context) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            if (!prefs.getBoolean(MUTED_KEY, false)) return
            context.getSystemService(AudioManager::class.java)?.let(::unmute)
            prefs.edit().remove(MUTED_KEY).apply()
        }

        private fun unmute(audio: AudioManager) {
            try {
                audio.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_UNMUTE, 0)
            } catch (e: Exception) {
                Log.w(TAG, "Could not unmute the media volume", e)
            }
        }
    }

    private val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private val audio = context.getSystemService(AudioManager::class.java)

    @Volatile
    private var player: ShareAudioPlayer? = null
    private var mutedMedia = false

    /** Hasta que Dart fije el volumen, en silencio (la entrada suave empieza en 0). */
    private var volume = 0.0
    private var tone: Pair<ShareTone, ShareTone>? = null

    /** Enciende o apaga la escucha propia. */
    fun setEnabled(enabled: Boolean) {
        if (!enabled) return disable()
        if (player != null || Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        if (!muteMedia()) {
            Log.w(TAG, "The media volume is not muted: the sharer hears the source app")
            return
        }
        val created = ShareAudioPlayer(ShareAudioEq(), AudioAttributes.USAGE_VOICE_COMMUNICATION)
        created.setVolume(volume)
        tone?.let { (builtIn, headphones) -> created.eq.setTone(builtIn, headphones) }
        player = created
    }

    /** Volumen de la escucha propia (0..1), después del limitador. */
    fun setVolume(value: Double) {
        volume = value.coerceIn(0.0, 1.0)
        player?.setVolume(volume)
    }

    /** Curvas de `setMonitorTone`: la del teléfono y la de audífonos. */
    fun setTone(builtIn: ShareTone, headphones: ShareTone) {
        tone = builtIn to headphones
        player?.eq?.setTone(builtIn, headphones)
    }

    /** Hilo de captura: los [bytes] leídos del tramo (PCM 16 bits estéreo a 48 kHz). */
    fun feed(buffer: ByteBuffer, bytes: Int, timestamp: Long) {
        val playing = player ?: return
        val frames = bytes / BYTES_PER_FRAME
        if (frames <= 0) return
        playing.onData(buffer.duplicate().apply { clear() }, PCM_16, SAMPLE_RATE, CHANNELS, frames, timestamp)
    }

    /** Al soltar la captura: se apaga y olvida el volumen y la curva. */
    fun release() {
        disable()
        volume = 0.0
        tone = null
    }

    private fun disable() {
        val playing = player
        player = null
        playing?.release()
        if (!mutedMedia) return
        mutedMedia = false
        audio?.let(::unmute)
        prefs.edit().remove(MUTED_KEY).apply()
    }

    /** `true` si el multimedia quedó silenciado (por Frecu o porque ya lo estaba). */
    @RequiresApi(Build.VERSION_CODES.M)
    private fun muteMedia(): Boolean {
        val manager = audio ?: return false
        return try {
            if (manager.isStreamMute(AudioManager.STREAM_MUSIC)) return true
            manager.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_MUTE, 0)
            if (!manager.isStreamMute(AudioManager.STREAM_MUSIC)) return false
            mutedMedia = true
            prefs.edit().putBoolean(MUTED_KEY, true).apply()
            true
        } catch (e: Exception) {
            Log.w(TAG, "Could not mute the media volume", e)
            false
        }
    }
}
