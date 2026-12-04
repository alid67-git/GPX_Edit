package com.gpxedit.gpx_edit_app

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// Bridges Android's "open with" / "share" intents for .gpx files into the
/// Flutter side (see lib/services/file_intent_service.dart), so the app can
/// register itself as a GPX file handler (see AndroidManifest.xml) and
/// actually do something useful when the OS hands it a file — instead of
/// always deferring to whatever other GPX app (e.g. RideAtlas) is installed.
class MainActivity : FlutterActivity() {
    private val channelName = "com.gpxedit.gpx_edit_app/open_file"
    private var methodChannel: MethodChannel? = null

    // The URI the activity was *launched* with, consumed exactly once by
    // Dart on startup. A later VIEW/SEND intent while the app is already
    // running arrives via onNewIntent instead (launchMode="singleTop").
    private var pendingInitialUri: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingInitialUri = extractUriFromIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "consumeInitialUri" -> {
                    result.success(pendingInitialUri)
                    pendingInitialUri = null
                }
                "readUriBytes" -> {
                    val uriString = call.argument<String>("uri")
                    if (uriString == null) {
                        result.error("BAD_ARGS", "Missing uri", null)
                    } else {
                        readUriBytes(uriString, result)
                    }
                }
                else -> result.notImplemented()
            }
        }
        methodChannel = channel
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val uri = extractUriFromIntent(intent)
        if (uri != null) {
            methodChannel?.invokeMethod("onNewUri", uri)
        }
    }

    override fun onDestroy() {
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        super.onDestroy()
    }

    /** Pulls the opened/shared file's URI out of a VIEW or SEND intent. */
    private fun extractUriFromIntent(intent: Intent?): String? {
        if (intent == null) return null
        val uri: Uri? = when (intent.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND -> {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
            }
            else -> null
        }
        return uri?.toString()
    }

    private fun readUriBytes(uriString: String, result: MethodChannel.Result) {
        try {
            val uri = Uri.parse(uriString)
            val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
            if (bytes == null) {
                result.success(null)
                return
            }
            result.success(mapOf("bytes" to bytes, "name" to queryDisplayName(uri)))
        } catch (e: Exception) {
            result.error("READ_FAILED", e.message, null)
        }
    }

    /** Resolves the original file name (e.g. "route.gpx") for a content:// URI. */
    private fun queryDisplayName(uri: Uri): String? {
        if (uri.scheme == "content") {
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (nameIndex >= 0 && cursor.moveToFirst()) {
                    return cursor.getString(nameIndex)
                }
            }
        }
        return uri.lastPathSegment
    }
}
