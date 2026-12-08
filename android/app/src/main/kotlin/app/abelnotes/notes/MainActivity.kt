package app.abelnotes.notes

import android.content.Context
import android.net.ConnectivityManager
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
