import 'package:flutter/material.dart';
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
}
