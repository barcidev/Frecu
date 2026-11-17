package com.frecu.frecu

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioPlaybackCaptureConfiguration
import android.media.AudioRecord
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionConfig
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.util.Log
import androidx.annotation.RequiresApi
import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.log10
import org.webrtc.AudioSource
import org.webrtc.AudioTrack
import org.webrtc.IceCandidate
import org.webrtc.MediaConstraints
import org.webrtc.PeerConnection
import org.webrtc.PeerConnectionFactory
import org.webrtc.RtpTransceiver
import org.webrtc.SessionDescription
import org.webrtc.audio.AudioProcessingOptions
import org.webrtc.audio.JavaAudioDeviceModule

/**
 * Audio compartido del teléfono (canal `frecu/share_audio`, eventos por
 * `frecu/share_audio/events`), con fábricas de WebRTC propias, aparte de la
 * voz de flutter_webrtc.
 *
 * Envío (Android 10+): `start` pide el permiso de Android, pasa el servicio
 * de la frecu a `mediaProjection` y capta el audio de medios y juegos con
 * [AudioPlaybackCaptureConfiguration]. La fábrica de envío no abre el
 * micrófono (`setAudioRecordEnabled(false)`): su hilo de captura llama a
 * [JavaAudioDeviceModule.AudioBufferCallback] con el búfer en ceros, y ahí se
 * escriben 10 ms de la captura (la capacidad del búfer: 1920 bytes en estéreo
 * a 48 kHz) con una lectura bloqueante que marca el ritmo. En ese camino
 * WebRTC pasa `bytes = 0`, así que el tamaño sale del búfer, no de `bytes`.
 * Sin procesado de voz (eco, ruido, ganancia, paso alto) ni la cadena de
 * [WindFilter]: estéreo a 48 kHz tal cual.
 *
 * Recepción ([ShareAudioReceiver]): una fábrica de solo recepción con salida estéreo de música
 * (`USAGE_MEDIA`, `CONTENT_TYPE_MUSIC`) y la ganancia de `setVolume`.
 *
 * Escucha propia ([ShareAudioMonitor]): con `setMonitor`, quien comparte oye
 * su captura como los receptores, con el multimedia silenciado.
 *
 * Los SDP van y vuelven sin ajustar: Dart les aplica `tuneOpusMusic`.
 */
object FrecuShareAudio {
    /** `relay` si la compilación fuerza el relevo por TURN (`FRECU_FORCE_RELAY`). */
    private val MethodCall.policy: String? get() = argument<String>("iceTransportPolicy")

    private const val TAG = "FrecuShareAudio"
    private const val METHODS = "frecu/share_audio"
    private const val EVENTS = "frecu/share_audio/events"

    /** Código de la petición del permiso de captura. */
    const val REQUEST_CODE = 4781

    private const val SAMPLE_RATE = 48_000
    private const val CHANNELS = 2
    private const val BYTES_PER_FRAME = CHANNELS * 2
    private const val STREAM_ID = "frecu-share"

    /** Tramos de 10 ms por nivel: unos 10 niveles por segundo. */
    private const val LEVEL_EVERY = 10

    /** Nivel 0 de la franja (dBFS); 0 dBFS es 1. */
    private const val LEVEL_FLOOR_DB = -60.0

    private val main = Handler(Looper.getMainLooper())
    private var activity = WeakReference<Activity>(null)
    private var appContext: Context? = null
    private var plugin: FlutterWebRTCPlugin? = null
    private var methods: MethodChannel? = null
    private var events: EventChannel? = null
    private var sink: EventChannel.EventSink? = null
    private var pendingStart: MethodChannel.Result? = null

    // Envío: solo en el hilo principal, salvo [capture] (hilo de audio).
    private var projection: MediaProjection? = null

    @Volatile
    private var capture: AudioRecord? = null
    private var sendModule: JavaAudioDeviceModule? = null
    private var sendFactory: PeerConnectionFactory? = null
    private var sendSource: AudioSource? = null
    private var sendTrack: AudioTrack? = null
    private val senders = mutableMapOf<String, PeerConnection>()

    // Recepción ([ShareAudioReceiver]): solo en el hilo principal.
    private var receiver: ShareAudioReceiver? = null

    // Escucha propia: se crea y se maneja en el hilo principal; [ShareAudioMonitor.feed], en el de audio.
    @Volatile
    private var monitor: ShareAudioMonitor? = null

    // Nivel de la captura: solo en el hilo de audio.
    private var levelSum = 0.0
    private var levelSamples = 0
    private var levelBuffers = 0
    private var warnedFormat = false

    fun install(activity: Activity, messenger: BinaryMessenger, webrtc: FlutterWebRTCPlugin?) {
        this.activity = WeakReference(activity)
        appContext = activity.applicationContext
        plugin = webrtc
        receiver?.closeAll()
        receiver = ShareAudioReceiver(activity.applicationContext, { plugin }, ::observer)
        if (monitor == null) {
            ShareAudioMonitor.restoreMedia(activity.applicationContext)
            monitor = ShareAudioMonitor(activity.applicationContext)
        }
        FrecuRoomService.onStopShare = { stopFromSystem() }
        methods = MethodChannel(messenger, METHODS).apply {
            setMethodCallHandler { call, result -> handle(call, result) }
        }
        events = EventChannel(messenger, EVENTS).apply {
            setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    sink = events
                }

                override fun onCancel(arguments: Any?) {
                    sink = null
                }
            })
        }
    }

    /** Sin motor no hay frecu: suelta la captura y los enlaces. */
    fun uninstall() {
        FrecuRoomService.onStopShare = null
        pendingStart?.success(false)
        pendingStart = null
        releaseCapture()
        receiver?.closeAll()
        receiver = null
        methods?.setMethodCallHandler(null)
        methods = null
        events?.setStreamHandler(null)
        events = null
        sink = null
        plugin = null
        activity.clear()
    }

    /** El resultado del diálogo de Android; `true` si era el de compartir. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val result = pendingStart ?: return true
        pendingStart = null
        val granted = resultCode == Activity.RESULT_OK && data != null &&
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && begin(resultCode, data)
        result.success(granted)
        return true
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        val peerId = call.argument<String>("peerId")
        when (call.method) {
            "supported" -> result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q)
            "start" -> start(result)
            "stop" -> {
                releaseCapture()
                result.success(null)
            }
            "setSending" -> {
                sendTrack?.setEnabled(call.argument<Boolean>("enabled") ?: true)
                result.success(null)
            }
            "createOffer" -> createOffer(peerId, call.argument("iceServers"), call.policy, result)
            "setLocalOffer" -> describe(
                senders[peerId], SessionDescription.Type.OFFER, call, result, local = true,
            )
            "setRemoteAnswer" -> describe(
                senders[peerId], SessionDescription.Type.ANSWER, call, result, local = false,
            )
            "createAnswer" -> {
                val sdp = call.argument<String>("sdp")
                val receiving = receiver
                if (peerId == null || sdp == null || receiving == null) {
                    result.error("peer", "Missing the share offer", null)
                } else {
                    receiving.createAnswer(peerId, sdp, call.argument("iceServers"), call.policy, result)
                }
            }
            "setLocalAnswer" -> describe(
                receiver?.link(peerId), SessionDescription.Type.ANSWER, call, result, local = true,
            )
            "setVolume" -> {
                receiver?.setVolume(call.argument<Number>("volume")?.toDouble() ?: 1.0)
                result.success(null)
            }
            "setTone" -> setTone(call, result) { b, h -> receiver?.setTone(b, h) }
            "addIce" -> {
                addIce(peerId, call)
                result.success(null)
            }
            "closePeer" -> {
                closePeer(peerId)
                result.success(null)
            }
            else -> if (!handleMonitor(call, result)) result.notImplemented()
        }
    }

    /** Métodos de la escucha propia ([ShareAudioMonitor]); `false` si no es uno de ellos. */
    private fun handleMonitor(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "setMonitor" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                if (!enabled || capture != null) monitor?.setEnabled(enabled)
                result.success(null)
            }
            "setMonitorVolume" -> {
                monitor?.setVolume(call.argument<Number>("volume")?.toDouble() ?: 1.0)
                result.success(null)
            }
            "setMonitorTone" -> setTone(call, result) { b, h -> monitor?.setTone(b, h) }
            else -> return false
        }
        return true
    }

    // ---- Envío ----

    private fun start(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return result.success(false)
        if (capture != null) return result.success(true)
        val current = activity.get()
        if (current == null || pendingStart != null) return result.success(false)
        val manager = current.getSystemService(MediaProjectionManager::class.java)
            ?: return result.success(false)
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            manager.createScreenCaptureIntent(MediaProjectionConfig.createConfigForDefaultDisplay())
        } else {
            manager.createScreenCaptureIntent()
        }
        pendingStart = result
        try {
            @Suppress("DEPRECATION")
            current.startActivityForResult(intent, REQUEST_CODE)
        } catch (e: Exception) {
            Log.e(TAG, "Could not ask to capture the audio", e)
            pendingStart = null
            result.success(false)
        }
    }

    /**
     * Con el permiso: servicio con `mediaProjection` (antes de
     * `getMediaProjection`, como pide Android 14), proyección, captura y
     * fábrica de envío. Si algo falla, suelta todo y devuelve `false`.
     */
    @RequiresApi(Build.VERSION_CODES.Q)
    private fun begin(resultCode: Int, data: Intent): Boolean {
        val context = appContext ?: return false
        if (!FrecuRoomService.setMediaProjection(true)) {
            Log.w(TAG, "The room service could not take the mediaProjection type")
            FrecuRoomService.setMediaProjection(false)
            return false
        }
        return try {
            val manager = context.getSystemService(MediaProjectionManager::class.java)
            val granted = manager.getMediaProjection(resultCode, data)
                ?: throw IllegalStateException("No media projection")
            projection = granted
            granted.registerCallback(projectionCallback, main)
            val record = captureRecord(granted)
            record.startRecording()
            capture = record
            createSender(context)
            true
        } catch (e: Exception) {
            Log.e(TAG, "Could not start capturing the phone audio", e)
            releaseCapture()
            false
        }
    }

    /** Audio de medios, juegos y sin uso declarado, sin el de Frecu. */
    @SuppressLint("MissingPermission")
    @RequiresApi(Build.VERSION_CODES.Q)
    private fun captureRecord(projection: MediaProjection): AudioRecord {
        val config = AudioPlaybackCaptureConfiguration.Builder(projection)
            .addMatchingUsage(AudioAttributes.USAGE_MEDIA)
            .addMatchingUsage(AudioAttributes.USAGE_GAME)
            .addMatchingUsage(AudioAttributes.USAGE_UNKNOWN)
            .excludeUid(Process.myUid())
            .build()
        val format = AudioFormat.Builder()
            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
            .setSampleRate(SAMPLE_RATE)
            .setChannelMask(AudioFormat.CHANNEL_IN_STEREO)
            .build()
        val minimum = AudioRecord.getMinBufferSize(
            SAMPLE_RATE, AudioFormat.CHANNEL_IN_STEREO, AudioFormat.ENCODING_PCM_16BIT,
        )
        val tenMs = SAMPLE_RATE / 100 * BYTES_PER_FRAME
        return AudioRecord.Builder()
            .setAudioFormat(format)
            .setBufferSizeInBytes(maxOf(minimum, tenMs * 8))
            .setAudioPlaybackCaptureConfig(config)
            .build()
    }

    private val projectionCallback = object : MediaProjection.Callback() {
        override fun onStop() {
            // También llega al detenerla nosotros: entonces ya no hay proyección.
            if (projection != null) stopFromSystem()
        }
    }

    /** Android o la tarjeta detuvieron la captura: se suelta y se avisa. */
    private fun stopFromSystem() {
        if (projection == null && capture == null) return
        releaseCapture()
        emit(mapOf("type" to "stopped"))
    }

    private fun createSender(context: Context) {
        ShareAudioLinks.ensureInitialized(context, plugin)
        val module = JavaAudioDeviceModule.builder(context)
            .setSampleRate(SAMPLE_RATE)
            .setUseStereoInput(true)
            .setUseHardwareAcousticEchoCanceler(false)
            .setUseHardwareNoiseSuppressor(false)
            .setAudioBufferCallback(::onCaptureBuffer)
            .createAudioDeviceModule()
        // Sin micrófono: el búfer lo llena la captura.
        module.setAudioRecordEnabled(false)
        sendModule = module
        val factory = PeerConnectionFactory.builder()
            .setAudioDeviceModule(module)
            .createPeerConnectionFactory()
        sendFactory = factory
        val constraints = MediaConstraints().apply {
            for (key in RAW_AUDIO) mandatory.add(MediaConstraints.KeyValuePair(key, "false"))
        }
        val source = factory.createAudioSource(constraints)
        sendSource = source
        val track = factory.createAudioTrack("frecu-share-audio", source)
        try {
            track.setAudioProcessingOptions(AudioProcessingOptions.raw())
        } catch (e: Throwable) {
            Log.w(TAG, "Raw audio processing options not applied", e)
        }
        sendTrack = track
    }

    /**
     * Hilo de captura de WebRTC: escribe 10 ms de la captura sobre el búfer
     * en ceros. Lee la capacidad del búfer, no `bytes`: sin la grabación de
     * WebRTC llega en 0 y una lectura de 0 bytes nunca consumiría la captura.
     * La lectura bloqueante marca el ritmo; sin captura, espera 10 ms para no
     * girar sin pausa.
     */
    @Suppress("UNUSED_PARAMETER")
    private fun onCaptureBuffer(
        buffer: ByteBuffer,
        format: Int,
        channels: Int,
        rate: Int,
        bytes: Int,
        timestamp: Long,
    ): Long {
        if ((channels != CHANNELS || rate != SAMPLE_RATE) && !warnedFormat) {
            warnedFormat = true
            Log.w(TAG, "WebRTC asks for $channels channels at $rate Hz")
        }
        val record = capture
        val read = if (record == null) {
            0
        } else {
            try {
                val target = buffer.duplicate()
                target.clear()
                record.read(target, target.capacity(), AudioRecord.READ_BLOCKING)
            } catch (e: Exception) {
                0
            }
        }
        if (read <= 0) {
            ShareAudioLinks.pause()
            return timestamp
        }
        measure(buffer, read)
        monitor?.feed(buffer, read, timestamp)
        return timestamp
    }

    /** Suma la energía del tramo y avisa el nivel cada [LEVEL_EVERY] tramos. */
    private fun measure(buffer: ByteBuffer, bytes: Int) {
        val samples = buffer.duplicate().apply { clear() }
            .order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
        val count = minOf(bytes / 2, samples.capacity())
        for (i in 0 until count) {
            val x = samples.get(i) / 32768.0
            levelSum += x * x
        }
        levelSamples += count
        if (++levelBuffers < LEVEL_EVERY) return
        val mean = if (levelSamples > 0) levelSum / levelSamples else 0.0
        levelSum = 0.0
        levelSamples = 0
        levelBuffers = 0
        val db = if (mean > 0) 10 * log10(mean) else LEVEL_FLOOR_DB
        val value = ((db - LEVEL_FLOOR_DB) / -LEVEL_FLOOR_DB).coerceIn(0.0, 1.0)
        ShareAudioLinks.reply { emit(mapOf("type" to "level", "value" to value)) }
    }

    private fun createOffer(
        peerId: String?,
        iceServers: Any?,
        policy: String?,
        result: MethodChannel.Result,
    ) {
        val factory = sendFactory
        val track = sendTrack
        if (peerId == null || factory == null || track == null) {
            return result.error("not_sharing", "Not capturing the phone audio", null)
        }
        closePeer(peerId)
        val connection = factory.createPeerConnection(
            ShareAudioLinks.configuration(iceServers, policy),
            observer(peerId),
        )
            ?: return result.error("peer", "Could not create the share link", null)
        connection.addTransceiver(
            track,
            RtpTransceiver.RtpTransceiverInit(
                RtpTransceiver.RtpTransceiverDirection.SEND_ONLY,
                listOf(STREAM_ID),
            ),
        )
        senders[peerId] = connection
        connection.createOffer(
            ShareSdp(result, onCreated = { ShareAudioLinks.reply { result.success(it.description) } }),
            MediaConstraints(),
        )
    }

    /**
     * Suelta la escucha propia (devuelve el multimedia), la captura, los
     * enlaces de envío y el tipo `mediaProjection`.
     */
    private fun releaseCapture() {
        monitor?.release()
        val record = capture
        capture = null
        try {
            record?.stop()
        } catch (e: Exception) {
            Log.w(TAG, "Could not stop the capture", e)
        }
        senders.values.forEach { it.dispose() }
        senders.clear()
        sendTrack?.dispose()
        sendTrack = null
        sendSource?.dispose()
        sendSource = null
        sendFactory?.dispose()
        sendFactory = null
        sendModule?.release()
        sendModule = null
        record?.release()
        val granted = projection ?: return
        projection = null
        try {
            granted.unregisterCallback(projectionCallback)
            granted.stop()
        } catch (e: Exception) {
            Log.w(TAG, "Could not stop the media projection", e)
        }
        FrecuRoomService.setMediaProjection(false)
    }

    // ---- Comunes ----

    private fun describe(
        connection: PeerConnection?,
        type: SessionDescription.Type,
        call: MethodCall,
        result: MethodChannel.Result,
        local: Boolean,
    ) {
        val sdp = call.argument<String>("sdp")
        if (connection == null || sdp == null) {
            return result.error("peer", "No share link for ${call.argument<String>("peerId")}", null)
        }
        val observer = ShareSdp(result, onSet = { ShareAudioLinks.reply { result.success(null) } })
        val description = SessionDescription(type, sdp)
        if (local) {
            connection.setLocalDescription(observer, description)
        } else {
            connection.setRemoteDescription(observer, description)
        }
    }

    /**
     * Las curvas `{builtIn, headphones}` del audio compartido (`setTone`, en
     * quien oye; `setMonitorTone`, en la escucha propia), que pasa a [apply].
     */
    private fun setTone(
        call: MethodCall,
        result: MethodChannel.Result,
        apply: (ShareTone, ShareTone) -> Unit,
    ) {
        val builtIn = ShareTone.parse(call.argument<Any>("builtIn"))
        val headphones = ShareTone.parse(call.argument<Any>("headphones"))
        if (builtIn == null || headphones == null) {
            result.error("tone", "Could not read the shared audio tone", null)
            return
        }
        apply(builtIn, headphones)
        result.success(null)
    }

    private fun addIce(peerId: String?, call: MethodCall) {
        val candidate = call.argument<String>("candidate") ?: return
        val connection = senders[peerId] ?: receiver?.link(peerId) ?: return
        connection.addIceCandidate(
            IceCandidate(
                call.argument<String>("sdpMid"),
                call.argument<Int>("sdpMLineIndex") ?: 0,
                candidate,
            ),
        )
    }

    private fun closePeer(peerId: String?) {
        senders.remove(peerId)?.dispose()
        receiver?.close(peerId)
    }

    private fun observer(
        peerId: String,
        onTrack: (AudioTrack) -> Unit = {},
    ): PeerConnection.Observer = ShareObserver(peerId, onTrack) { candidate ->
        ShareAudioLinks.reply {
            emit(
                mapOf(
                    "type" to "ice",
                    "peerId" to peerId,
                    "candidate" to candidate.sdp,
                    "sdpMid" to candidate.sdpMid,
                    "sdpMLineIndex" to candidate.sdpMLineIndex,
                ),
            )
        }
    }

    private fun emit(event: Map<String, Any?>) {
        sink?.success(event)
    }

    /** Sin procesado de voz: el audio compartido va tal cual. */
    private val RAW_AUDIO = listOf(
        "googEchoCancellation",
        "googAutoGainControl",
        "googNoiseSuppression",
        "googHighpassFilter",
    )
}
