import 'package:xml/xml.dart';

import '../models/gpx_point.dart';
import '../models/gpx_track.dart';

/// Parses GPX 1.0/1.1 XML into a list of editable [GpxTrack]s.
///
/// Each `<trk>` becomes one track (its `<trkseg>` segments are flattened
/// into a single point list, which is what the cut/merge tools operate on).
/// As a convenience for files that only contain a `<rte>`, routes are
/// parsed the same way so they can still be opened and edited.
class GpxParser {
  static List<GpxTrack> parse(String xmlContent, {required String sourceFileName}) {
    final document = XmlDocument.parse(xmlContent);
    final tracks = <GpxTrack>[];

    final trkElements = document.findAllElements('trk').toList();
    for (var i = 0; i < trkElements.length; i++) {
      final trk = trkElements[i];
      final name = trk.findElements('name').firstOrNull?.innerText.trim();
      final points = <GpxPoint>[
        for (final seg in trk.findElements('trkseg'))
          for (final pt in seg.findElements('trkpt')) _parsePoint(pt),
      ];
      if (points.isEmpty) continue;
      tracks.add(GpxTrack(
        name: (name == null || name.isEmpty) ? _defaultName(sourceFileName, i, trkElements.length) : name,
        sourceFileName: sourceFileName,
        points: points,
      ));
    }

    if (tracks.isEmpty) {
      final rteElements = document.findAllElements('rte').toList();
      for (var i = 0; i < rteElements.length; i++) {
        final rte = rteElements[i];
        final name = rte.findElements('name').firstOrNull?.innerText.trim();
        final points = <GpxPoint>[
          for (final pt in rte.findElements('rtept')) _parsePoint(pt),
        ];
        if (points.isEmpty) continue;
        tracks.add(GpxTrack(
          name: (name == null || name.isEmpty) ? _defaultName(sourceFileName, i, rteElements.length) : name,
          sourceFileName: sourceFileName,
          points: points,
        ));
      }
    }

    if (tracks.isEmpty) {
      throw const FormatException('GPX dosyasında düzenlenebilir iz (track) veya rota bulunamadı.');
    }

    return tracks;
  }

  static String _defaultName(String sourceFileName, int index, int total) {
    final base = sourceFileName.replaceAll(RegExp(r'\.gpx$', caseSensitive: false), '');
    return total > 1 ? '$base (${index + 1})' : base;
  }

  static GpxPoint _parsePoint(XmlElement pt) {
    final lat = double.parse(pt.getAttribute('lat')!);
    final lon = double.parse(pt.getAttribute('lon')!);
    final eleText = pt.findElements('ele').firstOrNull?.innerText.trim();
    final timeText = pt.findElements('time').firstOrNull?.innerText.trim();
    return GpxPoint(
      lat: lat,
      lon: lon,
      elevationMeters: eleText == null || eleText.isEmpty ? null : double.tryParse(eleText),
      time: timeText == null || timeText.isEmpty ? null : DateTime.tryParse(timeText)?.toUtc(),
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
