package com.frecu.frecu

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import io.flutter.plugin.common.MethodChannel
import org.webrtc.AudioTrack
import org.webrtc.DataChannel
import org.webrtc.IceCandidate
import org.webrtc.MediaStream
import org.webrtc.PeerConnection
import org.webrtc.PeerConnectionFactory
import org.webrtc.RtpReceiver
import org.webrtc.SdpObserver
import org.webrtc.SessionDescription

/**
 * Piezas comunes de los enlaces del audio compartido, de envío
 * ([FrecuShareAudio]) y de recepción ([ShareAudioReceiver]).
 */
internal object ShareAudioLinks {
    private const val TAG = "FrecuShareAudio"
    private const val BUFFER_MS = 10L

    private val main = Handler(Looper.getMainLooper())

    /** Corre [action] en el hilo principal (canal y eventos de Flutter). */
    fun reply(action: () -> Unit) {
        main.post(action)
    }

    /** Espera un tramo de audio (10 ms) en el hilo de captura de WebRTC. */
    fun pause() {
        try {
            Thread.sleep(BUFFER_MS)
        } catch (e: InterruptedException) {
            Thread.currentThread().interrupt()
        }
    }

    /** STUN y TURN como los de la voz: `{urls, username?, credential?}`. */
    fun configuration(raw: Any?, policy: String? = null): PeerConnection.RTCConfiguration {
        val servers = (raw as? List<*>).orEmpty().mapNotNull { item ->
            val server = item as? Map<*, *> ?: return@mapNotNull null
            val urls = when (val value = server["urls"]) {
                is String -> listOf(value)
                is List<*> -> value.filterIsInstance<String>()
                else -> emptyList()
            }
            if (urls.isEmpty()) return@mapNotNull null
            val builder = PeerConnection.IceServer.builder(urls)
            (server["username"] as? String)?.let { builder.setUsername(it) }
            (server["credential"] as? String)?.let { builder.setPassword(it) }
            builder.createIceServer()
        }
        return PeerConnection.RTCConfiguration(servers).apply {
            sdpSemantics = PeerConnection.SdpSemantics.UNIFIED_PLAN
            // FRECU_FORCE_RELAY: solo candidatos de relevo (TURN).
            if (policy == "relay") iceTransportsType = PeerConnection.IceTransportsType.RELAY
        }
    }

    /**
     * La voz ya inicializó WebRTC con sus pruebas de campo; si todavía no,
     * se inicializa aquí, sin ellas.
     */
    fun ensureInitialized(context: Context, plugin: FlutterWebRTCPlugin?) {
        val ready = try {
            plugin?.peerConnectionFactory != null
        } catch (e: Exception) {
            false
        }
        if (ready) return
        Log.i(TAG, "Initializing WebRTC for the shared audio")
        PeerConnectionFactory.initialize(
            PeerConnectionFactory.InitializationOptions.builder(context)
                .createInitializationOptions(),
        )
    }
}

/** Respuestas de crear y aplicar un SDP; los fallos van al canal. */
internal class ShareSdp(
    private val result: MethodChannel.Result,
    private val onCreated: (SessionDescription) -> Unit = {},
    private val onSet: () -> Unit = {},
) : SdpObserver {
    override fun onCreateSuccess(description: SessionDescription) = onCreated(description)

    override fun onSetSuccess() = onSet()

    override fun onCreateFailure(error: String?) = fail(error)

    override fun onSetFailure(error: String?) = fail(error)

    private fun fail(error: String?) {
        ShareAudioLinks.reply { result.error("sdp", error, null) }
    }
}

/** Avisa los candidatos ICE y la pista recibida; lo demás no se usa. */
internal class ShareObserver(
    private val peerId: String,
    private val onTrack: (AudioTrack) -> Unit,
    private val onCandidate: (IceCandidate) -> Unit,
) : PeerConnection.Observer {
    override fun onIceCandidate(candidate: IceCandidate) = onCandidate(candidate)

    override fun onAddTrack(receiver: RtpReceiver?, streams: Array<out MediaStream>?) {
        (receiver?.track() as? AudioTrack)?.let(onTrack)
    }

    override fun onIceConnectionChange(state: PeerConnection.IceConnectionState?) {
        Log.d("FrecuShareAudio", "Share link with $peerId: $state")
    }

    override fun onSignalingChange(state: PeerConnection.SignalingState?) = Unit

    override fun onIceConnectionReceivingChange(receiving: Boolean) = Unit

    override fun onIceGatheringChange(state: PeerConnection.IceGatheringState?) = Unit

    override fun onIceCandidatesRemoved(candidates: Array<out IceCandidate>?) = Unit

    override fun onAddStream(stream: MediaStream?) = Unit

    override fun onRemoveStream(stream: MediaStream?) = Unit

    override fun onDataChannel(channel: DataChannel?) = Unit

    override fun onRenegotiationNeeded() = Unit
}
