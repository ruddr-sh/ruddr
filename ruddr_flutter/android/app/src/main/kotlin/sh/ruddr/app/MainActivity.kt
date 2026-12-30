package sh.ruddr.app

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.ClipboardManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * The app's one activity, with the channel through which Pair with your PC
 * asks Android 17 to reach devices on the Wi-Fi (A315): ACCESS_LOCAL_NETWORK,
 * on API 37 and later, while it isn't allowed. Each ask answers whether it's
 * allowed. Its other channel answers the phone's model, which Pair a phone
 * lists it by on the PC (S574); whether Android asks you again for the
 * permission to notify, which you refused once; and opens Ruddr's page in the
 * phone's settings (A599). A third answers whether you copied a picture, for a
 * box's menu to offer Paste (A644). And the channels that tell the app each
 * change of the phone's network (A435, [NetworkChanges]) and of how it writes
 * the time of day (A676, [SystemHours]).
 */
class MainActivity : FlutterActivity() {
    /** The ask Android is answering now, one at a time. */
    private var asking: MethodChannel.Result? = null

    private var network: NetworkChanges? = null
    private var scanCamera: ScanCamera? = null
    private var hours: SystemHours? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        scanCamera = ScanCamera(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        hours = SystemHours(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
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
                    "asksToNotifyAgain" -> result.success(asksToNotifyAgain())
                    "openSettings" -> result.success(openSettings())
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CLIPBOARD)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "holdsPicture" -> result.success(holdsPicture())
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Whether what you copied is a picture, by the kind it comes under:
     * Android tells you of an app that reads the clipboard, and this reads
     * nothing of it.
     */
    private fun holdsPicture() =
        getSystemService(ClipboardManager::class.java)
            .primaryClipDescription?.hasMimeType("image/*") == true

    /**
     * Whether Android asks you for the permission to notify a second time:
     * once you refused it, or turned it off since, and never after two
     * refusals. Before 13 there's none to ask for.
     */
    private fun asksToNotifyAgain() =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS)

    /** Opens Ruddr's page in the phone's settings, which holds its permissions: whether it could. */
    private fun openSettings() = try {
        startActivity(
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", packageName, null),
            ),
        )
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        network?.onCancel(null)
        network = null
        scanCamera?.close()
        scanCamera = null
        hours?.close()
        hours = null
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
        const val CLIPBOARD = "ruddr/clipboard"
        const val LOCAL_NETWORK = "android.permission.ACCESS_LOCAL_NETWORK"

        /** Android 17's API level, from which it asks. */
        const val LOCAL_NETWORK_FROM = 37

        /** The ask's request code, apart from the plugins' own. */
        const val ASK = 8744
    }
}
