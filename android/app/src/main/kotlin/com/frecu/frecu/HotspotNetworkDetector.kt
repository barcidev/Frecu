package com.frecu.frecu

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.ConnectivityManager
import android.os.Handler
import android.os.HandlerThread
import android.util.Log
import androidx.core.content.ContextCompat
import java.net.Inet4Address
import java.net.Inet6Address
import java.net.InetAddress
import java.net.NetworkInterface
import org.webrtc.NetworkChangeDetector
import org.webrtc.NetworkChangeDetector.ConnectionType
import org.webrtc.NetworkChangeDetector.NetworkInformation
import org.webrtc.NetworkMonitor
import org.webrtc.NetworkMonitorAutoDetect

/**
 * Detector de redes de WebRTC que, además de las redes de Android, cuenta la
 * zona Wi-Fi de este teléfono.
 *
 * WebRTC solo junta candidatos ICE en las redes que conoce ConnectivityManager
 * y ata cada socket a una de ellas. La interfaz de la zona Wi-Fi propia
 * (`swlan0`, `ap0`, `wlan1`…) no es una red de Android, así que quien comparte
 * su zona Wi-Fi no tenía ninguna ruta de voz hacia quienes se conectan a ella:
 * la señalización llegaba («hablando») y el audio no.
 *
 * Desde Android 15 la zona Wi-Fi es una red local de Android, pero sin
 * internet, y el detector de WebRTC solo pide redes con internet. Este
 * detector suma cada interfaz de zona Wi-Fi que WebRTC no ve: con el
 * identificador de su red si la tiene (WebRTC ata los sockets a ella) o, si no,
 * con la red sin especificar (0), con la que WebRTC no los ata y salen directo
 * por la interfaz. Las demás redes siguen igual. La zona Wi-Fi se vuelve a
 * mirar cuando Android avisa que cambió (zona Wi-Fi, anclaje o sus redes), por
 * si se enciende o se apaga con la frecu abierta, y como respaldo cada
 * [RESCAN_MS].
 *
 * Esas miradas (recorrer las interfaces y preguntar a ConnectivityManager)
 * van en un hilo propio, no en el principal, para no costarle frames a la
 * interfaz. WebRTC acepta los avisos desde cualquier hilo: los pasa a su hilo
 * de red, y los de Android ya le llegan desde el hilo de ConnectivityManager.
 */
internal class HotspotNetworkDetector(
    private val observer: NetworkChangeDetector.Observer,
    private val context: Context,
) : NetworkChangeDetector {
    // Antes de [inner]: sus avisos pueden llegar mientras se construye.
    private val thread = HandlerThread(THREAD_NAME).apply { start() }
    private val handler = Handler(thread.looper)

    /** Miradas tras un aviso: la interfaz tarda un poco en tener su IPv4. */
    private val soon = Runnable { if (!destroyed) refresh() }
    private val later = Runnable { if (!destroyed) refresh() }

    private val inner = try {
        NetworkMonitorAutoDetect(ForwardingObserver(), context)
    } catch (error: Throwable) {
        thread.quit()
        throw error
    }

    @Volatile
    private var hotspot: List<NetworkInformation> = scan()

    @Volatile
    private var destroyed = false

    private val rescan = object : Runnable {
        override fun run() {
            if (destroyed) return
            refresh()
            handler.postDelayed(this, RESCAN_MS)
        }
    }

    /** Avisos de Android de la zona Wi-Fi y del anclaje. */
    private val changes = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) = changed()
    }

    private val listening: Boolean = try {
        // Exportado: los manda el sistema; uno falso solo hace mirar de nuevo.
        ContextCompat.registerReceiver(
            context,
            changes,
            IntentFilter().apply {
                addAction(WIFI_AP_STATE_CHANGED)
                addAction(TETHER_STATE_CHANGED)
            },
            ContextCompat.RECEIVER_EXPORTED,
        )
        true
    } catch (error: Exception) {
        Log.w(TAG, "Could not listen for hotspot changes", error)
        false
    }

    init {
        handler.postDelayed(rescan, RESCAN_MS)
    }

    /** Algo cambió en la red: mira la zona Wi-Fi en un momento y otra vez después. */
    private fun changed() {
        if (destroyed) return
        handler.removeCallbacks(soon)
        handler.removeCallbacks(later)
        handler.postDelayed(soon, SOON_MS)
        handler.postDelayed(later, LATER_MS)
    }

    override fun getCurrentConnectionType(): ConnectionType {
        val type = inner.currentConnectionType
        // Solo con la zona Wi-Fi (sin datos ni Wi-Fi) igual hay red local.
        return if (type == ConnectionType.CONNECTION_NONE && hotspot.isNotEmpty()) {
            ConnectionType.CONNECTION_WIFI
        } else {
            type
        }
    }

    override fun supportNetworkCallback(): Boolean = inner.supportNetworkCallback()

    override fun getActiveNetworkList(): List<NetworkInformation>? {
        val networks = inner.activeNetworkList ?: return null
        return networks + hotspot
    }

    override fun destroy() {
        destroyed = true
        handler.removeCallbacks(rescan)
        handler.removeCallbacks(soon)
        handler.removeCallbacks(later)
        if (listening) {
            try {
                context.unregisterReceiver(changes)
            } catch (error: Exception) {
                Log.w(TAG, "Could not stop listening for hotspot changes", error)
            }
        }
        inner.destroy()
        thread.quitSafely()
    }

    /** Vuelve a mirar las interfaces y avisa a WebRTC si la zona Wi-Fi cambió. */
    @Synchronized
    private fun refresh() {
        val current = scan()
        if (destroyed) return
        if (current.map(::signature) == hotspot.map(::signature)) return
        hotspot.map { it.handle }.distinct().forEach(observer::onNetworkDisconnect)
        hotspot = current
        current.forEach(observer::onNetworkConnect)
    }

    /**
     * Interfaces de la zona Wi-Fi propia que WebRTC no ve: encendidas y con
     * IPv4, con el identificador de su red de Android si la tienen.
     */
    private fun scan(): List<NetworkInformation> = try {
        val seen = inner.activeNetworkList.orEmpty().map { it.name }.toSet()
        val handles = androidNetworkHandles()
        NetworkInterface.getNetworkInterfaces()?.toList().orEmpty()
            .filter { it.isUp && !it.isLoopback && it.name !in seen }
            .filter { HOTSPOT_INTERFACE.matches(it.name) }
            .mapNotNull { iface ->
                val addresses = iface.inetAddresses.toList().filter(::isUsable)
                if (addresses.none { it is Inet4Address }) return@mapNotNull null
                NetworkInformation(
                    iface.name,
                    ConnectionType.CONNECTION_WIFI,
                    ConnectionType.CONNECTION_NONE,
                    handles[iface.name] ?: UNSPECIFIED_HANDLE,
                    addresses.map { NetworkChangeDetector.IPAddress(it.address) }.toTypedArray(),
                    NetworkChangeDetector.NetworkSlice.NO_SLICE,
                )
            }
    } catch (error: Exception) {
        Log.w(TAG, "Could not look for the hotspot interface", error)
        emptyList()
    }

    /** Identificador de la red de Android de cada interfaz que la tiene. */
    @Suppress("DEPRECATION")
    private fun androidNetworkHandles(): Map<String, Long> {
        val connectivity = context.getSystemService(ConnectivityManager::class.java)
            ?: return emptyMap()
        return connectivity.allNetworks
            .mapNotNull { network ->
                connectivity.getLinkProperties(network)?.interfaceName
                    ?.let { name -> name to network.networkHandle }
            }
            .toMap()
    }

    private fun isUsable(address: InetAddress): Boolean = when (address) {
        is Inet4Address -> !address.isLoopbackAddress && !address.isLinkLocalAddress
        is Inet6Address -> !address.isLoopbackAddress && !address.isLinkLocalAddress
        else -> false
    }

    private fun signature(network: NetworkInformation): String =
        "${network.name}#${network.handle}:" +
            network.ipAddresses.joinToString { it.address.contentToString() }

    /** Pasa a WebRTC lo que detecta Android, con la clave de pruebas de campo de siempre. */
    private inner class ForwardingObserver : NetworkChangeDetector.Observer() {
        override fun onConnectionTypeChanged(newConnectionType: ConnectionType) =
            observer.onConnectionTypeChanged(newConnectionType)

        override fun onNetworkConnect(networkInfo: NetworkInformation) {
            observer.onNetworkConnect(networkInfo)
            changed()
        }

        override fun onNetworkDisconnect(networkHandle: Long) {
            observer.onNetworkDisconnect(networkHandle)
            changed()
        }

        override fun onNetworkPreference(types: List<ConnectionType>, preference: Int) =
            observer.onNetworkPreference(types, preference)

        override fun getFieldTrialsString(): String = observer.fieldTrialsString
    }

    companion object {
        private const val TAG = "Frecu"

        /** Hilo de las miradas a la zona Wi-Fi. */
        private const val THREAD_NAME = "FrecuHotspotScan"

        /** Red sin especificar: WebRTC no ata los sockets de esta interfaz. */
        const val UNSPECIFIED_HANDLE = 0L

        /** Repaso de respaldo, por si algún aviso no llega. */
        private const val RESCAN_MS = 30_000L

        /** Miradas tras un aviso de cambio. */
        private const val SOON_MS = 500L
        private const val LATER_MS = 3_000L

        /** Difusiones del sistema (constantes ocultas de `WifiManager` y `ConnectivityManager`). */
        private const val WIFI_AP_STATE_CHANGED = "android.net.wifi.WIFI_AP_STATE_CHANGED"
        private const val TETHER_STATE_CHANGED = "android.net.conn.TETHER_STATE_CHANGED"

        /** Nombres de interfaces de zona Wi-Fi y anclaje (como `tetherable*Regexs`). */
        private val HOTSPOT_INTERFACE =
            Regex("^(wlan|softap|swlan|ap|ap_br_wlan|ap_br_softap|ap_br_swlan|rndis|ncm|usb|bt-pan)\\d*$")

        private var installed = false

        /**
         * Instala el detector para todo el proceso. Va antes de la primera
         * conexión de WebRTC (después WebRTC ya no deja cambiarlo); si algo
         * falla, WebRTC sigue con su detector de siempre.
         */
        @Synchronized
        fun install() {
            if (installed) return
            try {
                NetworkMonitor.getInstance().setNetworkChangeDetectorFactory { observer, context ->
                    try {
                        HotspotNetworkDetector(observer, context)
                    } catch (error: Throwable) {
                        Log.w(TAG, "Falling back to the default WebRTC network detector", error)
                        NetworkMonitorAutoDetect(observer, context)
                    }
                }
                installed = true
            } catch (error: Throwable) {
                Log.w(TAG, "Could not install the hotspot-aware WebRTC network detector", error)
            }
        }
    }
}
