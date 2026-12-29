package sh.ruddr.app

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.camera2.CameraAccessException
import android.hardware.camera2.CameraManager
import androidx.camera.core.CameraSelector
import androidx.camera.core.CameraState
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.content.ContextCompat
import androidx.lifecycle.LiveData
import androidx.lifecycle.Observer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutionException

/** Reports the rear camera that mobile_scanner binds, without opening another camera. */
class ScanCamera(private val context: Context, messenger: BinaryMessenger) :
    EventChannel.StreamHandler {
    private val stateChannel = EventChannel(messenger, "ruddr/scan_camera_state")
    private val accessChannel = MethodChannel(messenger, "ruddr/scan_camera")
    private var events: EventChannel.EventSink? = null
    private var cameraState: LiveData<CameraState>? = null
    private var busy = false
    private val observer = Observer<CameraState> { state ->
        when {
            state.type == CameraState.Type.OPEN -> {
                busy = false
                events?.success("ready")
            }
            state.error?.code == CameraState.ERROR_CAMERA_IN_USE ||
                state.error?.code == CameraState.ERROR_MAX_CAMERAS_IN_USE -> {
                busy = true
                events?.success("busy")
            }
            state.type == CameraState.Type.CLOSED -> {
                busy = false
                events?.success("waiting")
            }
            !busy -> events?.success("waiting")
        }
    }

    init {
        stateChannel.setStreamHandler(this)
        accessChannel.setMethodCallHandler { call, result ->
            if (call.method == "access") result.success(access()) else result.notImplemented()
        }
    }

    private fun access(): String {
        val manager = context.getSystemService(CameraManager::class.java)
        val missing = try {
            manager.cameraIdList.isEmpty()
        } catch (_: CameraAccessException) {
            false
        }
        return when {
            missing -> "missing"
            ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
                PackageManager.PERMISSION_GRANTED -> "allowed"
            else -> "denied"
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        onCancel(null)
        this.events = events
        if (access() == "missing") return
        val cameraProvider = ProcessCameraProvider.getInstance(context)
        cameraProvider.addListener({
            if (this.events !== events) return@addListener
            val state = try {
                cameraProvider.get().getCameraInfo(CameraSelector.DEFAULT_BACK_CAMERA).cameraState
            } catch (_: ExecutionException) {
                return@addListener
            } catch (_: IllegalArgumentException) {
                return@addListener
            }
            cameraState = state
            state.observeForever(observer)
        }, ContextCompat.getMainExecutor(context))
    }

    override fun onCancel(arguments: Any?) {
        cameraState?.removeObserver(observer)
        cameraState = null
        events = null
        busy = false
    }

    fun close() {
        onCancel(null)
        stateChannel.setStreamHandler(null)
        accessChannel.setMethodCallHandler(null)
    }
}
