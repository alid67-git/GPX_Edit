import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/gpx_point.dart';
import '../models/gpx_track.dart';
import '../services/track_editor.dart';
import '../services/track_storage.dart';

/// Holds every imported/edited [GpxTrack] plus a small per-track undo
/// history. This is the single source of truth the UI reads from and
/// mutates through. Tracks are persisted locally (see [TrackStorage]) so
/// they survive app restarts and page reloads.
class AppState extends ChangeNotifier {
  final List<GpxTrack> _tracks = [];
  final Map<String, List<List<GpxPoint>>> _undoStacks = {};
  bool _isLoaded = false;
  final Completer<void> _readyCompleter = Completer<void>();

  AppState() {
    _loadPersisted();
  }

  /// True once the initial load from local storage has finished (or found
  /// nothing to restore). The home screen uses this to avoid flashing an
  /// empty-state message while restoring is still in progress.
  bool get isLoaded => _isLoaded;

  /// Resolves once the initial load from local storage has finished.
  /// Callers that add tracks very early (e.g. a GPX file the app was
  /// launched to open) should await this first so they don't race the
  /// restore and get silently overwritten.
  Future<void> get ready => _readyCompleter.future;

  List<GpxTrack> get tracks => List.unmodifiable(_tracks);

  GpxTrack trackById(String id) => _tracks.firstWhere((t) => t.id == id);

  Future<void> _loadPersisted() async {
    final restored = await TrackStorage.load();
    _tracks.addAll(restored);
    _isLoaded = true;
    notifyListeners();
    if (!_readyCompleter.isCompleted) _readyCompleter.complete();
  }

  void addTracks(List<GpxTrack> newTracks) {
    _tracks.addAll(newTracks);
    notifyListeners();
    unawaited(TrackStorage.save(_tracks));
  }

  void removeTrack(String id) {
    _tracks.removeWhere((t) => t.id == id);
    _undoStacks.remove(id);
    notifyListeners();
    unawaited(TrackStorage.save(_tracks));
  }

  void removeTracks(Iterable<String> ids) {
    final idSet = ids.toSet();
    _tracks.removeWhere((t) => idSet.contains(t.id));
    _undoStacks.removeWhere((id, _) => idSet.contains(id));
    notifyListeners();
    unawaited(TrackStorage.save(_tracks));
  }

  void renameTrack(String id, String newName) {
    final index = _tracks.indexWhere((t) => t.id == id);
    if (index == -1) return;
    _tracks[index] = _tracks[index].copyWith(name: newName);
    notifyListeners();
    unawaited(TrackStorage.save(_tracks));
  }

  /// Replaces a track's points, pushing the previous points onto its undo
  /// stack so [undo] can restore them.
  void updateTrackPoints(String id, List<GpxPoint> newPoints) {
    final index = _tracks.indexWhere((t) => t.id == id);
    if (index == -1) return;
    final old = _tracks[index];
    _undoStacks.putIfAbsent(id, () => []).add(old.points);
    _tracks[index] = old.copyWith(points: newPoints);
    notifyListeners();
    unawaited(TrackStorage.save(_tracks));
  }

  bool canUndo(String id) => _undoStacks[id]?.isNotEmpty ?? false;

  void undo(String id) {
    final stack = _undoStacks[id];
    if (stack == null || stack.isEmpty) return;
    final index = _tracks.indexWhere((t) => t.id == id);
    if (index == -1) return;
    final previousPoints = stack.removeLast();
    _tracks[index] = _tracks[index].copyWith(points: previousPoints);
    notifyListeners();
    unawaited(TrackStorage.save(_tracks));
  }

  GpxTrack mergeTracks(
    List<String> ids, {
    required String newName,
    bool sortByTime = true,
  }) {
    final selected = ids.map(trackById).toList();
    final merged = TrackEditor.merge(
      selected,
      newName: newName,
      sortByTime: sortByTime,
    );
    _tracks.add(merged);
    notifyListeners();
    unawaited(TrackStorage.save(_tracks));
    return merged;
  }
}
