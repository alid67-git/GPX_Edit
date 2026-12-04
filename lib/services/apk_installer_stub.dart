/// Web/other-platform stub — installing an APK only makes sense on Android,
/// and this branch exists purely so the app compiles for web (which has no
/// `dart:io`). The update banner is never shown on web (see [kIsWeb] guard
/// in home_screen.dart), so this is never actually called there.
Future<void> downloadAndInstallApk(String url) async {
  throw UnsupportedError('APK indirip kurma yalnızca Android üzerinde desteklenir.');
}
