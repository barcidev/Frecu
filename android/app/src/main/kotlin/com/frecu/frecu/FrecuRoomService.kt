package com.frecu.frecu

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Servicio en primer plano de la frecu activa (canal `frecu/room_service`).
 *
 * Mantiene la voz con la pantalla apagada (micrófono y, si se comparte, la
 * ubicación) y muestra la frecu como un reproductor: una notificación de
 * medios atada a [FrecuMediaSession], con la carátula que dibuja la app, el
 * nombre de la frecu, lo que pasa en ella y sus botones. Los toques vuelven a
 * la app por el mismo canal (`action` con el id del botón).
 *
 * La app manda todo ya traducido y dibujado: `start` con el nombre del canal
 * de notificaciones y el contenido, `update` con el contenido nuevo,
 * `setLocation` y `stop`. Si el servicio se detiene sin que la app lo pida
 * (Android no lo deja pasar a primer plano en su primer arranque, o lo
 * destruye), avisa `stopped` con el motivo (`promote` o `destroyed`): la app
 * lo vuelve a intentar al volver al frente.
 *
 * Mientras se comparte el audio del teléfono ([FrecuShareAudio]), el servicio
 * lleva también el tipo `mediaProjection` ([setMediaProjection]), y el botón
 * `stopShare` de la tarjeta lo atiende lo nativo ([onStopShare]), sin Dart.
 */
class FrecuRoomService : Service() {
    companion object {
        private const val TAG = "FrecuRoomService"
        private const val METHODS = "frecu/room_service"
        private const val CHANNEL_ID = "frecu_foreground_service"
        private const val NOTIFICATION_ID = 4780
        private const val ACTION_START = "com.frecu.frecu.room.START"
        private const val ACTION_BUTTON = "com.frecu.frecu.room.BUTTON"
        private const val EXTRA_BUTTON = "button"

        /** Extra del toque en la tarjeta: `invite` abre la frecu con el QR. */
        const val EXTRA_OPEN = "com.frecu.frecu.room.OPEN"

        private val main = Handler(Looper.getMainLooper())
        private var methods: MethodChannel? = null
        private var appContext: Context? = null
        private var content: RoomContent? = null
        private var location = false
        private var mediaProjection = false
        private var lockScreenControls = true
        private var channelName = "Frecu"
        private var channelDescription = ""
        private var instance: FrecuRoomService? = null

        /** Hilo que decodifica las carátulas nuevas, fuera del principal. */
        private var decoder: ExecutorService? = null

        /**
         * Turno de la última carátula pedida: una decodificación solo se
         * aplica si nadie pidió otra (o ninguna) después.
         */
        @Volatile
        private var artRequest = 0

        /**
         * `ACTION_START` pedidos con `startForegroundService` que el servicio
         * aún no atendió. Mientras haya alguno, pararlo sin `startForeground`
         * cierra la app (`ForegroundServiceDidNotStartInTimeException`).
         */
        private var pendingStarts = 0

        /** Id del botón «Detener» del audio compartido. */
        private const val STOP_SHARE = "stopShare"

        /**
         * Detiene el audio compartido: el botón `stopShare` de la tarjeta y
         * el fin de la frecu. Lo pone [FrecuShareAudio].
         */
        var onStopShare: (() -> Unit)? = null

        /**
         * Suma o quita el tipo `mediaProjection` y vuelve a pasar a primer
         * plano. Va en el hilo principal, después de que la persona aceptó
         * compartir y antes de `getMediaProjection` (Android 14 lo exige).
         * Devuelve si el servicio quedó con ese tipo (o sin él, al quitarlo).
         */
        fun setMediaProjection(active: Boolean): Boolean {
            mediaProjection = active
            val service = instance ?: return !active
            return service.promote() == active
        }

        fun install(context: Context, messenger: BinaryMessenger) {
            val app = context.applicationContext
            appContext = app
            FrecuMediaSession.onAction = { id -> dispatch(id) }
            methods = MethodChannel(messenger, METHODS).apply {
                setMethodCallHandler { call, result ->
                    val args = call.arguments as? Map<*, *>
                    when (call.method) {
                        "start" -> {
                            channelName = args?.get("channelName") as? String ?: channelName
                            channelDescription =
                                args?.get("channelDescription") as? String ?: channelDescription
                            location = args?.get("location") == true
                            val contentMap = args?.get("content") as? Map<*, *>
                            lockScreenControls = (args?.get("lockScreenControls") as? Boolean)
                                ?: (contentMap?.get("lockScreenControls") as? Boolean)
                                ?: true
                            content = read(contentMap, previous = null)
                            result.success(start(app))
                        }
                        "update" -> {
                            (args?.get("lockScreenControls") as? Boolean)?.let {
                                lockScreenControls = it
                            }
                            if (args == null || args.keys.any { it != "lockScreenControls" }) {
                                content = read(args, previous = content)
                            }
                            instance?.render()
                            result.success(null)
                        }
                        "refresh" -> {
                            instance?.repost()
                            result.success(null)
                        }
                        "setLocation" -> {
                            location = call.arguments == true
                            instance?.promote()
                            result.success(null)
                        }
                        "stop" -> {
                            stop(app)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                }
            }
        }

        /**
         * Sin motor de Flutter no hay frecu: la voz y la conexión viven en él.
         * Al soltarlo (la app se cierra) también se va el servicio.
         */
        fun uninstall(context: Context) {
            methods?.setMethodCallHandler(null)
            methods = null
            FrecuMediaSession.onAction = null
            stop(context.applicationContext)
        }

        /** El toque en la tarjeta pidió abrir la frecu con [open] (`invite`). */
        fun opened(open: String?) {
            if (open == "invite") dispatch("invite")
        }

        private fun start(context: Context): Boolean = try {
            ContextCompat.startForegroundService(
                context,
                Intent(context, FrecuRoomService::class.java).setAction(ACTION_START),
            )
            pendingStarts++
            true
        } catch (e: Exception) {
            Log.e(TAG, "Could not start the room service", e)
            false
        }

        private fun stop(context: Context) {
            // Lo pidió la app: al destruirse no avisa `stopped`.
            instance?.stoppedByApp = true
            // Sin frecu no se comparte: la captura se va con el servicio.
            if (mediaProjection) onStopShare?.invoke()
            content = null
            location = false
            mediaProjection = false
            lockScreenControls = true
            // Una carátula que aún se decodifica ya no cuenta.
            artRequest++
            decoder?.shutdown()
            decoder = null
            // Con un arranque sin atender, `stopService` cerraría la app: ese
            // `ACTION_START`, ya sin contenido, pasa a primer plano y se para.
            if (pendingStarts == 0) {
                context.stopService(Intent(context, FrecuRoomService::class.java))
            }
        }

        /**
         * Lee el contenido de la app. Con `keepArt` sigue la carátula de
         * [previous], ya decodificada; una nueva se decodifica en [decoder] y,
         * mientras tanto, también sigue la de [previous].
         */
        private fun read(map: Map<*, *>?, previous: RoomContent?): RoomContent {
            val bytes = map?.get("art") as? ByteArray
            val keep = map?.get("keepArt") == true
            // `keepArt` es la última que llegó: si aún se decodifica, se
            // queda con ella al terminar.
            if (!keep) artRequest++
            if (bytes != null) decode(bytes, artRequest)
            return RoomContent.from(map, art = if (keep || bytes != null) previous?.art else null)
        }

        /** Decodifica [bytes] fuera del hilo principal y la aplica en él. */
        private fun decode(bytes: ByteArray, request: Int) {
            val executor = decoder ?: Executors.newSingleThreadExecutor().also { decoder = it }
            executor.execute {
                // Ya hay otra más nueva: esta no se ve.
                if (request != artRequest) return@execute
                val art = RoomContent.decode(bytes)
                main.post {
                    if (request != artRequest) return@post
                    val current = content ?: return@post
                    content = current.copy(art = art)
                    instance?.render()
                }
            }
        }

        private fun dispatch(id: String) {
            if (id == STOP_SHARE) {
                // Lo nativo lo detiene y avisa a la app con `stopped`.
                main.post { onStopShare?.invoke() }
                return
            }
            val channel = methods
            if (channel == null) {
                // Sin la app no hay a quién avisar: «Salir» al menos se va.
                if (id == "leave") appContext?.let { stop(it) }
                return
            }
            main.post { channel.invokeMethod("action", id) }
        }
    }

    private var wakeLock: PowerManager.WakeLock? = null
    private var wifiLock: WifiManager.WifiLock? = null

    /** Ya pasó a primer plano alguna vez (las siguientes son re-promociones). */
    private var foreground = false

    /** La app pidió detenerlo (`stop`): no hace falta avisarle. */
    private var stoppedByApp = false

    /** Por qué se detiene solo, para el aviso `stopped` a la app. */
    private var stopReason = "destroyed"

    /** Lo último que se publicó en la tarjeta, para no repetirlo. */
    private var shown: RoomContent? = null

    /** Visibilidad en pantalla bloqueada de lo último que se publicó. */
    private var shownLockScreenControls: Boolean? = null

    /** Lo que abre la tarjeta: sin y con la hoja del QR (extras fijos). */
    private val openIntents = arrayOfNulls<PendingIntent>(2)

    /** Ids de los botones de [buttonIntents], por posición. */
    private var buttonIds: List<String> = emptyList()
    private var buttonIntents: List<PendingIntent> = emptyList()

    override fun onCreate() {
        super.onCreate()
        instance = this
        createChannel()
        // La voz sigue con la pantalla apagada.
        wakeLock = (getSystemService(Context.POWER_SERVICE) as PowerManager)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Frecu:Room")
            .apply {
                setReferenceCounted(false)
                acquire()
            }
        wifiLock = holdWifi()
        FrecuMediaSession.setPlayer(this, true)
    }

    /**
     * El Wi-Fi sin ahorro de energía mientras dure la frecu, también con la
     * pantalla apagada. Desde Android 14, Android lo cambia por baja latencia,
     * que solo rige con la pantalla encendida y la app al frente. Sin él, la
     * frecu sigue igual.
     */
    @Suppress("DEPRECATION")
    private fun holdWifi(): WifiManager.WifiLock? = try {
        (applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager)
            ?.createWifiLock(WifiManager.WIFI_MODE_FULL_HIGH_PERF, "Frecu:Room")
            ?.apply {
                setReferenceCounted(false)
                acquire()
            }
    } catch (e: Exception) {
        Log.w(TAG, "Could not hold the Wi-Fi lock", e)
        null
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_START) {
            pendingStarts = maxOf(0, pendingStarts - 1)
            // Una frecu nueva: si Android lo detiene, la app debe saberlo.
            if (content != null) stoppedByApp = false
            // Lo arrancó `startForegroundService`: pasa a primer plano antes
            // de cualquier `stopSelf`, también sin frecu (con la tarjeta
            // vacía), o Android cierra la app.
            promote()
        }
        if (intent?.action == ACTION_BUTTON) {
            intent.getStringExtra(EXTRA_BUTTON)?.let { dispatch(it) }
        }
        if (content == null) {
            // Sin frecu (la app ya la cerró, o un botón de una notificación
            // vieja): nada que mostrar. Si falta otro `ACTION_START`, para
            // ese, ya en primer plano.
            stoppedByApp = true
            if (pendingStarts == 0) stopSelf()
        }
        // Si Android mata la app, la frecu no vuelve sola.
        return START_NOT_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    /** Cerrar la app desde recientes termina la frecu. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        stopSelf()
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        if (!stoppedByApp) notifyStopped(stopReason)
        wakeLock?.run { if (isHeld) release() }
        wakeLock = null
        wifiLock?.run { if (isHeld) release() }
        wifiLock = null
        FrecuMediaSession.setPlayer(this, false)
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    /**
     * Pasa (o vuelve a pasar) a primer plano con los tipos de ahora:
     * micrófono y, mientras se comparten, ubicación y audio del teléfono
     * (`mediaProjection`). Si Android no deja la ubicación, sigue sin ella;
     * si tampoco deja la proyección, solo con el micrófono. Devuelve si quedó
     * con el tipo `mediaProjection`. Si ninguno funciona, solo el primer
     * arranque detiene el servicio; una re-promoción fallida lo deja como
     * estaba y queda registrada.
     */
    private fun promote(): Boolean {
        val notification = build()
        val attempts = listOf(
            types(location, mediaProjection),
            types(false, mediaProjection),
            types(false, false),
        ).distinct()
        for (types in attempts) {
            try {
                ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, types)
                foreground = true
                shown = content
                shownLockScreenControls = lockScreenControls
                showInPlayer()
                return hasProjection(types)
            } catch (e: Exception) {
                Log.w(TAG, "Foreground with types $types refused", e)
            }
        }
        if (foreground) {
            // Re-promoción rechazada (Android 14+ desde segundo plano, por
            // ejemplo al detener compartir con la pantalla bloqueada): sigue
            // en primer plano con los tipos de antes, su wake lock y la voz.
            Log.e(TAG, "Could not promote the room service again; keeping it")
            return false
        }
        Log.e(TAG, "Could not start the room service in the foreground")
        stopReason = "promote"
        stopSelf()
        return false
    }

    /** Avisa a la app que el servicio se detuvo sin que lo pidiera. */
    private fun notifyStopped(reason: String) {
        val channel = methods ?: return
        main.post { channel.invokeMethod("stopped", reason) }
    }

    private fun types(withLocation: Boolean, withProjection: Boolean): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return 0
        var types = ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
        if (withLocation) types = types or ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
        if (withProjection) types = types or ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
        return types
    }

    private fun hasProjection(types: Int): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            (types and ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION) != 0

    /**
     * Cambia lo que se ve sin volver a pasar a primer plano. Si nada cambió
     * (el reloj de Dart refresca cada segundo), no hace nada.
     */
    private fun render() {
        val current = content ?: return
        val lockScreen = lockScreenControls
        if (current == shown && lockScreen == shownLockScreenControls) return
        val manager = NotificationManagerCompat.from(this)
        if (manager.areNotificationsEnabled()) {
            try {
                manager.notify(NOTIFICATION_ID, build())
            } catch (e: SecurityException) {
                Log.w(TAG, "Notifications not allowed", e)
            }
        }
        shown = current
        shownLockScreenControls = lockScreen
        showInPlayer()
    }

    /**
     * Vuelve a publicar la tarjeta aunque no haya cambiado: la que se publicó
     * sin el permiso de notificaciones no se vio (la app lo pide al conceder
     * el permiso).
     */
    private fun repost() {
        shown = null
        shownLockScreenControls = null
        render()
    }

    private fun showInPlayer() {
        val current = content ?: return
        FrecuMediaSession.show(current.title, current.subtitle, current.note, current.art, current.buttons)
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        // Baja: sin sonido ni vibración; los avisos de la frecu ya vibran.
        val channel = NotificationChannel(CHANNEL_ID, channelName, NotificationManager.IMPORTANCE_LOW).apply {
            description = channelDescription
            setShowBadge(false)
        }
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    private fun build(): Notification {
        val current = content ?: RoomContent.empty
        val open = openIntent(current.tapInvites)
        FrecuMediaSession.setActivity(open)
        val visibility = if (lockScreenControls) {
            NotificationCompat.VISIBILITY_PUBLIC
        } else {
            NotificationCompat.VISIBILITY_PRIVATE
        }
        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_frecu)
            .setContentTitle(current.title)
            .setContentText(current.subtitle)
            .setSubText(current.note)
            .setLargeIcon(current.art)
            .setColor(current.accent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setShowWhen(false)
            .setVisibility(visibility)
            .setCategory(NotificationCompat.CATEGORY_TRANSPORT)
            .setContentIntent(open)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
        if (!lockScreenControls) {
            builder.setPublicVersion(buildPublicVersion())
        }
        val intents = buttonIntents(current.buttons)
        current.buttons.forEachIndexed { index, button ->
            builder.addAction(button.icon, button.label, intents[index])
        }
        val style = androidx.media.app.NotificationCompat.MediaStyle()
            .setShowActionsInCompactView(*IntArray(minOf(3, current.buttons.size)) { it })
        FrecuMediaSession.token?.let { style.setMediaSession(it) }
        builder.setStyle(style)
        return builder.build()
    }

    /**
     * Versión pública para pantalla bloqueada cuando `lockScreenControls` es
     * `false`: sin detalles de la frecu ni botones accionables.
     */
    private fun buildPublicVersion(): Notification =
        NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_frecu)
            .setContentTitle(channelName)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setShowWhen(false)
            .setCategory(NotificationCompat.CATEGORY_TRANSPORT)
            .build()

    /** Abre la frecu; con [invite], con la hoja del QR. Se crea una vez. */
    private fun openIntent(invite: Boolean): PendingIntent {
        val slot = if (invite) 1 else 0
        return openIntents[slot] ?: createOpenIntent(invite).also { openIntents[slot] = it }
    }

    private fun createOpenIntent(invite: Boolean): PendingIntent {
        val intent = Intent(this, MainActivity::class.java)
            .setAction(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP,
            )
        if (invite) intent.putExtra(EXTRA_OPEN, "invite")
        return PendingIntent.getActivity(
            this,
            if (invite) 2 else 1,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    /**
     * Los toques de [buttons]. Comparten token por posición (código
     * `100 + índice`) y `FLAG_UPDATE_CURRENT` les cambia el id: se recrean
     * todos solo si cambia algún id.
     */
    private fun buttonIntents(buttons: List<RoomButton>): List<PendingIntent> {
        val ids = buttons.map { it.id }
        if (ids != buttonIds) {
            buttonIntents = ids.mapIndexed { index, id -> buttonIntent(id, index) }
            buttonIds = ids
        }
        return buttonIntents
    }

    private fun buttonIntent(id: String, index: Int): PendingIntent = PendingIntent.getService(
        this,
        100 + index,
        Intent(this, FrecuRoomService::class.java)
            .setAction(ACTION_BUTTON)
            .putExtra(EXTRA_BUTTON, id),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )
}

/**
 * Lo que muestra la frecu, tal como lo manda la app. [art] compara por
 * instancia (`Bitmap` no redefine `equals`): la misma carátula es la misma.
 */
private data class RoomContent(
    val title: String,
    val subtitle: String,
    val note: String?,
    val accent: Int,
    val art: Bitmap?,
    val buttons: List<RoomButton>,
    val tapInvites: Boolean,
) {
    companion object {
        private const val SIGNAL = 0xFFC4E05C.toInt()

        val empty = RoomContent("Frecu", "", null, SIGNAL, null, emptyList(), false)

        private val icons = mapOf(
            "mic" to R.drawable.ic_nt_mic,
            "micOff" to R.drawable.ic_nt_mic_off,
            "stop" to R.drawable.ic_nt_stop,
            "speaker" to R.drawable.ic_nt_speaker,
            "earpiece" to R.drawable.ic_nt_earpiece,
            "headset" to R.drawable.ic_nt_headset,
            "exit" to R.drawable.ic_nt_exit,
            "check" to R.drawable.ic_nt_check,
            "close" to R.drawable.ic_nt_close,
        )

        /** Decodifica la carátula en PNG; lento, fuera del hilo principal. */
        fun decode(bytes: ByteArray): Bitmap? = try {
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
        } catch (e: Exception) {
            Log.w("FrecuRoomService", "Bad artwork", e)
            null
        }

        /** Lee el contenido de la app, con [art] ya decodificada. */
        fun from(map: Map<*, *>?, art: Bitmap?): RoomContent {
            if (map == null) return empty
            val buttons = (map["buttons"] as? List<*>).orEmpty().mapNotNull { raw ->
                val button = raw as? Map<*, *> ?: return@mapNotNull null
                val id = button["id"] as? String ?: return@mapNotNull null
                RoomButton(
                    id = id,
                    label = button["label"] as? String ?: id,
                    icon = icons[button["icon"] as? String] ?: R.drawable.ic_stat_frecu,
                )
            }
            return RoomContent(
                title = map["title"] as? String ?: "Frecu",
                subtitle = map["subtitle"] as? String ?: "",
                note = map["note"] as? String,
                accent = (map["accent"] as? Number)?.toInt() ?: SIGNAL,
                art = art,
                buttons = buttons,
                tapInvites = map["tapInvites"] == true,
            )
        }
    }
}
