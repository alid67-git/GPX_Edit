import 'package:flutter/services.dart';

/// A `.gpx` file handed to the app by Android after the user opened or
/// shared it from another app (file manager, browser, or an app like
/// RideAtlas), via [IncomingGpxChannel].
class IncomingGpxFile {
  final String name;
  final Uint8List bytes;

  const IncomingGpxFile({required this.name, required this.bytes});
}

/// Bridges the native `MainActivity`'s VIEW/SEND intent handling (see
/// `android/.../MainActivity.kt`) to Dart, so a `.gpx` file opened from
/// another app lands in this app's track list instead of requiring the
/// user to pick it again through the file picker.
///
/// On a platform without that native handling (web, or any platform where
/// no plugin ever registers this channel), calling the channel throws
/// [MissingPluginException]; both methods below treat that the same as
/// "no incoming file" rather than letting it crash the app.
class IncomingGpxChannel {
  static const MethodChannel _channel = MethodChannel('com.gpxedit.gpx_edit_app/open_gpx');

  /// Checks whether the app was cold-started by opening/sharing a `.gpx`
  /// file from another app, returning it exactly once (the native side
  /// clears it after handing it over). Returns null if there is none.
  static Future<IncomingGpxFile?> consumeInitialFile() async {
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>('getInitialFile');
      return _fromMap(result);
    } on MissingPluginException {
      return null;
    }
  }

  /// Notifies [onFile] whenever a `.gpx` file is opened/shared from
  /// another app while this app is already running.
  static void listen(void Function(IncomingGpxFile file) onFile) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onGpxReceived') {
        final file = _fromMap(call.arguments as Map<Object?, Object?>?);
        if (file != null) onFile(file);
      }
    });
  }

  static IncomingGpxFile? _fromMap(Map<Object?, Object?>? map) {
    if (map == null) return null;
    final name = map['name'];
    final bytes = map['bytes'];
    if (name is! String || bytes is! Uint8List) return null;
    return IncomingGpxFile(name: name, bytes: bytes);
  }
}
