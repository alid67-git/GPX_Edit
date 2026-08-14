import '../models/gpx_point.dart';
import '../models/gpx_track.dart';
import 'track_analyzer.dart';

/// Pure editing operations on [GpxTrack]s: trimming, deleting a range of
/// points, dropping specific (e.g. anomalous) points, and merging several
/// tracks into one. Every method returns a new [GpxTrack]; inputs are left
/// untouched so callers can keep the original around for undo.
class TrackEditor {
  /// Keeps only points in `[startIndex, endIndex]` (inclusive), discarding
  /// everything before and after. Useful for cutting off a bogus start/end
  /// (e.g. a flight taken before/after the recorded activity).
  static GpxTrack keepRange(GpxTrack track, int startIndex, int endIndex) {
    _checkRange(track, startIndex, endIndex);
    return track.copyWith(points: track.points.sublist(startIndex, endIndex + 1));
  }

  /// Removes points in `[startIndex, endIndex]` (inclusive) and reconnects
  /// the remaining points. Useful for cutting out a nonsensical segment in
  /// the middle of a track.
  static GpxTrack deleteRange(GpxTrack track, int startIndex, int endIndex) {
    _checkRange(track, startIndex, endIndex);
    final points = <GpxPoint>[
      ...track.points.sublist(0, startIndex),
      ...track.points.sublist(endIndex + 1),
    ];
    return track.copyWith(points: points);
  }

  /// Removes exactly the given point indices (order-independent), keeping
  /// everything else. Used to drop auto-detected anomalies.
  static GpxTrack removeIndices(GpxTrack track, Iterable<int> indices) {
    final toRemove = indices.toSet();
    final points = <GpxPoint>[
      for (var i = 0; i < track.points.length; i++)
        if (!toRemove.contains(i)) track.points[i],
    ];
    return track.copyWith(points: points);
  }

  /// Repeatedly detects and removes anomalous points until none remain (or
  /// [maxPasses] is hit). Removing one glitch's points can leave its former
  /// neighbours reconnected by a new, still-implausible jump — e.g. a
  /// second nearby glitch, or a genuinely large gap — so a single removal
  /// pass doesn't always fully clean a track.
  static GpxTrack removeAllAnomalies(
    GpxTrack track, {
    double speedThresholdKmh = kDefaultAnomalySpeedThresholdKmh,
    int maxPasses = 25,
  }) {
    var cleaned = track;
    for (var i = 0; i < maxPasses; i++) {
      final analysis = TrackAnalyzer.analyze(cleaned, speedThresholdKmh: speedThresholdKmh);
      if (analysis.anomalyIndices.isEmpty) break;
      cleaned = removeIndices(cleaned, analysis.anomalyIndices);
    }
    return cleaned;
  }

  /// Splits a track into two independent tracks at [index]: points
  /// `[0, index)` and points `[index, end]`.
  static (GpxTrack, GpxTrack) splitAt(GpxTrack track, int index) {
    if (index <= 0 || index >= track.points.length) {
      throw ArgumentError.value(index, 'index', 'must be between 1 and points.length - 1');
    }
    final first = GpxTrack(
      name: '${track.name} (1)',
      sourceFileName: track.sourceFileName,
      points: track.points.sublist(0, index),
    );
    final second = GpxTrack(
      name: '${track.name} (2)',
      sourceFileName: track.sourceFileName,
      points: track.points.sublist(index),
    );
    return (first, second);
  }

  /// Splits a track into one track per calendar day (in local time), for a
  /// multi-day tour recorded as one continuous file. Points without a
  /// timestamp stay attached to whichever day is currently open. Returns
  /// `[track]` unchanged if there's nothing to split — fewer than two
  /// distinct days, or no timestamped points at all.
  ///
  /// The returned tracks all share [track]'s name; callers (which know how
  /// to localize a "day 1/2/…" suffix) are expected to rename each part.
  static List<GpxTrack> splitByDay(GpxTrack track) {
    final points = track.points;
    if (points.isEmpty) return [track];

    final groups = <List<GpxPoint>>[[]];
    DateTime? currentDay;
    for (final p in points) {
      final day = p.time == null ? null : _dateOnly(p.time!.toLocal());
      if (day != null && currentDay != null && day != currentDay) {
        groups.add([]);
      }
      if (day != null) currentDay = day;
      groups.last.add(p);
    }

    if (groups.length <= 1) return [track];

    return [
      for (final group in groups)
        GpxTrack(name: track.name, sourceFileName: track.sourceFileName, points: group),
    ];
  }

  static DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Merges several tracks into a single new track.
  ///
  /// If [sortByTime] is true and every point across all tracks has a
  /// timestamp, the combined points are sorted chronologically (useful when
  /// merging files that overlap or are out of order). Otherwise tracks are
  /// simply concatenated in the given order.
  static GpxTrack merge(
    List<GpxTrack> tracks, {
    required String newName,
    bool sortByTime = true,
  }) {
    if (tracks.isEmpty) {
      throw ArgumentError.value(tracks, 'tracks', 'must not be empty');
    }
    final points = <GpxPoint>[for (final t in tracks) ...t.points];
    final allHaveTime = points.every((p) => p.time != null);
    if (sortByTime && allHaveTime) {
      points.sort((a, b) => a.time!.compareTo(b.time!));
    }
    return GpxTrack(
      name: newName,
      sourceFileName: tracks.map((t) => t.sourceFileName).toSet().join(' + '),
      points: points,
    );
  }

  static void _checkRange(GpxTrack track, int startIndex, int endIndex) {
    if (startIndex < 0 || endIndex >= track.points.length || startIndex > endIndex) {
      throw ArgumentError('Invalid range [$startIndex, $endIndex] for ${track.points.length} points');
    }
  }
}
