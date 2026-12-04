import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../models/gpx_track.dart';
import '../services/apk_installer.dart';
import '../services/file_intent_service.dart';
import '../services/gpx_parser.dart';
import '../services/gpx_writer.dart';
import '../services/track_analyzer.dart';
import '../services/track_editor.dart';
import '../services/update_checker.dart';
import '../state/app_state.dart';
import '../utils/format_utils.dart';
import 'help_screen.dart';
import 'settings_screen.dart';
import 'track_editor_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Set<String> _selected = {};
  ReleaseInfo? _availableUpdate;
  bool _isUpdating = false;
  StreamSubscription<OpenedGpxFile>? _openedFileSub;
  bool get _selectionMode => _selected.isNotEmpty;

  @override
  void initState() {
    super.initState();
    // Sideloaded APKs have no store to auto-update from, so check GitHub
    // Releases ourselves. Not meaningful on web, which is already always
    // the latest deploy.
    if (!kIsWeb) _checkForUpdate();
    // Handles the app being opened directly on a .gpx file — "Open with"
    // from a file manager, a browser download, another app's share sheet,
    // etc. (see AndroidManifest.xml + MainActivity.kt). Not applicable on
    // web, which has no such file-association intents.
    if (!kIsWeb) _listenForOpenedFiles();
  }

  void _listenForOpenedFiles() {
    FileIntentService.consumeInitialFile().then(_importOpenedFile);
    _openedFileSub = FileIntentService.onFileOpened.listen(_importOpenedFile);
  }

  Future<void> _importOpenedFile(OpenedGpxFile? file) async {
    if (file == null) return;
    final appState = context.read<AppState>();
    // Wait for any previously saved tracks to finish restoring first, so
    // this doesn't race `AppState._loadPersisted` and get overwritten.
    await appState.ready;
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final fileName = file.name ?? 'route.gpx';
    try {
      final content = utf8.decode(file.bytes, allowMalformed: true);
      final imported = GpxParser.parse(content, sourceFileName: fileName);
      appState.addTracks(imported);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.importedCount(imported.length))),
      );
      // A single imported track almost always means the user tapped one
      // specific route to look at — jump straight into its editor instead
      // of leaving them to find it in the list.
      if (imported.length == 1) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => TrackEditorScreen(trackId: imported.first.id)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.someFilesFailed('$fileName: $e'))),
      );
    }
  }

  @override
  void dispose() {
    _openedFileSub?.cancel();
    super.dispose();
  }

  Future<void> _checkForUpdate() async {
    final info = await PackageInfo.fromPlatform();
    final release = await UpdateChecker.fetchLatestRelease();
    if (release == null || !mounted) return;
    if (UpdateChecker.isNewer(info.version, release.version)) {
      setState(() => _availableUpdate = release);
    }
  }

  /// Downloads the APK inside the app and hands it straight to the system
  /// package installer, so updating feels the same as any other installed
  /// app (native "install this update?" dialog) instead of leaving the app
  /// to download in a browser — which also risked reusing a stale cached
  /// download since every release shares the same asset filename.
  Future<void> _openUpdateLink() async {
    final release = _availableUpdate;
    if (release == null || _isUpdating) return;
    final l10n = AppLocalizations.of(context);
    final apkUrl = release.apkDownloadUrl;
    if (apkUrl == null) {
      // No direct APK asset found on the release — fall back to the
      // release page in a browser rather than doing nothing.
      await launchUrl(Uri.parse(release.releaseUrl), mode: LaunchMode.externalApplication);
      return;
    }

    setState(() => _isUpdating = true);
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.updateDownloading), duration: const Duration(minutes: 2)),
    );
    try {
      await downloadAndInstallApk(apkUrl);
    } catch (e) {
      if (mounted) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(SnackBar(content: Text(l10n.updateDownloadFailed(e.toString()))));
      }
      return;
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
    if (mounted) messenger.hideCurrentSnackBar();
  }

  Future<void> _importFiles() async {
    final l10n = AppLocalizations.of(context);
    final result = await FilePicker.pickFiles(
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
        SnackBar(content: Text(l10n.someFilesFailed(errors.join('\n')))),
      );
    } else if (imported.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.importedCount(imported.length))),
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

  Future<void> _deleteSelected(AppState appState) async {
    final l10n = AppLocalizations.of(context);
    final count = _selected.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteSelectedConfirmTitle),
        content: Text(l10n.deleteSelectedConfirmBody(count)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.deleteMenuItem),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    appState.removeTracks(_selected);
    setState(() => _selected.clear());
  }

  Future<void> _mergeSelected(AppState appState) async {
    final l10n = AppLocalizations.of(context);
    final nameController = TextEditingController(text: l10n.mergeDefaultName);
    var sortByTime = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(l10n.mergeDialogTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(labelText: l10n.mergeNameLabel),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.mergeSortByTimeTitle),
                subtitle: Text(l10n.mergeSortByTimeSubtitle),
                value: sortByTime,
                onChanged: (v) => setDialogState(() => sortByTime = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.mergeAction),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    appState.mergeTracks(
      _selected.toList(),
      newName: nameController.text.trim().isEmpty ? l10n.mergeDefaultName : nameController.text.trim(),
      sortByTime: sortByTime,
    );
    setState(() => _selected.clear());
  }

  Future<void> _handleSplitByDay(AppState appState, GpxTrack track) async {
    final l10n = AppLocalizations.of(context);
    final parts = TrackEditor.splitByDay(track);
    if (parts.length <= 1) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.splitByDayMenuItem),
          content: Text(l10n.splitByDaySingleDayMessage),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.close),
            ),
          ],
        ),
      );
      return;
    }

    // Parts are already named with a `_dd.MM.yyyy` day suffix in
    // [TrackEditor.splitByDay] (used both in the list and when exporting).

    final choice = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.splitByDayChoiceTitle),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'save'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(l10n.splitByDaySaveOption),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'splitHere'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(l10n.splitByDaySplitHereOption),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'splitAndSave'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(l10n.splitByDaySplitAndSaveOption),
            ),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;

    final addToList = choice == 'splitHere' || choice == 'splitAndSave';
    final saveFiles = choice == 'save' || choice == 'splitAndSave';

    if (addToList) {
      appState.addTracks(parts);
    }
    if (saveFiles) {
      await _exportTracksAsGpx(parts);
    }
    if (!mounted) return;

    final message = switch (choice) {
      'save' => l10n.splitByDaySavedMessage(parts.length),
      'splitAndSave' => l10n.splitByDaySplitAndSavedMessage(parts.length),
      _ => l10n.splitByDayResultMessage(parts.length),
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Same export path as the editor's share button: opens the system share
  /// sheet so the user can save the GPX files to Downloads, Drive, etc.
  Future<void> _exportTracksAsGpx(List<GpxTrack> tracks) async {
    if (tracks.isEmpty) return;
    final files = <XFile>[];
    final names = <String>[];
    for (final track in tracks) {
      final xml = GpxWriter.writeSingle(track);
      final safeName = track.name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_').trim();
      final fileName = '${safeName.isEmpty ? 'track' : safeName}.gpx';
      names.add(fileName);
      files.add(
        XFile.fromData(
          Uint8List.fromList(utf8.encode(xml)),
          mimeType: 'application/gpx+xml',
          name: fileName,
        ),
      );
    }
    await Share.shareXFiles(
      files,
      fileNameOverrides: names,
      text: tracks.length == 1 ? tracks.first.name : tracks.map((t) => t.name).join(', '),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final appState = context.watch<AppState>();
    final tracks = appState.tracks;

    return Scaffold(
      appBar: AppBar(
        title: Text(_selectionMode ? l10n.navSelectedCount(_selected.length) : l10n.appTitle),
        leading: _selectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _selected.clear()),
              )
            : null,
        actions: [
          if (_selectionMode)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.deleteSelectedTooltip,
              onPressed: () => _deleteSelected(appState),
            )
          else ...[
            IconButton(
              icon: const Icon(Icons.help_outline),
              tooltip: l10n.helpTooltip,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HelpScreen()),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: l10n.settingsTooltip,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ),
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          if (_availableUpdate != null)
            _UpdateBanner(
              release: _availableUpdate!,
              isUpdating: _isUpdating,
              onUpdate: _openUpdateLink,
              onDismiss: () => setState(() => _availableUpdate = null),
            ),
          Expanded(
            child: !appState.isLoaded
                ? const Center(child: CircularProgressIndicator())
                : tracks.isEmpty
                ? const _EmptyState()
                : ListView.builder(
                    itemCount: tracks.length,
                    itemBuilder: (context, index) {
                      final track = tracks[index];
                      // Uses the default anomaly threshold — each track's
                      // editor screen has its own adjustable threshold that
                      // doesn't leak back into this list.
                      final analysis = TrackAnalyzer.analyze(track);
                      final selected = _selected.contains(track.id);
                      final summary = l10n.trackSummary(
                        track.points.length,
                        formatDistance(analysis.stats.totalDistanceMeters),
                        formatDuration(
                          analysis.stats.totalDuration,
                          hourAbbr: l10n.durationHourAbbr,
                          minuteAbbr: l10n.durationMinuteAbbr,
                          secondAbbr: l10n.durationSecondAbbr,
                        ),
                      );
                      final anomalySuffix = analysis.stats.anomalyCount > 0
                          ? l10n.trackSummaryAnomalySuffix(analysis.stats.anomalyCount)
                          : '';
                      return ListTile(
                        selected: selected,
                        leading: _selectionMode
                            ? Checkbox(value: selected, onChanged: (_) => _toggleSelected(track.id))
                            : const CircleAvatar(child: Icon(Icons.route)),
                        title: Text(track.name),
                        subtitle: Text('$summary$anomalySuffix'),
                        trailing: _selectionMode
                            ? null
                            : PopupMenuButton<String>(
                                onSelected: (value) async {
                                  if (value == 'delete') {
                                    appState.removeTrack(track.id);
                                  } else if (value == 'splitDay') {
                                    await _handleSplitByDay(appState, track);
                                  } else if (value == 'rename') {
                                    final controller = TextEditingController(text: track.name);
                                    final newName = await showDialog<String>(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: Text(l10n.renameDialogTitle),
                                        content: TextField(controller: controller, autofocus: true),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(context),
                                            child: Text(l10n.cancel),
                                          ),
                                          FilledButton(
                                            onPressed: () => Navigator.pop(context, controller.text),
                                            child: Text(l10n.save),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (newName != null && newName.trim().isNotEmpty) {
                                      appState.renameTrack(track.id, newName.trim());
                                    }
                                  }
                                },
                                itemBuilder: (context) => [
                                  PopupMenuItem(value: 'rename', child: Text(l10n.renameMenuItem)),
                                  PopupMenuItem(value: 'splitDay', child: Text(l10n.splitByDayMenuItem)),
                                  PopupMenuItem(value: 'delete', child: Text(l10n.deleteMenuItem)),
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
          ),
        ],
      ),
      floatingActionButton: _selectionMode
          ? FloatingActionButton.extended(
              onPressed: _selected.length >= 2 ? () => _mergeSelected(appState) : null,
              icon: const Icon(Icons.merge_type),
              label: Text(l10n.mergeAction),
            )
          : FloatingActionButton(
              onPressed: _importFiles,
              tooltip: l10n.importTooltip,
              child: const Icon(Icons.add),
            ),
    );
  }
}

class _UpdateBanner extends StatelessWidget {
  final ReleaseInfo release;
  final bool isUpdating;
  final VoidCallback onUpdate;
  final VoidCallback onDismiss;

  const _UpdateBanner({
    required this.release,
    required this.isUpdating,
    required this.onUpdate,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onContainerColor = Theme.of(context).colorScheme.onPrimaryContainer;
    return Material(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.system_update, color: onContainerColor),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n.updateAvailable(release.version),
                style: TextStyle(color: onContainerColor),
              ),
            ),
            if (isUpdating)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: onContainerColor),
                ),
              )
            else
              TextButton(onPressed: onUpdate, child: Text(l10n.updateAction)),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: l10n.dismissTooltip,
              onPressed: isUpdating ? null : onDismiss,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined, size: 64, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              l10n.emptyStateTitle,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(l10n.emptyStateBody, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
