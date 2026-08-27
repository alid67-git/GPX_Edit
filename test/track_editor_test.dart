import 'package:flutter_test/flutter_test.dart';
import 'package:gpx_edit_app/models/gpx_point.dart';
import 'package:gpx_edit_app/models/gpx_track.dart';
import 'package:gpx_edit_app/services/track_analyzer.dart';
import 'package:gpx_edit_app/services/track_editor.dart';

GpxTrack _trackOfLength(int n, {String name = 't', DateTime? start}) {
  final base = start ?? DateTime.parse('2026-01-01T08:00:00Z');
  return GpxTrack(
    name: name,
    sourceFileName: 'f.gpx',
    points: [
      for (var i = 0; i < n; i++)
        GpxPoint(lat: i.toDouble(), lon: 0, time: base.add(Duration(seconds: i * 10))),
    ],
  );
}

void main() {
  group('TrackEditor.keepRange', () {
    test('keeps only the inclusive range', () {
      final track = _trackOfLength(5); // lats 0..4
      final result = TrackEditor.keepRange(track, 1, 3);
      expect(result.points.map((p) => p.lat), [1.0, 2.0, 3.0]);
    });

    test('throws on out-of-bounds range', () {
      final track = _trackOfLength(3);
      expect(() => TrackEditor.keepRange(track, -1, 1), throwsArgumentError);
      expect(() => TrackEditor.keepRange(track, 0, 3), throwsArgumentError);
      expect(() => TrackEditor.keepRange(track, 2, 1), throwsArgumentError);
    });
  });

  group('TrackEditor.deleteRange', () {
    test('removes the inclusive range and reconnects the rest', () {
      final track = _trackOfLength(6); // lats 0..5
      final result = TrackEditor.deleteRange(track, 2, 3);
      expect(result.points.map((p) => p.lat), [0.0, 1.0, 4.0, 5.0]);
    });

    test('can remove a range touching the start or end', () {
      final track = _trackOfLength(5);
      expect(TrackEditor.deleteRange(track, 0, 1).points.map((p) => p.lat), [2.0, 3.0, 4.0]);
      expect(TrackEditor.deleteRange(track, 3, 4).points.map((p) => p.lat), [0.0, 1.0, 2.0]);
    });
  });

  group('TrackEditor.removeIndices', () {
    test('removes only the given indices', () {
      final track = _trackOfLength(5); // lats 0..4
      final result = TrackEditor.removeIndices(track, [0, 2, 4]);
      expect(result.points.map((p) => p.lat), [1.0, 3.0]);
    });
  });

  group('TrackEditor.removeAllAnomalies', () {
    test('a single glitch converges in one pass', () {
      final points = [
        GpxPoint(lat: 41.0000, lon: 29.0000, time: DateTime.parse('2026-01-01T08:00:00Z')),
        GpxPoint(lat: 41.0010, lon: 29.0005, time: DateTime.parse('2026-01-01T08:00:30Z')),
        // Teleports to Paris and back — a classic "device briefly reported
        // a plane's position" glitch.
        GpxPoint(lat: 48.8566, lon: 2.3522, time: DateTime.parse('2026-01-01T08:01:00Z')),
        GpxPoint(lat: 41.0020, lon: 29.0010, time: DateTime.parse('2026-01-01T08:01:30Z')),
        GpxPoint(lat: 41.0030, lon: 29.0015, time: DateTime.parse('2026-01-01T08:02:00Z')),
      ];
      final track = GpxTrack(name: 't', sourceFileName: 'f.gpx', points: points);

      final cleaned = TrackEditor.removeAllAnomalies(track);

      // Both the jump into Paris and the jump back out are flagged and
      // removed together in the first pass.
      expect(cleaned.points.map((p) => p.lat), [41.0000, 41.0010, 41.0030]);
      expect(TrackAnalyzer.analyze(cleaned).anomalyIndices, isEmpty);
    });

    test('keeps re-analyzing when a removal exposes a new jump', () {
      // P2 sits far away with a timestamp *before* P1's (e.g. two source
      // files concatenated out of order). Only P1->P2 and P3->P4 are
      // implausible on the first pass; P2->P3 looks like a normal short
      // hop, so P3 survives pass 1. Only once P2 is gone does P1->P3 (also
      // out of time order) become visible as a new anomaly.
      final points = [
        GpxPoint(lat: 0, lon: 0, time: DateTime.parse('2026-01-01T00:01:40Z')), // t=100
        GpxPoint(lat: 0, lon: 0.0001, time: DateTime.parse('2026-01-01T00:01:50Z')), // t=110
        GpxPoint(lat: 50, lon: 50, time: DateTime.parse('2026-01-01T00:01:30Z')), // t=90
        GpxPoint(lat: 50, lon: 50.0001, time: DateTime.parse('2026-01-01T00:01:35Z')), // t=95
        GpxPoint(lat: 0, lon: 0.0002, time: DateTime.parse('2026-01-01T00:02:00Z')), // t=120
      ];
      final track = GpxTrack(name: 't', sourceFileName: 'f.gpx', points: points);

      // A single removal pass leaves a residual anomaly (P1 -> P3).
      final firstPassOnly = TrackEditor.removeIndices(
        track,
        TrackAnalyzer.analyze(track).anomalyIndices,
      );
      expect(TrackAnalyzer.analyze(firstPassOnly).anomalyIndices, isNotEmpty);

      // removeAllAnomalies keeps going until the track is actually clean.
      final cleaned = TrackEditor.removeAllAnomalies(track);
      expect(cleaned.points.map((p) => p.lat), [0.0, 0.0]);
      expect(TrackAnalyzer.analyze(cleaned).anomalyIndices, isEmpty);
    });

    test('is a no-op on a track with no anomalies', () {
      final points = [
        GpxPoint(lat: 41.0000, lon: 29.0000, time: DateTime.parse('2026-01-01T08:00:00Z')),
        GpxPoint(lat: 41.0001, lon: 29.0000, time: DateTime.parse('2026-01-01T08:00:30Z')),
      ];
      final track = GpxTrack(name: 't', sourceFileName: 'f.gpx', points: points);

      final cleaned = TrackEditor.removeAllAnomalies(track);

      expect(cleaned.points.length, 2);
    });
  });

  group('TrackEditor.splitAt', () {
    test('splits into two tracks at the given index', () {
      final track = _trackOfLength(5);
      final (first, second) = TrackEditor.splitAt(track, 2);
      expect(first.points.map((p) => p.lat), [0.0, 1.0]);
      expect(second.points.map((p) => p.lat), [2.0, 3.0, 4.0]);
    });

    test('rejects boundary indices', () {
      final track = _trackOfLength(5);
      expect(() => TrackEditor.splitAt(track, 0), throwsArgumentError);
      expect(() => TrackEditor.splitAt(track, 5), throwsArgumentError);
    });
  });

  group('TrackEditor.splitByDay', () {
    test('returns the track unchanged when every point is on the same day', () {
      final track = _trackOfLength(5);
      final result = TrackEditor.splitByDay(track);
      expect(result, [track]);
    });

    test('returns the track unchanged when no point has a timestamp', () {
      final track = GpxTrack(
        name: 't',
        sourceFileName: 'f.gpx',
        points: [GpxPoint(lat: 0, lon: 0), GpxPoint(lat: 1, lon: 0)],
      );
      final result = TrackEditor.splitByDay(track);
      expect(result, [track]);
    });

    test('splits into one track per calendar day', () {
      // Each cluster is >30h apart from the next, so the split is
      // unambiguous regardless of the test runner's local timezone.
      final day1 = DateTime.parse('2026-01-01T08:00:00Z');
      final day2 = day1.add(const Duration(hours: 30));
      final day3 = day2.add(const Duration(hours: 30));
      final track = GpxTrack(
        name: 'Tour',
        sourceFileName: 'f.gpx',
        points: [
          GpxPoint(lat: 1, lon: 0, time: day1),
          GpxPoint(lat: 2, lon: 0, time: day1.add(const Duration(seconds: 10))),
          GpxPoint(lat: 3, lon: 0, time: day2),
          GpxPoint(lat: 4, lon: 0, time: day3),
          GpxPoint(lat: 5, lon: 0, time: day3.add(const Duration(seconds: 10))),
        ],
      );
      final result = TrackEditor.splitByDay(track);
      expect(result.length, 3);
      expect(result[0].points.map((p) => p.lat), [1.0, 2.0]);
      expect(result[1].points.map((p) => p.lat), [3.0]);
      expect(result[2].points.map((p) => p.lat), [4.0, 5.0]);
      // Each part is a genuinely separate track (own id), not a rename of
      // the original in place.
      expect(result.map((t) => t.id).toSet().length, 3);
      // Names end with the calendar day so exports show which day they are.
      expect(result[0].name, 'Tour_${TrackEditor.formatDayDate(day1.toLocal())}');
      expect(result[1].name, 'Tour_${TrackEditor.formatDayDate(day2.toLocal())}');
      expect(result[2].name, 'Tour_${TrackEditor.formatDayDate(day3.toLocal())}');
    });

    test('a point with no timestamp stays attached to the currently open day', () {
      final day1 = DateTime.parse('2026-01-01T08:00:00Z');
      final track = GpxTrack(
        name: 'Tour',
        sourceFileName: 'f.gpx',
        points: [
          GpxPoint(lat: 1, lon: 0, time: day1),
          GpxPoint(lat: 2, lon: 0),
          GpxPoint(lat: 3, lon: 0, time: day1.add(const Duration(hours: 30))),
        ],
      );
      final result = TrackEditor.splitByDay(track);
      expect(result.length, 2);
      expect(result[0].points.map((p) => p.lat), [1.0, 2.0]);
      expect(result[1].points.map((p) => p.lat), [3.0]);
    });
  });

  group('TrackEditor.merge', () {
    test('sorts merged points chronologically when timestamps are present', () {
      final trackA = _trackOfLength(2, name: 'A', start: DateTime.parse('2026-01-01T08:01:00Z'));
      final trackB = _trackOfLength(2, name: 'B', start: DateTime.parse('2026-01-01T08:00:00Z'));
      final merged = TrackEditor.merge([trackA, trackB], newName: 'Merged');
      // trackB starts earlier, so its points should come first after sorting.
      expect(merged.name, 'Merged');
      expect(merged.points, hasLength(4));
      for (var i = 1; i < merged.points.length; i++) {
        expect(
          merged.points[i].time!.isAfter(merged.points[i - 1].time!) ||
              merged.points[i].time!.isAtSameMomentAs(merged.points[i - 1].time!),
          isTrue,
        );
      }
    });

    test('concatenates in order when sortByTime is false', () {
      final trackA = _trackOfLength(2, name: 'A', start: DateTime.parse('2026-01-01T08:01:00Z'));
      final trackB = _trackOfLength(2, name: 'B', start: DateTime.parse('2026-01-01T08:00:00Z'));
      final merged = TrackEditor.merge([trackA, trackB], newName: 'Merged', sortByTime: false);
      expect(merged.points.map((p) => p.lat), [0.0, 1.0, 0.0, 1.0]);
    });

    test('throws when given an empty list', () {
      expect(() => TrackEditor.merge([], newName: 'x'), throwsArgumentError);
    });
  });
}
