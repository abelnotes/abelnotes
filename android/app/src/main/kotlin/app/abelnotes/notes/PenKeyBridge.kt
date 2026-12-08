package app.abelnotes.notes

import android.view.InputDevice
import android.view.KeyEvent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** A pen whose gestures arrive as key presses: scan code to gesture name
 * (PenGesture in pen_key_channel.dart). */
internal class PenKeys(
    val name: String,
    val vendorId: Int,
    val productId: Int,
    val gestures: Map<Int, String>,
)

/** Adding a pen is one entry here. Codes must come from the real pen. */
private val KNOWN_PENS = listOf(
    // Codes reported in issue #57. The swipes are the arrow keys' codes.
    PenKeys(
        "HONOR Magic-Pencil 3", 0x09C6, 0x2502,
        mapOf(240 to "doubleTap", 103 to "swipeUp", 108 to "swipeDown"),
    ),
)

/** Hands a known pen's gesture keys to the open editor. Matched by device,
 * so the same keys on a keyboard keep their meaning. */
internal class PenKeyBridge(messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "abelnotes/pen_keys")
    private var interested = false

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "attach" -> { interested = true; result.success(null) }
                "detach" -> { interested = false; result.success(null) }
                "connectedPen" -> result.success(connectedPen()?.let(::describe))
                else -> result.notImplemented()
            }
        }
    }

    /** True when [event] is a pen gesture and must go no further. */
    fun onKeyEvent(event: KeyEvent): Boolean {
        if (!interested) return false
        val pen = event.device?.let(::penOf) ?: return false
        val gesture = pen.gestures[event.scanCode] ?: return false
        if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
            channel.invokeMethod("gesture", describe(pen) + ("gesture" to gesture))
        }
        return true
    }

    fun dispose() { interested = false; channel.setMethodCallHandler(null) }

    private fun penOf(device: InputDevice) = KNOWN_PENS.firstOrNull {
        it.vendorId == device.vendorId && it.productId == device.productId
    }

    private fun connectedPen() = InputDevice.getDeviceIds()
        .asSequence().mapNotNull(InputDevice::getDevice).mapNotNull(::penOf).firstOrNull()

    private fun describe(pen: PenKeys): Map<String, Any> =
        mapOf("name" to pen.name, "gestures" to pen.gestures.values.toList())
}
