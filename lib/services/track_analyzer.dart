import '../models/gpx_track.dart';
import '../utils/geo_utils.dart';

/// Default speed above which a point-to-point segment is considered
/// physically implausible for a hike/bike/run recording (e.g. a GPS jump
/// caused by the device briefly reporting a plane's position, a teleporting
/// fix, or a paused recording resuming far away).
const double kDefaultAnomalySpeedThresholdKmh = 150.0;

/// Below this speed a point-to-point segment is treated as "stopped" (red
/// lights, traffic, rest breaks) rather than actual travel, so it's excluded
/// from the average-speed calculation — matching how riding/fitness apps
/// report a "moving average" instead of one dragged down by idle time.
const double kMovingSpeedThresholdKmh = 2.0;

/// Per-point metrics relative to the previous point.
class PointMetric {
  final int index;
  final double? distanceFromPrevMeters;
  final double? timeDeltaSeconds;
  final double? speedKmh;
  final bool isAnomaly;

  const PointMetric({
    required this.index,
    required this.distanceFromPrevMeters,
    required this.timeDeltaSeconds,
    required this.speedKmh,
    required this.isAnomaly,
  });
}

class TrackStats {
  final int pointCount;
  final double totalDistanceMeters;
  final Duration? totalDuration;
  final double? avgSpeedKmh;
  final double? maxSpeedKmh;
  final int anomalyCount;
  final DateTime? startTime;
  final DateTime? endTime;

  const TrackStats({
    required this.pointCount,
    required this.totalDistanceMeters,
    required this.totalDuration,
    required this.avgSpeedKmh,
    required this.maxSpeedKmh,
    required this.anomalyCount,
    required this.startTime,
    required this.endTime,
  });
}

class TrackAnalysis {
  final List<PointMetric> metrics;
  final TrackStats stats;
  final List<int> anomalyIndices;

  const TrackAnalysis({
    required this.metrics,
    required this.stats,
    required this.anomalyIndices,
  });
}

/// Computes per-point speed/distance metrics and flags implausible jumps.
class TrackAnalyzer {
  static TrackAnalysis analyze(
    GpxTrack track, {
    double speedThresholdKmh = kDefaultAnomalySpeedThresholdKmh,
  }) {
    final points = track.points;
    final metrics = <PointMetric>[];
    final anomalyIndices = <int>[];

    double totalDistance = 0;
    double maxSpeed = 0;
    double movingDurationSeconds = 0;
    bool hasSpeed = false;

    for (var i = 0; i < points.length; i++) {
      if (i == 0) {
        metrics.add(PointMetric(
          index: i,
          distanceFromPrevMeters: null,
          timeDeltaSeconds: null,
          speedKmh: null,
          isAnomaly: false,
        ));
        continue;
      }

      final prev = points[i - 1];
      final cur = points[i];
      final distance = haversineMeters(prev.lat, prev.lon, cur.lat, cur.lon);
      totalDistance += distance;

      double? timeDelta;
      double? speedKmh;
      var isAnomaly = false;

      if (prev.time != null && cur.time != null) {
        timeDelta = cur.time!.difference(prev.time!).inMilliseconds / 1000.0;
        if (timeDelta > 0) {
          speedKmh = (distance / timeDelta) * 3.6;
          if (speedKmh > maxSpeed) maxSpeed = speedKmh;
          hasSpeed = true;
          if (speedKmh > speedThresholdKmh) {
            isAnomaly = true;
          } else if (speedKmh >= kMovingSpeedThresholdKmh) {
            movingDurationSeconds += timeDelta;
          }
        } else if (timeDelta <= 0 && distance > 100) {
          // Same/earlier timestamp but a large jump in position: unreliable fix.
          isAnomaly = true;
        }
      }

      if (isAnomaly) anomalyIndices.add(i);

      metrics.add(PointMetric(
        index: i,
        distanceFromPrevMeters: distance,
        timeDeltaSeconds: timeDelta,
        speedKmh: speedKmh,
        isAnomaly: isAnomaly,
      ));
    }

    final startTime = points.isNotEmpty ? points.first.time : null;
    final endTime = points.isNotEmpty ? points.last.time : null;
    final totalDuration =
        (startTime != null && endTime != null) ? endTime.difference(startTime) : null;
    // A moving average (distance / moving time) rather than distance /
    // elapsed time, so red lights, traffic and rest stops don't drag the
    // reported average speed down to something unrepresentative of the ride.
    final avgSpeedKmh = movingDurationSeconds > 0
        ? totalDistance / movingDurationSeconds * 3.6
        : null;

    return TrackAnalysis(
      metrics: metrics,
      stats: TrackStats(
        pointCount: points.length,
        totalDistanceMeters: totalDistance,
        totalDuration: totalDuration,
        avgSpeedKmh: avgSpeedKmh,
        maxSpeedKmh: hasSpeed ? maxSpeed : null,
        anomalyCount: anomalyIndices.length,
        startTime: startTime,
        endTime: endTime,
      ),
      anomalyIndices: anomalyIndices,
    );
  }
}
