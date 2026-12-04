import 'package:flutter_test/flutter_test.dart';
import 'package:gpx_edit_app/models/gpx_point.dart';
import 'package:gpx_edit_app/models/gpx_track.dart';
import 'package:gpx_edit_app/services/track_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('TrackStorage', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('load returns an empty list when nothing was ever saved', () async {
      expect(await TrackStorage.load(), isEmpty);
    });

    test('save then load round-trips tracks, including id, name and points', () async {
      final track = GpxTrack(
        id: 'fixed-id',
        name: 'Sabah Yürüyüşü',
        sourceFileName: 'walk.gpx',
        points: [
          GpxPoint(
            lat: 41.0082,
            lon: 28.9784,
            elevationMeters: 12.5,
            time: DateTime.parse('2026-01-01T08:00:00Z'),
          ),
          const GpxPoint(lat: 41.009, lon: 28.979),
        ],
      );

      await TrackStorage.save([track]);
      final loaded = await TrackStorage.load();

      expect(loaded, hasLength(1));
      expect(loaded.single.id, 'fixed-id');
      expect(loaded.single.name, 'Sabah Yürüyüşü');
      expect(loaded.single.sourceFileName, 'walk.gpx');
      expect(loaded.single.points, hasLength(2));
      expect(loaded.single.points[0].lat, closeTo(41.0082, 1e-9));
      expect(loaded.single.points[0].lon, closeTo(28.9784, 1e-9));
      expect(loaded.single.points[0].elevationMeters, closeTo(12.5, 1e-9));
      expect(loaded.single.points[0].time, DateTime.parse('2026-01-01T08:00:00Z'));
      expect(loaded.single.points[1].elevationMeters, isNull);
      expect(loaded.single.points[1].time, isNull);
    });

    test('a later save overwrites the previous snapshot', () async {
      final trackA = GpxTrack(id: 'a', name: 'A', sourceFileName: 'a.gpx', points: const [
        GpxPoint(lat: 1, lon: 1),
      ]);
      final trackB = GpxTrack(id: 'b', name: 'B', sourceFileName: 'b.gpx', points: const [
        GpxPoint(lat: 2, lon: 2),
      ]);

      await TrackStorage.save([trackA]);
      await TrackStorage.save([trackA, trackB]);
      final loaded = await TrackStorage.load();

      expect(loaded.map((t) => t.id), ['a', 'b']);
    });
  });
}
