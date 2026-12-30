package sh.ruddr.app

import android.content.ComponentCallbacks
import android.content.Context
import android.content.res.Configuration
import android.database.ContentObserver
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.text.format.DateFormat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Whether the phone writes the time of day as 14:31, or 2:31 PM, its 24-hour
 * format under Date & time, which Flutter's engine reads again only as the
 * phone turns or its theme changes (`lib/src/shell/system_hours.dart`). On
 * [CHANNEL], `twentyFour` answers it, and tells the app as you change it, or
 * the phone's language, which says it where you chose none.
 */
class SystemHours(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, CHANNEL)

    private val changes = object : ContentObserver(Handler(Looper.getMainLooper())) {
        override fun onChange(selfChange: Boolean) = tell()
    }

    /** A new language restarts nothing here: the activity takes it itself. */
    private val language = object : ComponentCallbacks {
        override fun onConfigurationChanged(newConfig: Configuration) = tell()

        @Deprecated("Android's own, which nothing here needs")
        override fun onLowMemory() = Unit
    }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "twentyFour" -> result.success(twentyFour())
                else -> result.notImplemented()
            }
        }
        context.contentResolver.registerContentObserver(
            Settings.System.getUriFor(Settings.System.TIME_12_24),
            false,
            changes,
        )
        context.registerComponentCallbacks(language)
    }

    private fun tell() = channel.invokeMethod("twentyFour", twentyFour())

    /** With none set, by the phone's language, as Android's own clock. */
    private fun twentyFour() = DateFormat.is24HourFormat(context)

    fun close() {
        context.contentResolver.unregisterContentObserver(changes)
        context.unregisterComponentCallbacks(language)
        channel.setMethodCallHandler(null)
    }

    private companion object {
        const val CHANNEL = "ruddr/hours"
    }
}
