import 'package:flutter_test/flutter_test.dart';
import 'package:gpx_edit_app/services/gpx_parser.dart';
import 'package:gpx_edit_app/services/gpx_writer.dart';

const sampleGpx = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" creator="test" xmlns="http://www.topografix.com/GPX/1/1">
  <trk>
    <name>Morning Hike</name>
    <trkseg>
      <trkpt lat="41.0082" lon="28.9784">
        <ele>50.0</ele>
        <time>2026-01-01T08:00:00Z</time>
      </trkpt>
      <trkpt lat="41.0090" lon="28.9790">
        <ele>52.0</ele>
        <time>2026-01-01T08:00:30Z</time>
      </trkpt>
      <trkpt lat="41.0100" lon="28.9800">
        <ele>55.0</ele>
        <time>2026-01-01T08:01:00Z</time>
      </trkpt>
    </trkseg>
  </trk>
</gpx>
''';

void main() {
  group('GpxParser', () {
    test('parses points, name, elevation and time', () {
      final tracks = GpxParser.parse(sampleGpx, sourceFileName: 'hike.gpx');
      expect(tracks, hasLength(1));
      final track = tracks.first;
      expect(track.name, 'Morning Hike');
      expect(track.points, hasLength(3));
      expect(track.points.first.lat, closeTo(41.0082, 1e-9));
      expect(track.points.first.lon, closeTo(28.9784, 1e-9));
      expect(track.points.first.elevationMeters, closeTo(50.0, 1e-9));
      expect(track.points.first.time, DateTime.parse('2026-01-01T08:00:00Z'));
    });

    test('falls back to file-derived name when <name> is missing', () {
      const noName = '''
<gpx version="1.1"><trk><trkseg>
<trkpt lat="1" lon="2"></trkpt>
</trkseg></trk></gpx>
''';
      final tracks = GpxParser.parse(noName, sourceFileName: 'my_track.gpx');
      expect(tracks.single.name, 'my_track');
    });

    test('parses multiple <trk> elements as separate tracks', () {
      const multi = '''
<gpx version="1.1">
  <trk><name>A</name><trkseg><trkpt lat="1" lon="1"></trkpt></trkseg></trk>
  <trk><name>B</name><trkseg><trkpt lat="2" lon="2"></trkpt></trkseg></trk>
</gpx>
''';
      final tracks = GpxParser.parse(multi, sourceFileName: 'multi.gpx');
      expect(tracks.map((t) => t.name), ['A', 'B']);
    });

    test('throws FormatException when no track/route points exist', () {
      const empty = '<gpx version="1.1"></gpx>';
      expect(
        () => GpxParser.parse(empty, sourceFileName: 'empty.gpx'),
        throwsFormatException,
      );
    });

    test('falls back to <rte> when there is no <trk>', () {
      const routeOnly = '''
<gpx version="1.1">
  <rte><name>Route 1</name>
    <rtept lat="10" lon="20"><ele>5</ele></rtept>
    <rtept lat="11" lon="21"><ele>6</ele></rtept>
  </rte>
</gpx>
''';
      final tracks = GpxParser.parse(routeOnly, sourceFileName: 'route.gpx');
      expect(tracks.single.name, 'Route 1');
      expect(tracks.single.points, hasLength(2));
    });
  });

  group('GpxWriter roundtrip', () {
    test('parse -> write -> parse preserves points', () {
      final original = GpxParser.parse(sampleGpx, sourceFileName: 'hike.gpx').single;
      final xml = GpxWriter.writeSingle(original);

      expect(xml, contains('<?xml version="1.0" encoding="UTF-8"?>'));
      expect(xml, contains('xmlns="http://www.topografix.com/GPX/1/1"'));

      final reparsed = GpxParser.parse(xml, sourceFileName: 'roundtrip.gpx').single;
      expect(reparsed.points, hasLength(original.points.length));
      for (var i = 0; i < original.points.length; i++) {
        expect(reparsed.points[i].lat, closeTo(original.points[i].lat, 1e-6));
        expect(reparsed.points[i].lon, closeTo(original.points[i].lon, 1e-6));
        expect(reparsed.points[i].elevationMeters, closeTo(original.points[i].elevationMeters!, 1e-6));
        expect(reparsed.points[i].time, original.points[i].time);
      }
    });

    test('writes multiple tracks into one document', () {
      final tracks = GpxParser.parse(sampleGpx, sourceFileName: 'hike.gpx');
      final combined = [tracks.single, tracks.single.copyWith(name: 'Copy')];
      final xml = GpxWriter.write(combined);
      final reparsed = GpxParser.parse(xml, sourceFileName: 'x.gpx');
      expect(reparsed, hasLength(2));
      expect(reparsed[1].name, 'Copy');
    });
  });
}
