import 'dart:async';

import 'package:flutter/services.dart';

/// A GPX file "opened" from outside the app — e.g. tapped in a file
/// manager, downloaded in a browser, or sent via another app's share
/// sheet — resolved to its raw bytes and (when available) its original
/// file name.
class OpenedGpxFile {
  final Uint8List bytes;
  final String? name;

  const OpenedGpxFile({required this.bytes, this.name});
}

/// Bridges the native "open with GPX Editör" / share-into-app handling
/// (see android/.../MainActivity.kt) into Dart.
///
/// Android decides which app opens a tapped GPX file by matching the
/// file's intent against each installed app's intent-filters. Once this
/// app declares one (see AndroidManifest.xml), the system can offer — or
/// hand the file straight to — this app instead of always defaulting to
/// another GPX-capable app (e.g. RideAtlas).
class FileIntentService {
  FileIntentService._();

  static const MethodChannel _channel = MethodChannel('com.gpxedit.gpx_edit_app/open_file');

  static final StreamController<OpenedGpxFile> _controller = StreamController<OpenedGpxFile>.broadcast();

  static bool _listening = false;

  /// Fires for every GPX file opened/shared into the app while it is
  /// already running (the single-top activity receives `onNewIntent`
  /// instead of a fresh launch, so there's no new "initial" file).
  static Stream<OpenedGpxFile> get onFileOpened {
    _ensureListening();
    return _controller.stream;
  }

  static void _ensureListening() {
    if (_listening) return;
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onNewUri') {
        final file = await _readUri(call.arguments as String?);
        if (file != null) _controller.add(file);
      }
    });
  }

  /// Returns the file the app was launched to open (e.g. via "Open with"
  /// from a file manager or browser download), or null on a normal
  /// launch. Only meaningful once per process: the native side clears the
  /// pending URI after the first read.
  static Future<OpenedGpxFile?> consumeInitialFile() async {
    _ensureListening();
    try {
      final uri = await _channel.invokeMethod<String>('consumeInitialUri');
      return await _readUri(uri);
    } on MissingPluginException {
      // Not running on a platform that implements this channel (e.g. web).
      return null;
    }
  }

  static Future<OpenedGpxFile?> _readUri(String? uri) async {
    if (uri == null) return null;
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>('readUriBytes', {'uri': uri});
      final bytes = result?['bytes'] as Uint8List?;
      if (bytes == null) return null;
      return OpenedGpxFile(bytes: bytes, name: result?['name'] as String?);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
