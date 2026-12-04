package io.github.dio77799.subraya

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Saves exports through the system "Save as" screen (ACTION_CREATE_DOCUMENT),
 * so the app needs no storage permission and the user picks the place.
 */
class MainActivity : FlutterActivity() {
    private var pendingResult: MethodChannel.Result? = null
    private var pendingBytes: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method != "save") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pendingResult != null) {
                    result.error("busy", "Another save is open", null)
                    return@setMethodCallHandler
                }
                val name = call.argument<String>("name") ?: "subraya.txt"
                val mime = call.argument<String>("mime") ?: "text/plain"
                pendingBytes = call.argument<ByteArray>("bytes")
                pendingResult = result
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = mime
                    putExtra(Intent.EXTRA_TITLE, name)
                }
                try {
                    @Suppress("DEPRECATION")
                    startActivityForResult(intent, SAVE_REQUEST)
                } catch (e: Exception) {
                    pendingResult = null
                    pendingBytes = null
                    result.error("open", e.message, null)
                }
            }
    }

    @Deprecated("Uses the FlutterActivity callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != SAVE_REQUEST) return
        val result = pendingResult ?: return
        val bytes = pendingBytes
        pendingResult = null
        pendingBytes = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null || bytes == null) {
            result.success(null)
            return
        }
        Thread {
            try {
                write(uri, bytes)
                runOnUiThread { result.success("saved") }
            } catch (e: Throwable) {
                runOnUiThread { result.error("write", e.message, null) }
            }
        }.start()
    }

    private fun write(uri: android.net.Uri, bytes: ByteArray) {
        // "wt" truncates an existing file; some providers only accept "w".
        val stream = try {
            contentResolver.openOutputStream(uri, "wt")
        } catch (e: Exception) {
            contentResolver.openOutputStream(uri, "w")
        }
        stream?.use { it.write(bytes) }
            ?: throw IllegalStateException("Could not open the file")
    }

    companion object {
        private const val CHANNEL = "subraya/save"
        private const val SAVE_REQUEST = 4721
    }
}
