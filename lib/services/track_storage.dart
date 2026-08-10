import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/gpx_point.dart';
import '../models/gpx_track.dart';

/// Persists imported/edited tracks locally (SharedPreferences — backed by
/// simple key/value storage on every platform, including browser
/// localStorage on web) so they survive app restarts and page reloads.
///
/// Very large tracks (tens of thousands of points) can be a few MB once
/// serialized; browsers cap localStorage at a few MB per origin, so an
/// extreme stress-test track set may fail to save on web. [save] swallows
/// that failure rather than crashing the app.
class TrackStorage {
  static const _key = 'gpx_tracks_v1';

  static Future<void> save(List<GpxTrack> tracks) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = tracks.map(_trackToJson).toList();
      await prefs.setString(_key, jsonEncode(jsonList));
    } catch (_) {
      // Best-effort persistence: running out of storage quota shouldn't
      // crash the app, it just means this save didn't stick.
    }
  }

  static Future<List<GpxTrack>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return [];
      final jsonList = jsonDecode(raw) as List<dynamic>;
      return [
        for (final e in jsonList) _trackFromJson(e as Map<String, dynamic>),
      ];
    } catch (_) {
      return [];
    }
  }

  static Map<String, dynamic> _trackToJson(GpxTrack track) => {
    'id': track.id,
    'name': track.name,
    'sourceFileName': track.sourceFileName,
    'points': [
      for (final p in track.points)
        [p.lat, p.lon, p.elevationMeters, p.time?.toIso8601String()],
    ],
  };

  static GpxTrack _trackFromJson(Map<String, dynamic> json) {
    final rawPoints = json['points'] as List<dynamic>;
    return GpxTrack(
      id: json['id'] as String,
      name: json['name'] as String,
      sourceFileName: json['sourceFileName'] as String,
      points: [
        for (final p in rawPoints)
          GpxPoint(
            lat: (p[0] as num).toDouble(),
            lon: (p[1] as num).toDouble(),
            elevationMeters: p[2] == null ? null : (p[2] as num).toDouble(),
            time: p[3] == null ? null : DateTime.parse(p[3] as String),
          ),
      ],
    );
  }
}
