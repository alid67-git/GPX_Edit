import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final sections = [
      (l10n.helpImportTitle, l10n.helpImportBody, Icons.file_open),
      (l10n.helpAnomalyTitle, l10n.helpAnomalyBody, Icons.auto_fix_high),
      (l10n.helpCutTitle, l10n.helpCutBody, Icons.content_cut),
      (l10n.helpSyncTitle, l10n.helpSyncBody, Icons.sync_alt),
      (l10n.helpMergeTitle, l10n.helpMergeBody, Icons.merge_type),
      (l10n.helpUndoExportTitle, l10n.helpUndoExportBody, Icons.undo),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.helpTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.helpIntro, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 16),
          for (final (title, body, icon) in sections)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 6),
                          Text(body),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
