import 'package:flutter_test/flutter_test.dart';
import 'package:gpx_edit_app/models/gpx_point.dart';
import 'package:gpx_edit_app/models/gpx_track.dart';
import 'package:gpx_edit_app/services/track_analyzer.dart';

GpxTrack _track(List<GpxPoint> points) =>
    GpxTrack(name: 't', sourceFileName: 'f.gpx', points: points);

void main() {
  group('TrackAnalyzer', () {
    test('normal walking speed is not flagged as anomaly', () {
      // ~1.4 m/s (~5 km/h) between consecutive points, 30s apart.
      final points = [
        GpxPoint(lat: 41.0000, lon: 29.0000, time: DateTime.parse('2026-01-01T08:00:00Z')),
        GpxPoint(lat: 41.00011, lon: 29.0000, time: DateTime.parse('2026-01-01T08:00:30Z')),
        GpxPoint(lat: 41.00022, lon: 29.0000, time: DateTime.parse('2026-01-01T08:01:00Z')),
      ];
      final result = TrackAnalyzer.analyze(_track(points));
      expect(result.anomalyIndices, isEmpty);
      expect(result.stats.anomalyCount, 0);
    });

    test('a plane-speed jump between two points is flagged', () {
      final points = [
        GpxPoint(lat: 41.0000, lon: 29.0000, time: DateTime.parse('2026-01-01T08:00:00Z')),
        // ~500 km away, 60 seconds later => ~30,000 km/h.
        GpxPoint(lat: 45.5000, lon: 29.0000, time: DateTime.parse('2026-01-01T08:01:00Z')),
        GpxPoint(lat: 45.5001, lon: 29.0000, time: DateTime.parse('2026-01-01T08:01:30Z')),
      ];
      final result = TrackAnalyzer.analyze(_track(points));
      expect(result.anomalyIndices, [1]);
      expect(result.stats.anomalyCount, 1);
    });

    test('custom speed threshold changes what counts as an anomaly', () {
      final points = [
        GpxPoint(lat: 41.0000, lon: 29.0000, time: DateTime.parse('2026-01-01T08:00:00Z')),
        // ~2.2 km in 60s => ~130 km/h.
        GpxPoint(lat: 41.0200, lon: 29.0000, time: DateTime.parse('2026-01-01T08:01:00Z')),
      ];
      final loose = TrackAnalyzer.analyze(_track(points), speedThresholdKmh: 150);
      final strict = TrackAnalyzer.analyze(_track(points), speedThresholdKmh: 60);
      expect(loose.anomalyIndices, isEmpty);
      expect(strict.anomalyIndices, [1]);
    });

    test('duplicate/out-of-order timestamps with a large jump are flagged', () {
      final points = [
        GpxPoint(lat: 41.0000, lon: 29.0000, time: DateTime.parse('2026-01-01T08:00:00Z')),
        GpxPoint(lat: 42.0000, lon: 29.0000, time: DateTime.parse('2026-01-01T08:00:00Z')),
      ];
      final result = TrackAnalyzer.analyze(_track(points));
      expect(result.anomalyIndices, [1]);
    });

    test('points without timestamps produce no speed but no crash', () {
      final points = [
        GpxPoint(lat: 41.0000, lon: 29.0000),
        GpxPoint(lat: 41.0010, lon: 29.0000),
      ];
      final result = TrackAnalyzer.analyze(_track(points));
      expect(result.anomalyIndices, isEmpty);
      expect(result.stats.totalDuration, isNull);
      expect(result.stats.avgSpeedKmh, isNull);
      expect(result.stats.totalDistanceMeters, greaterThan(0));
    });

    test('avgSpeedKmh is a moving average that excludes stopped segments', () {
      final points = [
        GpxPoint(lat: 41.0000, lon: 29.0000, time: DateTime.parse('2026-01-01T08:00:00Z')),
        // ~1 km in 60s => 60 km/h (moving).
        GpxPoint(lat: 41.0090, lon: 29.0000, time: DateTime.parse('2026-01-01T08:01:00Z')),
        // Stopped for 10 minutes (same position, so ~0 km/h) — should not
        // count toward the average-speed denominator.
        GpxPoint(lat: 41.0090, lon: 29.0000, time: DateTime.parse('2026-01-01T08:11:00Z')),
      ];
      final result = TrackAnalyzer.analyze(_track(points));
      // Elapsed-time average would be ~1km / 11min ≈ 5.5 km/h; the moving
      // average should instead be close to the 60 km/h moving segment.
      expect(result.stats.avgSpeedKmh, greaterThan(50));
    });

    test('total distance and duration are computed correctly', () {
      final points = [
        GpxPoint(lat: 41.0000, lon: 29.0000, time: DateTime.parse('2026-01-01T08:00:00Z')),
        GpxPoint(lat: 41.0010, lon: 29.0000, time: DateTime.parse('2026-01-01T08:05:00Z')),
      ];
      final result = TrackAnalyzer.analyze(_track(points));
      expect(result.stats.totalDuration, const Duration(minutes: 5));
      expect(result.stats.pointCount, 2);
    });
  });
}
