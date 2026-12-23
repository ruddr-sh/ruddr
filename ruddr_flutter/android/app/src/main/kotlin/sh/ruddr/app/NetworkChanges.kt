package sh.ruddr.app

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * Tells the app, while it listens, each time the network its connections go
 * by changes (A435): another becomes the phone's, or the same one goes over
 * another, as a tailnet's VPN stays the phone's network while the Wi-Fi
 * comes under it in mobile data's place. Android says more of a network than
 * that, as each change of its signal or its speed, many a minute on mobile
 * data, and none of it is told.
 */
class NetworkChanges(context: Context) : EventChannel.StreamHandler {
    private val networks = context.getSystemService(ConnectivityManager::class.java)
    private val main = Handler(Looper.getMainLooper())
    private var hearing: ConnectivityManager.NetworkCallback? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        onCancel(null)
        // Where the phone stands as the app listens is no change.
        val first = networks.activeNetwork
        var at = first?.let { it to over(networks.getNetworkCapabilities(it)) }
        val hears = object : ConnectivityManager.NetworkCallback() {
            override fun onCapabilitiesChanged(
                network: Network,
                capabilities: NetworkCapabilities,
            ) {
                val now = network to over(capabilities)
                if (now == at) return
                at = now
                main.post { if (hearing === this) events.success(null) }
            }

            override fun onLost(network: Network) {
                at = null
            }
        }
        hearing = hears
        networks.registerDefaultNetworkCallback(hears)
    }

    override fun onCancel(arguments: Any?) {
        hearing?.let(networks::unregisterNetworkCallback)
        hearing = null
    }

    /** What a network with [capabilities] goes over, a VPN's own network under it included. */
    private fun over(capabilities: NetworkCapabilities?): List<Int> =
        TRANSPORTS.filter { capabilities?.hasTransport(it) == true }

    companion object {
        const val CHANNEL = "ruddr/network"

        private val TRANSPORTS = listOf(
            NetworkCapabilities.TRANSPORT_WIFI,
            NetworkCapabilities.TRANSPORT_CELLULAR,
            NetworkCapabilities.TRANSPORT_ETHERNET,
            NetworkCapabilities.TRANSPORT_VPN,
        )
    }
}
