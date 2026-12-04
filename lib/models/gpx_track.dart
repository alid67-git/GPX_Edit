import 'package:uuid/uuid.dart';

import 'gpx_point.dart';

const _uuid = Uuid();

/// A single editable track: an ordered list of points plus metadata.
/// Corresponds to one `<trk>` (with its segments flattened into one
/// point list) after import, or to a track produced by cutting/merging.
class GpxTrack {
  final String id;
  String name;
  final String sourceFileName;
  final List<GpxPoint> points;

  GpxTrack({
    String? id,
    required this.name,
    required this.sourceFileName,
    required this.points,
  }) : id = id ?? _uuid.v4();

  GpxTrack copyWith({
    String? name,
    List<GpxPoint>? points,
  }) {
    return GpxTrack(
      id: id,
      name: name ?? this.name,
      sourceFileName: sourceFileName,
      points: points ?? this.points,
    );
  }
}
