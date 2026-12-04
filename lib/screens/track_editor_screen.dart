import 'dart:convert';
import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../models/gpx_point.dart';
import '../models/gpx_track.dart';
import '../services/gpx_writer.dart';
import '../services/track_analyzer.dart';
import '../services/track_editor.dart';
import '../state/app_state.dart';
import '../utils/format_utils.dart';
import '../utils/geo_utils.dart';

class TrackEditorScreen extends StatefulWidget {
  final String trackId;

  const TrackEditorScreen({super.key, required this.trackId});

  @override
  State<TrackEditorScreen> createState() => _TrackEditorScreenState();
}

class _TrackEditorScreenState extends State<TrackEditorScreen> {
  RangeValues? _selectedRange;
  int? _highlightedIndex;
  // Local to this screen (and reset every time it's opened) rather than
  // shared app-wide — a threshold change made while looking at one track
  // must not silently affect every other track's anomaly count too.
  double _thresholdKmh = kDefaultAnomalySpeedThresholdKmh;

  RangeValues _rangeFor(int pointCount) {
    final maxIndex = (pointCount - 1).toDouble();
    final current = _selectedRange;
    if (current == null || current.end > maxIndex) {
      return RangeValues(0, maxIndex);
    }
    return current;
  }

  Future<void> _export(GpxTrack track) async {
    final xml = GpxWriter.writeSingle(track);
    // Strip only characters that are actually illegal in filenames — `\w` is
    // ASCII-only in Dart's regex, so it was silently mangling Turkish
    // letters like ğ/ş/ı/ö/ü/ç into underscores.
    final safeName = track.name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_').trim();
    final fileName = '${safeName.isEmpty ? 'track' : safeName}.gpx';
    final bytes = Uint8List.fromList(utf8.encode(xml));
    await Share.shareXFiles(
      [
        XFile.fromData(
          bytes,
          mimeType: 'application/gpx+xml',
          name: fileName,
        ),
      ],
      // XFile.fromData's `name` is a web-only affordance — on Android/iOS
      // the file has no real path yet, so share_plus can't derive a name
      // from it and falls back to a random one. fileNameOverrides is the
      // parameter share_plus actually honors on those platforms.
      fileNameOverrides: [fileName],
      text: track.name,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final appState = context.watch<AppState>();
    final trackExists = appState.tracks.any((t) => t.id == widget.trackId);
    if (!trackExists) {
      // The track was deleted (e.g. from the home screen list) while this
      // screen was open.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (Navigator.canPop(context)) Navigator.pop(context);
      });
      return const Scaffold(body: SizedBox.shrink());
    }

    final track = appState.trackById(widget.trackId);
    final points = track.points;
    final analysis = TrackAnalyzer.analyze(track, speedThresholdKmh: _thresholdKmh);
    final range = points.length > 1 ? _rangeFor(points.length) : null;
    final startIndex = range?.start.round() ?? 0;
    final endIndex = range?.end.round() ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(track.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo),
            tooltip: l10n.undoTooltip,
            onPressed: appState.canUndo(track.id)
                ? () {
                    appState.undo(track.id);
                    setState(() {
                      _selectedRange = null;
                      _highlightedIndex = null;
                    });
                  }
                : null,
          ),
          IconButton(
            icon: const Icon(Icons.ios_share),
            tooltip: l10n.exportTooltip,
            onPressed: points.isEmpty ? null : () => _export(track),
          ),
        ],
      ),
      body: points.isEmpty
          ? Center(child: Text(l10n.noPointsLeft))
          : Column(
              children: [
                _StatsBar(stats: analysis.stats),
                Expanded(
                  flex: 3,
                  child: _TrackMap(
                    points: points,
                    anomalyIndices: analysis.anomalyIndices,
                    startIndex: startIndex,
                    endIndex: endIndex,
                    highlightedIndex: _highlightedIndex,
                    onPointSelected: (i) => setState(() => _highlightedIndex = i),
                  ),
                ),
                if (points.length > 2)
                  Expanded(
                    flex: 2,
                    child: _SpeedChart(
                      metrics: analysis.metrics,
                      anomalyIndices: analysis.anomalyIndices,
                      highlightedIndex: _highlightedIndex,
                      onPointSelected: (i) => setState(() => _highlightedIndex = i),
                    ),
                  ),
                _EditorControls(
                  track: track,
                  appState: appState,
                  analysis: analysis,
                  range: range ?? const RangeValues(0, 0),
                  highlightedIndex: _highlightedIndex,
                  thresholdKmh: _thresholdKmh,
                  onThresholdChanged: (v) => setState(() => _thresholdKmh = v),
                  onRangeChanged: (v) => setState(() => _selectedRange = v),
                  onAfterEdit: () => setState(() {
                    _selectedRange = null;
                    _highlightedIndex = null;
                  }),
                ),
              ],
            ),
    );
  }
}

class _StatsBar extends StatelessWidget {
  final TrackStats stats;

  const _StatsBar({required this.stats});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final anomalyColor = stats.anomalyCount > 0 ? Colors.red : Colors.green;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          _Stat(label: l10n.statDistance, value: formatDistance(stats.totalDistanceMeters)),
          _Stat(
            label: l10n.statDuration,
            value: formatDuration(
              stats.totalDuration,
              hourAbbr: l10n.durationHourAbbr,
              minuteAbbr: l10n.durationMinuteAbbr,
              secondAbbr: l10n.durationSecondAbbr,
            ),
          ),
          _Stat(
            label: l10n.statAvgSpeed,
            value: formatSpeed(stats.avgSpeedKmh, unit: l10n.speedUnit),
          ),
          _Stat(
            label: l10n.statMaxSpeed,
            value: formatSpeed(stats.maxSpeedKmh, unit: l10n.speedUnit),
          ),
          _Stat(label: l10n.statPoints, value: '${stats.pointCount}'),
          _Stat(label: l10n.statAnomaly, value: '${stats.anomalyCount}', valueColor: anomalyColor),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _Stat({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: valueColor),
        ),
      ],
    );
  }
}

class _TrackMap extends StatelessWidget {
  final List<GpxPoint> points;
  final List<int> anomalyIndices;
  final int startIndex;
  final int endIndex;
  final int? highlightedIndex;
  final ValueChanged<int>? onPointSelected;

  const _TrackMap({
    required this.points,
    required this.anomalyIndices,
    required this.startIndex,
    required this.endIndex,
    this.highlightedIndex,
    this.onPointSelected,
  });

  int _nearestPointIndex(LatLng tapped) {
    var bestIndex = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < points.length; i++) {
      final d = haversineMeters(points[i].lat, points[i].lon, tapped.latitude, tapped.longitude);
      if (d < bestDistance) {
        bestDistance = d;
        bestIndex = i;
      }
    }
    return bestIndex;
  }

  @override
  Widget build(BuildContext context) {
    final latLngs = [for (final p in points) LatLng(p.lat, p.lon)];
    final selectedLatLngs = latLngs.sublist(startIndex, endIndex + 1);
    final bounds = LatLngBounds.fromPoints(latLngs);
    final highlighted = highlightedIndex;

    return FlutterMap(
      options: MapOptions(
        initialCameraFit: CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(24)),
        onTap: onPointSelected == null
            ? null
            : (_, point) => onPointSelected!(_nearestPointIndex(point)),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.gpxedit.gpx_edit_app',
        ),
        PolylineLayer(
          polylines: [
            Polyline(points: latLngs, strokeWidth: 3, color: Colors.blueGrey),
            Polyline(points: selectedLatLngs, strokeWidth: 4, color: Colors.blue),
          ],
        ),
        CircleLayer(
          circles: [
            for (final i in anomalyIndices) CircleMarker(point: latLngs[i], radius: 5, color: Colors.red),
          ],
        ),
        if (highlighted != null && highlighted >= 0 && highlighted < latLngs.length)
          CircleLayer(
            circles: [
              CircleMarker(
                point: latLngs[highlighted],
                radius: 9,
                color: Colors.orange,
                borderColor: Colors.white,
                borderStrokeWidth: 2,
              ),
            ],
          ),
      ],
    );
  }
}

class _SpeedChart extends StatelessWidget {
  final List<PointMetric> metrics;
  final List<int> anomalyIndices;
  final int? highlightedIndex;
  final ValueChanged<int>? onPointSelected;

  const _SpeedChart({
    required this.metrics,
    required this.anomalyIndices,
    this.highlightedIndex,
    this.onPointSelected,
  });

  @override
  Widget build(BuildContext context) {
    final anomalySet = anomalyIndices.toSet();
    final spots = <FlSpot>[
      for (final m in metrics)
        if (m.speedKmh != null) FlSpot(m.index.toDouble(), m.speedKmh!),
    ];
    if (spots.isEmpty) {
      return Center(child: Text(AppLocalizations.of(context).chartNeedsTimestamp));
    }
    final highlighted = highlightedIndex;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 16, 4),
      child: LineChart(
        LineChartData(
          titlesData: const FlTitlesData(
            topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
          ),
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            enabled: true,
            touchCallback: onPointSelected == null
                ? null
                : (event, response) {
                    final isDragOrTap =
                        event is FlTapUpEvent ||
                        event is FlPanUpdateEvent ||
                        event is FlPanDownEvent ||
                        event is FlLongPressMoveUpdate;
                    final touchedSpots = response?.lineBarSpots;
                    if (isDragOrTap && touchedSpots != null && touchedSpots.isNotEmpty) {
                      onPointSelected!(touchedSpots.first.x.round());
                    }
                  },
          ),
          extraLinesData: highlighted == null
              ? const ExtraLinesData()
              : ExtraLinesData(
                  verticalLines: [
                    VerticalLine(x: highlighted.toDouble(), color: Colors.orange, strokeWidth: 2, dashArray: [4, 3]),
                  ],
                ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: false,
              barWidth: 2,
              color: Colors.blue,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, bar, index) {
                  final isAnomaly = anomalySet.contains(spot.x.round());
                  return FlDotCirclePainter(
                    radius: isAnomaly ? 4 : 1.5,
                    color: isAnomaly ? Colors.red : Colors.blue,
                  );
                },
              ),
              belowBarData: BarAreaData(show: true, color: Colors.blue.withValues(alpha: 0.1)),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorControls extends StatelessWidget {
  final GpxTrack track;
  final AppState appState;
  final TrackAnalysis analysis;
  final RangeValues range;
  final int? highlightedIndex;
  final double thresholdKmh;
  final ValueChanged<double> onThresholdChanged;
  final ValueChanged<RangeValues> onRangeChanged;
  final VoidCallback onAfterEdit;

  const _EditorControls({
    required this.track,
    required this.appState,
    required this.analysis,
    required this.range,
    required this.highlightedIndex,
    required this.thresholdKmh,
    required this.onThresholdChanged,
    required this.onRangeChanged,
    required this.onAfterEdit,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pointCount = track.points.length;
    final maxIndex = (pointCount - 1).toDouble();
    final canSelectRange = pointCount > 1;
    final startIndex = range.start.round();
    final endIndex = range.end.round();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canSelectRange) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.selectedRangeLabel(startIndex, endIndex, endIndex - startIndex + 1),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            RangeSlider(
              min: 0,
              max: maxIndex,
              divisions: maxIndex > 0 ? maxIndex.round() : null,
              values: range,
              labels: RangeLabels('#$startIndex', '#$endIndex'),
              onChanged: onRangeChanged,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton.filledTonal(
                  icon: const Icon(Icons.content_cut),
                  tooltip: l10n.deleteRangeAction,
                  onPressed: () {
                    final edited = TrackEditor.deleteRange(track, startIndex, endIndex);
                    appState.updateTrackPoints(track.id, edited.points);
                    onAfterEdit();
                  },
                ),
                IconButton.filledTonal(
                  icon: const Icon(Icons.crop),
                  tooltip: l10n.keepRangeAction,
                  onPressed: () {
                    final edited = TrackEditor.keepRange(track, startIndex, endIndex);
                    appState.updateTrackPoints(track.id, edited.points);
                    onAfterEdit();
                  },
                ),
                IconButton.filledTonal(
                  icon: const Icon(Icons.first_page),
                  tooltip: l10n.deleteBeforePointAction,
                  onPressed: highlightedIndex == null
                      ? null
                      : () {
                          final edited = TrackEditor.keepRange(track, highlightedIndex!, pointCount - 1);
                          appState.updateTrackPoints(track.id, edited.points);
                          onAfterEdit();
                        },
                ),
                IconButton.filledTonal(
                  icon: const Icon(Icons.last_page),
                  tooltip: l10n.deleteAfterPointAction,
                  onPressed: highlightedIndex == null
                      ? null
                      : () {
                          final edited = TrackEditor.keepRange(track, 0, highlightedIndex!);
                          appState.updateTrackPoints(track.id, edited.points);
                          onAfterEdit();
                        },
                ),
                IconButton.filledTonal(
                  icon: const Icon(Icons.remove_circle_outline),
                  tooltip: l10n.deleteThisPointAction,
                  onPressed: highlightedIndex == null
                      ? null
                      : () {
                          final edited = TrackEditor.removeIndices(track, [highlightedIndex!]);
                          appState.updateTrackPoints(track.id, edited.points);
                          onAfterEdit();
                        },
                ),
              ],
            ),
            const Divider(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.auto_fix_high),
                  label: Text(l10n.removeAnomaliesAction(analysis.stats.anomalyCount)),
                  onPressed: analysis.stats.anomalyCount == 0
                      ? null
                      : () {
                          final cleaned = TrackEditor.removeAllAnomalies(
                            track,
                            speedThresholdKmh: thresholdKmh,
                          );
                          appState.updateTrackPoints(track.id, cleaned.points);
                          onAfterEdit();
                        },
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.speed, size: 18),
              const SizedBox(width: 8),
              Text(l10n.thresholdLabel(thresholdKmh.round())),
              Expanded(
                child: Slider(
                  min: 30,
                  max: 400,
                  divisions: 37,
                  value: thresholdKmh,
                  onChanged: onThresholdChanged,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
