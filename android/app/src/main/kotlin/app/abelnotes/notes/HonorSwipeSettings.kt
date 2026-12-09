package app.abelnotes.notes

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Optional, read-only integration with HONOR's page-turning settings.
 * Does not change the global setting or request privileged permissions. */
internal class HonorSwipeSettings(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {
    private val channel = MethodChannel(messenger, "abelnotes/honor_swipe_settings")

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "pageTurningEnabled" -> result.success(pageTurningEnabled())
                "openSettings" -> result.success(openSettings())
                else -> result.notImplemented()
            }
        }
    }

    private fun pageTurningEnabled(): Boolean? = try {
        when (Settings.Global.getString(activity.contentResolver, "air_mouse_turn_page_state")) {
            "1" -> true
            "0" -> false
            else -> null
        }
    } catch (_: SecurityException) {
        null
    } catch (_: IllegalArgumentException) {
        null
    }

    private fun openSettings(): Boolean = try {
        activity.startActivity(Intent().setClassName(
            "com.hihonor.stylus.floatmenu",
            "com.hihonor.stylus.floatmenu.AirMouseActivity",
        ))
        true
    } catch (_: ActivityNotFoundException) {
        false
    } catch (_: SecurityException) {
        false
    }

    fun dispose() { channel.setMethodCallHandler(null) }
}
