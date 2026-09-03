/// Web/other-platform stub — installing an APK only makes sense on Android,
/// and this branch exists purely so the app compiles for web (which has no
/// `dart:io`). Web updates use `web/update.js` (service worker + bottom
/// banner); the APK banner is gated with [kIsWeb] in home_screen.dart.
Future<void> downloadAndInstallApk(String url) async {
  throw UnsupportedError('APK indirip kurma yalnızca Android üzerinde desteklenir.');
}
