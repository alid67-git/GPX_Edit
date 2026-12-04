import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:gpx_edit_app/main.dart';

void main() {
  testWidgets('App starts on the home screen with an empty-state message', (tester) async {
    // Empty backing store so AppState's initial load resolves immediately
    // instead of hitting a real platform channel. Pin the locale to Turkish
    // so the test doesn't depend on the test harness's system locale.
    SharedPreferences.setMockInitialValues({'app_locale_v1': 'tr'});

    await tester.pumpWidget(const GpxEditApp());
    // Avoid pumpAndSettle: the loading spinner shown while tracks are being
    // restored uses an indeterminate (never-ending) animation, which would
    // make pumpAndSettle time out. A couple of pumps is enough for the
    // mocked storage read to resolve.
    await tester.pump();
    await tester.pump();

    expect(find.text('GPX Editör'), findsOneWidget);
    expect(find.text('Henüz GPX dosyası eklenmedi'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsOneWidget);
  });

  testWidgets('A .gpx file opened from another app on a cold start gets imported', (tester) async {
    SharedPreferences.setMockInitialValues({'app_locale_v1': 'tr'});

    // Simulates MainActivity.kt handing over a file the user opened/shared
    // from another app (file manager, browser, or an app like RideAtlas)
    // at launch. Uses two tracks so the app stays on the home screen
    // instead of auto-opening the single-track editor, which renders a
    // flutter_map widget that fetches real network tiles — not something
    // a widget test should depend on.
    const channel = MethodChannel('com.gpxedit.gpx_edit_app/open_gpx');
    const gpxContent = '''
<?xml version="1.0"?>
<gpx version="1.1">
  <trk>
    <name>Dışarıdan Açılan Rota A</name>
    <trkseg>
      <trkpt lat="1.0" lon="2.0"></trkpt>
      <trkpt lat="1.001" lon="2.001"></trkpt>
    </trkseg>
  </trk>
  <trk>
    <name>Dışarıdan Açılan Rota B</name>
    <trkseg>
      <trkpt lat="3.0" lon="4.0"></trkpt>
      <trkpt lat="3.001" lon="4.001"></trkpt>
    </trkseg>
  </trk>
</gpx>''';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getInitialFile') {
        return {'name': 'rota.gpx', 'bytes': Uint8List.fromList(utf8.encode(gpxContent))};
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const GpxEditApp());
    // Loading persisted tracks, then consuming the channel's pending file
    // and importing it happen across a couple of async hops — pump with a
    // real-ish duration so the `Future.delayed` wait for AppState to
    // finish loading actually elapses, without relying on pumpAndSettle
    // (see note above re: the indeterminate loading spinner).
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('Dışarıdan Açılan Rota A'), findsOneWidget);
    expect(find.text('Dışarıdan Açılan Rota B'), findsOneWidget);
  });
}
