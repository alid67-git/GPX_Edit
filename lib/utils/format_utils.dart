String formatDistance(double meters) {
  if (meters >= 1000) return '${(meters / 1000).toStringAsFixed(2)} km';
  return '${meters.toStringAsFixed(0)} m';
}

/// [hourAbbr]/[minuteAbbr]/[secondAbbr] are the localized unit
/// abbreviations (e.g. "s"/"dk"/"sn" in Turkish, "h"/"min"/"s" in English).
String formatDuration(
  Duration? d, {
  required String hourAbbr,
  required String minuteAbbr,
  required String secondAbbr,
}) {
  if (d == null) return '—';
  final neg = d.isNegative;
  final abs = neg ? -d : d;
  final h = abs.inHours;
  final m = abs.inMinutes.remainder(60);
  final s = abs.inSeconds.remainder(60);
  final sign = neg ? '-' : '';
  if (h > 0) return '$sign$h$hourAbbr $m$minuteAbbr $s$secondAbbr';
  if (m > 0) return '$sign$m$minuteAbbr $s$secondAbbr';
  return '$sign$s$secondAbbr';
}

/// [unit] is the localized speed unit label (e.g. "km/s" in Turkish,
/// "km/h" in English/German).
String formatSpeed(double? kmh, {required String unit}) {
  if (kmh == null) return '—';
  return '${kmh.toStringAsFixed(1)} $unit';
}
