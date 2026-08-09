import 'package:flutter_test/flutter_test.dart';
import 'package:gpx_edit_app/models/gpx_point.dart';
import 'package:gpx_edit_app/models/gpx_track.dart';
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
