import 'package:flutter/foundation.dart';

import '../models/gpx_point.dart';
import '../models/gpx_track.dart';
import '../services/track_analyzer.dart';
import '../services/track_editor.dart';

/// Holds every imported/edited [GpxTrack] plus a small per-track undo
/// history. This is the single source of truth the UI reads from and
/// mutates through.
class AppState extends ChangeNotifier {
  final List<GpxTrack> _tracks = [];
  final Map<String, List<List<GpxPoint>>> _undoStacks = {};

  double anomalySpeedThresholdKmh = kDefaultAnomalySpeedThresholdKmh;

  List<GpxTrack> get tracks => List.unmodifiable(_tracks);

  GpxTrack trackById(String id) => _tracks.firstWhere((t) => t.id == id);

  void addTracks(List<GpxTrack> newTracks) {
    _tracks.addAll(newTracks);
    notifyListeners();
  }

  void removeTrack(String id) {
    _tracks.removeWhere((t) => t.id == id);
    _undoStacks.remove(id);
    notifyListeners();
  }

  void renameTrack(String id, String newName) {
    final index = _tracks.indexWhere((t) => t.id == id);
    if (index == -1) return;
    _tracks[index] = _tracks[index].copyWith(name: newName);
    notifyListeners();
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
  }

  GpxTrack mergeTracks(List<String> ids, {required String newName, bool sortByTime = true}) {
    final selected = ids.map(trackById).toList();
    final merged = TrackEditor.merge(selected, newName: newName, sortByTime: sortByTime);
    _tracks.add(merged);
    notifyListeners();
    return merged;
  }

  void setAnomalyThreshold(double kmh) {
    anomalySpeedThresholdKmh = kmh;
    notifyListeners();
  }
}
