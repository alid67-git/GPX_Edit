import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gpx_edit_app/main.dart';

void main() {
  testWidgets('App starts on the home screen with an empty-state message', (tester) async {
    await tester.pumpWidget(const GpxEditApp());
    await tester.pumpAndSettle();

    expect(find.text('GPX Editör'), findsOneWidget);
    expect(find.text('Henüz GPX dosyası eklenmedi'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsOneWidget);
  });
}
