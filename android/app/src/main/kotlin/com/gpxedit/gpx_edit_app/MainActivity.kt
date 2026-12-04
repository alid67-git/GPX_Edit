package com.gpxedit.gpx_edit_app

import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Lets the app receive a .gpx file the user opened from another app
 * (file manager, browser download, or "open with"/"share" from an app
 * like RideAtlas) via the VIEW/SEND intent filters declared in
 * AndroidManifest.xml.
 *
 * The incoming file (name + raw bytes) is handed to Dart over
 * [channelName]: [onGpxReceived] is pushed to Dart immediately when the
 * app is already running (`onNewIntent`), while a cold start stashes it in
 * [pendingFile] for Dart to pull once via `getInitialFile` after its first
 * frame is up.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "com.gpxedit.gpx_edit_app/open_gpx"
    private var methodChannel: MethodChannel? = null
    private var pendingFile: Map<String, Any?>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        methodChannel = channel
        channel.setMethodCallHandler { call, result ->
            if (call.method == "getInitialFile") {
                result.success(pendingFile)
                pendingFile = null
            } else {
                result.notImplemented()
            }
        }
        handleIncomingIntent(intent, deliverImmediately = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent, deliverImmediately = true)
    }

    private fun handleIncomingIntent(intent: Intent?, deliverImmediately: Boolean) {
        if (intent == null) return
        val uri: Uri? = when (intent.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND -> intent.getParcelableExtra(Intent.EXTRA_STREAM)
            else -> null
        }
        if (uri == null) return

        // Clear so a later config change / re-delivery doesn't re-import
        // the same file again.
        intent.action = null
        intent.data = null
        intent.removeExtra(Intent.EXTRA_STREAM)

        val file = readGpxUri(uri) ?: return
        if (deliverImmediately) {
            methodChannel?.invokeMethod("onGpxReceived", file)
        } else {
            pendingFile = file
        }
    }

    private fun readGpxUri(uri: Uri): Map<String, Any?>? {
        return try {
            val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() } ?: return null
            val name = queryDisplayName(uri) ?: uri.lastPathSegment ?: "import.gpx"
            mapOf("name" to name, "bytes" to bytes)
        } catch (e: Exception) {
            null
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        if (uri.scheme == "file") return uri.lastPathSegment
        return try {
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (index >= 0 && cursor.moveToFirst()) cursor.getString(index) else null
            }
        } catch (e: Exception) {
            null
        }
    }
}
