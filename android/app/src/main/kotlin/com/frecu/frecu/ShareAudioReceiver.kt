package com.frecu.frecu

import android.content.Context
import android.media.AudioAttributes
import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import io.flutter.plugin.common.MethodChannel
import org.webrtc.AudioTrack
import org.webrtc.MediaConstraints
import org.webrtc.PeerConnection
import org.webrtc.PeerConnectionFactory
import org.webrtc.SessionDescription
import org.webrtc.audio.JavaAudioDeviceModule

/**
 * Recepción del audio compartido por otra persona, con una fábrica de WebRTC
 * propia de solo recepción: salida estéreo de música (`USAGE_MEDIA`,
 * `CONTENT_TYPE_MUSIC`) a 48 kHz, sin micrófono, aparte de las voces de
 * flutter_webrtc (que en modo voz salen en mono). La fábrica suena en
 * silencio (`setSpeakerMute`): cada pista recibida tiene su
 * [ShareAudioPlayer], que ecualiza el audio con la curva de `setTone` y lo
 * reproduce por su propio `AudioTrack`, con el volumen. La pista se queda con
 * volumen 1. Todo en el hilo principal.
 */
internal class ShareAudioReceiver(
    private val context: Context,
    private val plugin: () -> FlutterWebRTCPlugin?,
    private val observer: (String, (AudioTrack) -> Unit) -> PeerConnection.Observer,
) {
    private companion object {
        const val SAMPLE_RATE = 48_000
    }

    private var module: JavaAudioDeviceModule? = null
    private var factory: PeerConnectionFactory? = null
    private val links = mutableMapOf<String, PeerConnection>()
    private val tracks = mutableMapOf<String, AudioTrack>()
    private val players = mutableMapOf<String, ShareAudioPlayer>()
    private var volume = 1.0
    private var tone: Pair<ShareTone, ShareTone>? = null

    /** El enlace de recepción con [peerId], si lo hay. */
    fun link(peerId: String?): PeerConnection? = links[peerId]

    /**
     * Enlace de solo recepción con la oferta remota [sdp]; devuelve la
     * respuesta sin ajustar (Dart la ajusta y la aplica con `setLocalAnswer`).
     */
    fun createAnswer(
        peerId: String,
        sdp: String,
        iceServers: Any?,
        policy: String?,
        result: MethodChannel.Result,
    ) {
        close(peerId)
        val factory = factory ?: create()
        val connection = factory.createPeerConnection(
            ShareAudioLinks.configuration(iceServers, policy),
            observer(peerId) { track -> ShareAudioLinks.reply { onTrack(peerId, track) } },
        ) ?: return result.error("peer", "Could not create the share link", null)
        links[peerId] = connection
        val answer = ShareSdp(
            result,
            onCreated = { ShareAudioLinks.reply { result.success(it.description) } },
        )
        val offer = ShareSdp(result, onSet = { connection.createAnswer(answer, MediaConstraints()) })
        connection.setRemoteDescription(offer, SessionDescription(SessionDescription.Type.OFFER, sdp))
    }

    /** Volumen del audio compartido (0..1); las voces no cambian. */
    fun setVolume(value: Double) {
        volume = value.coerceIn(0.0, 1.0)
        players.values.forEach { it.setVolume(volume) }
    }

    /** Curvas de `setTone`: la del teléfono y la de audífonos. */
    fun setTone(builtIn: ShareTone, headphones: ShareTone) {
        tone = builtIn to headphones
        players.values.forEach { it.eq.setTone(builtIn, headphones) }
    }

    /**
     * Cierra el enlace con [peerId]; sin enlaces se suelta la fábrica. El
     * sumidero se quita antes de soltar la pista.
     */
    fun close(peerId: String?) {
        val player = players.remove(peerId)
        val track = tracks.remove(peerId)
        if (player != null) {
            track?.removeSink(player)
            player.release()
        }
        links.remove(peerId)?.dispose() ?: return
        if (links.isNotEmpty()) return
        tone = null
        factory?.dispose()
        factory = null
        module?.release()
        module = null
    }

    fun closeAll() {
        links.keys.toList().forEach(::close)
    }

    private fun onTrack(peerId: String, track: AudioTrack) {
        if (links[peerId] == null) return
        players.remove(peerId)?.let { old ->
            tracks[peerId]?.removeSink(old)
            old.release()
        }
        val player = ShareAudioPlayer(ShareAudioEq())
        player.setVolume(volume)
        tone?.let { (builtIn, headphones) -> player.eq.setTone(builtIn, headphones) }
        tracks[peerId] = track
        players[peerId] = player
        track.addSink(player)
    }

    /** Si WebRTC llegara a grabar, su hilo espera 10 ms por tramo. */
    private fun create(): PeerConnectionFactory {
        ShareAudioLinks.ensureInitialized(context, plugin())
        val music = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
        val created = JavaAudioDeviceModule.builder(context)
            .setSampleRate(SAMPLE_RATE)
            .setUseStereoOutput(true)
            .setUseHardwareAcousticEchoCanceler(false)
            .setUseHardwareNoiseSuppressor(false)
            .setAudioAttributes(music)
            .setAudioBufferCallback { _, _, _, _, _, timestamp ->
                ShareAudioLinks.pause()
                timestamp
            }
            .createAudioDeviceModule()
        created.setAudioRecordEnabled(false)
        // Sigue pidiendo los tramos (y el sumidero los recibe), sin sonar.
        created.setSpeakerMute(true)
        module = created
        return PeerConnectionFactory.builder()
            .setAudioDeviceModule(created)
            .createPeerConnectionFactory()
            .also { factory = it }
    }
}
