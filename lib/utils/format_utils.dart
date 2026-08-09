String formatDistance(double meters) {
  if (meters >= 1000) return '${(meters / 1000).toStringAsFixed(2)} km';
  return '${meters.toStringAsFixed(0)} m';
}

String formatDuration(Duration? d) {
  if (d == null) return '—';
  final neg = d.isNegative;
  final abs = neg ? -d : d;
  final h = abs.inHours;
  final m = abs.inMinutes.remainder(60);
  final s = abs.inSeconds.remainder(60);
  final sign = neg ? '-' : '';
  if (h > 0) return '$sign${h}s ${m}dk ${s}sn';
  if (m > 0) return '$sign${m}dk ${s}sn';
  return '$sign${s}sn';
}

String formatSpeed(double? kmh) {
  if (kmh == null) return '—';
  return '${kmh.toStringAsFixed(1)} km/s';
}
