import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Downloads the APK at [url] into the app's cache directory and hands it
/// to the OS package installer, so the update happens through the same
/// native "do you want to install this app?" dialog Android shows for any
/// other installed app — instead of routing through a browser download,
/// which (a) feels like leaving the app and (b) can reuse a stale cached
/// download since every release is served from the same static filename.
Future<void> downloadAndInstallApk(String url) async {
  if (!Platform.isAndroid) {
    throw UnsupportedError('APK indirip kurma yalnızca Android üzerinde desteklenir.');
  }

  final response = await http.get(Uri.parse(url));
  if (response.statusCode != 200) {
    throw Exception('İndirme başarısız (HTTP ${response.statusCode}).');
  }

  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/gpx-editor-update.apk');
  await file.writeAsBytes(response.bodyBytes, flush: true);

  final result = await OpenFilex.open(file.path, type: 'application/vnd.android.package-archive');
  if (result.type != ResultType.done) {
    throw Exception(result.message);
  }
}
