package sh.ruddr.app

import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * The app's one activity, with the channel through which Pair with your PC
 * asks Android 17 to reach devices on the Wi-Fi (A315): ACCESS_LOCAL_NETWORK,
 * on API 37 and later, while it isn't allowed. Each ask answers whether it's
 * allowed. Its other channel answers the phone's model, which Pair a phone
 * lists it by on the PC (S574). And the channel that tells the app each
 * change of the phone's network (A435, [NetworkChanges]).
 */
class MainActivity : FlutterActivity() {
    /** The ask Android is answering now, one at a time. */
    private var asking: MethodChannel.Result? = null

    private var network: NetworkChanges? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val network = NetworkChanges(applicationContext)
        this.network = network
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, NetworkChanges.CHANNEL)
            .setStreamHandler(network)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when {
                    call.method != "ask" -> result.notImplemented()
                    Build.VERSION.SDK_INT < LOCAL_NETWORK_FROM ||
                        checkSelfPermission(LOCAL_NETWORK) ==
                        PackageManager.PERMISSION_GRANTED -> result.success(true)
                    asking != null -> result.success(false)
                    else -> {
                        asking = result
                        requestPermissions(arrayOf(LOCAL_NETWORK), ASK)
                    }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PHONE)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "model" -> result.success(Build.MODEL)
                    else -> result.notImplemented()
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        network?.onCancel(null)
        network = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != ASK) return
        asking?.success(
            grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED,
        )
        asking = null
    }

    private companion object {
        const val CHANNEL = "ruddr/local_network"
        const val PHONE = "ruddr/phone"
        const val LOCAL_NETWORK = "android.permission.ACCESS_LOCAL_NETWORK"

        /** Android 17's API level, from which it asks. */
        const val LOCAL_NETWORK_FROM = 37

        /** The ask's request code, apart from the plugins' own. */
        const val ASK = 8744
    }
}
