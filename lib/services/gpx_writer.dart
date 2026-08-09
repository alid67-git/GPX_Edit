import 'package:xml/xml.dart';

import '../models/gpx_track.dart';

/// Serializes one or more [GpxTrack]s back into valid GPX 1.1 XML.
class GpxWriter {
  static String write(List<GpxTrack> tracks, {String creator = 'GPX Edit App'}) {
    final builder = XmlBuilder();
    builder.processing('xml', 'version="1.0" encoding="UTF-8"');
    builder.element('gpx', nest: () {
      builder.attribute('version', '1.1');
      builder.attribute('creator', creator);
      builder.attribute('xmlns', 'http://www.topografix.com/GPX/1/1');
      for (final track in tracks) {
        builder.element('trk', nest: () {
          builder.element('name', nest: track.name);
          builder.element('trkseg', nest: () {
            for (final p in track.points) {
              builder.element('trkpt', nest: () {
                builder.attribute('lat', _fmt(p.lat));
                builder.attribute('lon', _fmt(p.lon));
                if (p.elevationMeters != null) {
                  builder.element('ele', nest: _fmt(p.elevationMeters!));
                }
                if (p.time != null) {
                  builder.element('time', nest: p.time!.toUtc().toIso8601String());
                }
              });
            }
          });
        });
      }
    });
    return builder.buildDocument().toXmlString(pretty: true, indent: '  ');
  }

  static String writeSingle(GpxTrack track, {String creator = 'GPX Edit App'}) =>
      write([track], creator: creator);

  static String _fmt(double v) {
    // Avoid scientific notation and trim trailing zeros (e.g. 41.0850000 -> 41.085).
    final fixed = v.toStringAsFixed(7);
    return fixed.contains('.')
        ? fixed.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
        : fixed;
  }
}
