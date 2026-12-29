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
 * comes under it in mobile data's place; and each time the same one is back
 * (A566), as mobile data whose signal went in a lift, or a Wi-Fi whose
 * router lost the internet. Android says more of a network than that, as
 * each change of its signal or its speed, many a minute on mobile data, and
 * none of it is told. That the phone has no network at all is ([NONE];
 * L673): as the app starts to listen, or as its last one went.
 */
class NetworkChanges(context: Context) : EventChannel.StreamHandler {
    private val networks = context.getSystemService(ConnectivityManager::class.java)
    private val main = Handler(Looper.getMainLooper())
    private var hearing: ConnectivityManager.NetworkCallback? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        onCancel(null)
        // Where the phone stands as the app listens is no change.
        val first = networks.activeNetwork
        var at = first?.let { Stand(it, networks.getNetworkCapabilities(it)) }
        val hears = object : ConnectivityManager.NetworkCallback() {
            override fun onCapabilitiesChanged(
                network: Network,
                capabilities: NetworkCapabilities,
            ) {
                val was = at
                val now = Stand(network, capabilities)
                at = now
                if (was != null && !now.isNewSince(was)) return
                main.post { if (hearing === this) events.success(null) }
            }

            override fun onLost(network: Network) {
                at = null
                main.post { if (hearing === this) events.success(NONE) }
            }
        }
        hearing = hears
        if (first == null) events.success(NONE)
        networks.registerDefaultNetworkCallback(hears)
    }

    override fun onCancel(arguments: Any?) {
        hearing?.let(networks::unregisterNetworkCallback)
        hearing = null
    }

    /** How a network stands: what it goes over, a VPN's own network under it included, and whether it carries. */
    private class Stand(private val network: Network, capabilities: NetworkCapabilities?) {
        private val over = TRANSPORTS.filter { capabilities?.hasTransport(it) == true }
        private val carries = CARRIES.filter { capabilities?.hasCapability(it) == true }

        /** Whether it's another network than [was], goes over another, or carries where it didn't. */
        fun isNewSince(was: Stand) =
            network != was.network || over != was.over || !was.carries.containsAll(carries)
    }

    companion object {
        const val CHANNEL = "ruddr/network"

        /** What it tells of a phone with no network; each change tells null. */
        private const val NONE = "none"

        private val TRANSPORTS = listOf(
            NetworkCapabilities.TRANSPORT_WIFI,
            NetworkCapabilities.TRANSPORT_CELLULAR,
            NetworkCapabilities.TRANSPORT_ETHERNET,
            NetworkCapabilities.TRANSPORT_VPN,
        )

        /** What Android says of a network that has its signal, and of one that reaches the internet. */
        private val CARRIES = listOf(
            NetworkCapabilities.NET_CAPABILITY_NOT_SUSPENDED,
            NetworkCapabilities.NET_CAPABILITY_VALIDATED,
        )
    }
}
