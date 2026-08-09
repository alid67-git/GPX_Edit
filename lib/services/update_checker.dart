import 'dart:convert';

import 'package:http/http.dart' as http;

/// Info about the latest published release, parsed from the GitHub API.
class ReleaseInfo {
  final String version;
  final String releaseUrl;
  final String? apkDownloadUrl;

  const ReleaseInfo({
    required this.version,
    required this.releaseUrl,
    this.apkDownloadUrl,
  });
}

/// Checks GitHub Releases for a newer app version than the one installed.
///
/// The CI workflow (`.github/workflows/build-and-release.yml`) writes the
/// app's version into the "latest" release body as a `Sürüm: X.Y.Z` line,
/// which is what [fetchLatestRelease] parses back out.
class UpdateChecker {
  static const _releaseApiUrl =
      'https://api.github.com/repos/alid67-git/GPX_Edit/releases/latest';
  static final _versionPattern = RegExp(r'S[uü]r[uü]m:\s*v?(\d+\.\d+\.\d+)');

  static Future<ReleaseInfo?> fetchLatestRelease() async {
    try {
      final response = await http
          .get(Uri.parse(_releaseApiUrl), headers: const {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final body = json['body'] as String? ?? '';
      final version = _versionPattern.firstMatch(body)?.group(1);
      if (version == null) return null;

      String? apkUrl;
      for (final asset in (json['assets'] as List<dynamic>? ?? const [])) {
        if (asset is Map && asset['name'] == 'app-release.apk') {
          apkUrl = asset['browser_download_url'] as String?;
        }
      }

      return ReleaseInfo(
        version: version,
        releaseUrl: json['html_url'] as String? ??
            'https://github.com/alid67-git/GPX_Edit/releases/latest',
        apkDownloadUrl: apkUrl,
      );
    } catch (_) {
      // Best-effort: no network, rate limited, unparsable response, etc. —
      // just means we don't offer an update this time.
      return null;
    }
  }

  /// True if [remote] is a strictly newer `major.minor.patch` version than
  /// [local] (a `PackageInfo.version` string; any `+build` suffix is
  /// ignored).
  static bool isNewer(String local, String remote) {
    final l = _parseVersion(local);
    final r = _parseVersion(remote);
    for (var i = 0; i < 3; i++) {
      if (r[i] != l[i]) return r[i] > l[i];
    }
    return false;
  }

  static List<int> _parseVersion(String version) {
    final parts = version.split('+').first.split('.');
    return List.generate(3, (i) => i < parts.length ? int.tryParse(parts[i]) ?? 0 : 0);
  }
}
