import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/gpx_track.dart';
import '../services/gpx_parser.dart';
import '../services/track_analyzer.dart';
import '../state/app_state.dart';
import '../utils/format_utils.dart';
import 'track_editor_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Set<String> _selected = {};
  bool get _selectionMode => _selected.isNotEmpty;

  Future<void> _importFiles() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['gpx'],
      allowMultiple: true,
      withData: true,
    );
    if (result == null || !mounted) return;

    final appState = context.read<AppState>();
    final errors = <String>[];
    final imported = <GpxTrack>[];

    for (final file in result.files) {
      if (file.bytes == null) continue;
      try {
        final content = utf8.decode(file.bytes!, allowMalformed: true);
        imported.addAll(GpxParser.parse(content, sourceFileName: file.name));
      } catch (e) {
        errors.add('${file.name}: $e');
      }
    }

    if (imported.isNotEmpty) appState.addTracks(imported);

    if (!mounted) return;
    if (errors.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bazı dosyalar okunamadı:\n${errors.join('\n')}')),
      );
    } else if (imported.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${imported.length} iz içeri aktarıldı.')),
      );
    }
  }

  void _toggleSelected(String id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else {
        _selected.add(id);
      }
    });
  }

  Future<void> _mergeSelected(AppState appState) async {
    final nameController = TextEditingController(text: 'Birleştirilmiş İz');
    var sortByTime = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('İzleri birleştir'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Yeni izin adı'),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Zamana göre sırala'),
                subtitle: const Text('Kapalıysa dosyalar seçim sırasıyla art arda eklenir.'),
                value: sortByTime,
                onChanged: (v) => setDialogState(() => sortByTime = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Birleştir')),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    appState.mergeTracks(
      _selected.toList(),
      newName: nameController.text.trim().isEmpty ? 'Birleştirilmiş İz' : nameController.text.trim(),
      sortByTime: sortByTime,
    );
    setState(() => _selected.clear());
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final tracks = appState.tracks;

    return Scaffold(
      appBar: AppBar(
        title: Text(_selectionMode ? '${_selected.length} seçildi' : 'GPX Editör'),
        leading: _selectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _selected.clear()),
              )
            : null,
        actions: [
          IconButton(
            icon: const Icon(Icons.file_open),
            tooltip: 'GPX dosyası içeri aktar',
            onPressed: _importFiles,
          ),
        ],
      ),
      body: tracks.isEmpty
          ? const _EmptyState()
          : ListView.builder(
              itemCount: tracks.length,
              itemBuilder: (context, index) {
                final track = tracks[index];
                final analysis = TrackAnalyzer.analyze(
                  track,
                  speedThresholdKmh: appState.anomalySpeedThresholdKmh,
                );
                final selected = _selected.contains(track.id);
                return ListTile(
                  selected: selected,
                  leading: _selectionMode
                      ? Checkbox(value: selected, onChanged: (_) => _toggleSelected(track.id))
                      : const CircleAvatar(child: Icon(Icons.route)),
                  title: Text(track.name),
                  subtitle: Text(
                    '${track.points.length} nokta · ${formatDistance(analysis.stats.totalDistanceMeters)} · '
                    '${formatDuration(analysis.stats.totalDuration)}'
                    '${analysis.stats.anomalyCount > 0 ? ' · ⚠ ${analysis.stats.anomalyCount} anomali' : ''}',
                  ),
                  trailing: _selectionMode
                      ? null
                      : PopupMenuButton<String>(
                          onSelected: (value) async {
                            if (value == 'delete') {
                              appState.removeTrack(track.id);
                            } else if (value == 'rename') {
                              final controller = TextEditingController(text: track.name);
                              final newName = await showDialog<String>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Yeniden adlandır'),
                                  content: TextField(controller: controller, autofocus: true),
                                  actions: [
                                    TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('İptal')),
                                    FilledButton(
                                        onPressed: () => Navigator.pop(context, controller.text),
                                        child: const Text('Kaydet')),
                                  ],
                                ),
                              );
                              if (newName != null && newName.trim().isNotEmpty) {
                                appState.renameTrack(track.id, newName.trim());
                              }
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'rename', child: Text('Yeniden adlandır')),
                            PopupMenuItem(value: 'delete', child: Text('Sil')),
                          ],
                        ),
                  onLongPress: () => _toggleSelected(track.id),
                  onTap: () {
                    if (_selectionMode) {
                      _toggleSelected(track.id);
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => TrackEditorScreen(trackId: track.id)),
                      );
                    }
                  },
                );
              },
            ),
      floatingActionButton: _selectionMode
          ? FloatingActionButton.extended(
              onPressed: _selected.length >= 2 ? () => _mergeSelected(appState) : null,
              icon: const Icon(Icons.merge_type),
              label: const Text('Birleştir'),
            )
          : FloatingActionButton(
              onPressed: _importFiles,
              tooltip: 'GPX dosyası içeri aktar',
              child: const Icon(Icons.add),
            ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined, size: 64, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            const Text(
              'Henüz GPX dosyası eklenmedi',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Sağ üstteki veya alttaki + butonuyla bir veya birden fazla .gpx dosyası içeri aktarabilirsin. '
              'Bir izi uzun basarak seçip birden fazla izi birleştirebilirsin.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
