/// A single trackpoint from a GPX file.
class GpxPoint {
  final double lat;
  final double lon;
  final double? elevationMeters;
  final DateTime? time;

  const GpxPoint({
    required this.lat,
    required this.lon,
    this.elevationMeters,
    this.time,
  });

  GpxPoint copyWith({
    double? lat,
    double? lon,
    double? elevationMeters,
    DateTime? time,
  }) {
    return GpxPoint(
      lat: lat ?? this.lat,
      lon: lon ?? this.lon,
      elevationMeters: elevationMeters ?? this.elevationMeters,
      time: time ?? this.time,
    );
  }
}
