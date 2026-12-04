import 'package:flutter_test/flutter_test.dart';
import 'package:gpx_edit_app/models/gpx_point.dart';
import 'package:gpx_edit_app/models/gpx_track.dart';
import 'package:gpx_edit_app/services/track_storage.dart';
import 'package:gpx_edit_app/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AppState.ready', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('resolves once the persisted-track load finishes', () async {
      final appState = AppState();

      expect(appState.isLoaded, isFalse);
      await appState.ready;
      expect(appState.isLoaded, isTrue);
    });

    test('resolves after restoring tracks saved by a previous session', () async {
      final restored = GpxTrack(
        id: 'restored',
        name: 'Önceki Rota',
        sourceFileName: 'restored.gpx',
        points: const [GpxPoint(lat: 1, lon: 1)],
      );
      await TrackStorage.save([restored]);

      final appState = AppState();
      await appState.ready;

      expect(appState.tracks.map((t) => t.id), contains('restored'));
    });

    test('awaiting ready before adding a track keeps previously saved tracks on disk', () async {
      // Reproduces the scenario a GPX file opened from outside the app
      // (see FileIntentService / HomeScreen._importOpenedFile) must avoid:
      // adding a track *before* the restore from disk finishes would save
      // only the new track, silently wiping out what was restored so far.
      final previouslySaved = GpxTrack(
        id: 'old',
        name: 'Eski İz',
        sourceFileName: 'old.gpx',
        points: const [GpxPoint(lat: 1, lon: 1)],
      );
      await TrackStorage.save([previouslySaved]);

      final appState = AppState();
      await appState.ready;

      final opened = GpxTrack(
        id: 'opened',
        name: 'Açılan Rota',
        sourceFileName: 'opened.gpx',
        points: const [GpxPoint(lat: 2, lon: 2)],
      );
      appState.addTracks([opened]);
      // addTracks() persists in the background; give it a turn to finish.
      await Future<void>.delayed(Duration.zero);

      final persisted = await TrackStorage.load();
      expect(persisted.map((t) => t.id), containsAll(['old', 'opened']));
    });
  });
}
