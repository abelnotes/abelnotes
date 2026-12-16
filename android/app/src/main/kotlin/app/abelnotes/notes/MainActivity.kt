package app.abelnotes.notes

import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.os.Build
import android.os.PowerManager
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

open class MainActivity : FlutterActivity() {
    private var pencilBridge: OplusPencilBridge? = null
    private var penKeys: PenKeyBridge? = null
    private var honorSwipeSettings: HonorSwipeSettings? = null
    private var windows: AppWindowsChannel? = null

    override fun onResume() { super.onResume(); pencilBridge?.onResume() }
    override fun onPause() { pencilBridge?.onPause(); super.onPause() }
    override fun dispatchKeyEvent(event: KeyEvent): Boolean =
        penKeys?.onKeyEvent(event) == true || super.dispatchKeyEvent(event)
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        pencilBridge?.dispose()
        pencilBridge = null
        penKeys?.dispose()
        penKeys = null
        honorSwipeSettings?.dispose()
        honorSwipeSettings = null
        windows?.dispose()
        windows = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pencilBridge = OplusPencilBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        penKeys = PenKeyBridge(flutterEngine.dartExecutor.binaryMessenger)
        honorSwipeSettings = HonorSwipeSettings(this, flutterEngine.dartExecutor.binaryMessenger)
        windows = AppWindowsChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        // Raw Build fields; the e-ink vendor list lives in lib/features/eink.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "abelnotes/device_info")
            .setMethodCallHandler { call, result ->
                if (call.method != "build") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                result.success(mapOf(
                    "manufacturer" to Build.MANUFACTURER,
                    "brand" to Build.BRAND,
                    "model" to Build.MODEL,
                ))
            }
        // SignInService exists in FOSS builds only (src/foss), hence by name.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "abelnotes/sign_in")
            .setMethodCallHandler { call, result ->
                val service = Intent().setClassName(this, "app.abelnotes.notes.SignInService")
                try {
                    when (call.method) {
                        "start" -> if (Build.VERSION.SDK_INT >= 26) startForegroundService(service)
                            else startService(service)
                        "stop" -> stopService(service)
                        else -> return@setMethodCallHandler result.notImplemented()
                    }
                    result.success(null)
                } catch (e: RuntimeException) {
                    result.error("sign_in", e.message, null)
                }
            }
        // Lets the canvas slow its idle polling on metered data or battery saver.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "abelnotes/sync_thrift")
            .setMethodCallHandler { call, result ->
                if (call.method != "state") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
                val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                result.success(mapOf(
                    "metered" to (cm?.isActiveNetworkMetered ?: false),
                    "lowPower" to (pm?.isPowerSaveMode ?: false),
                ))
            }
    }
}

/** Extra app windows. Same as [MainActivity] without single-top, which
 * handed every new-window launch back to the window already on top. */
class WindowActivity : MainActivity()
