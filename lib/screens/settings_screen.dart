import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../state/locale_controller.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final localeController = context.watch<LocaleController>();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        children: [
          _SectionHeader(l10n.languageSectionTitle),
          RadioGroup<Locale?>(
            groupValue: localeController.locale,
            onChanged: (value) => context.read<LocaleController>().setLocale(value),
            child: Column(
              children: [
                RadioListTile<Locale?>(
                  title: Text(l10n.languageSystem),
                  value: null,
                ),
                RadioListTile<Locale?>(
                  title: Text(l10n.languageTurkish),
                  value: const Locale('tr'),
                ),
                RadioListTile<Locale?>(
                  title: Text(l10n.languageEnglish),
                  value: const Locale('en'),
                ),
                RadioListTile<Locale?>(
                  title: Text(l10n.languageGerman),
                  value: const Locale('de'),
                ),
              ],
            ),
          ),
          const Divider(height: 32),
          _SectionHeader(l10n.changelogSectionTitle),
          _ChangelogEntry(version: '1.0.18', text: l10n.changelogV1018),
          _ChangelogEntry(version: '1.0.17', text: l10n.changelogV1017),
          _ChangelogEntry(version: '1.0.16', text: l10n.changelogV1016),
          _ChangelogEntry(version: '1.0.15', text: l10n.changelogV1015),
          _ChangelogEntry(version: '1.0.14', text: l10n.changelogV1014),
          _ChangelogEntry(version: '1.0.13', text: l10n.changelogV1013),
          _ChangelogEntry(version: '1.0.12', text: l10n.changelogV1012),
          _ChangelogEntry(version: '1.0.11', text: l10n.changelogV1011),
          _ChangelogEntry(version: '1.0.10', text: l10n.changelogV1010),
          _ChangelogEntry(version: '1.0.9', text: l10n.changelogV109),
          _ChangelogEntry(version: '1.0.8', text: l10n.changelogV108),
          _ChangelogEntry(version: '1.0.7', text: l10n.changelogV107),
          _ChangelogEntry(version: '1.0.6', text: l10n.changelogV106),
          _ChangelogEntry(version: '1.0.5', text: l10n.changelogV105),
          _ChangelogEntry(version: '1.0.4', text: l10n.changelogV104),
          _ChangelogEntry(version: '1.0.3', text: l10n.changelogV103),
          _ChangelogEntry(version: '1.0.2', text: l10n.changelogV102),
          _ChangelogEntry(version: '1.0.1', text: l10n.changelogV101),
          _ChangelogEntry(version: '1.0.0', text: l10n.changelogV100),
          const Divider(height: 32),
          _SectionHeader(l10n.aboutSectionTitle),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) {
              final version = snapshot.data?.version;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(version == null ? l10n.versionUnknown : l10n.versionLabel(version)),
                    const SizedBox(height: 4),
                    Text(l10n.developerLabel('Ali Dinçer')),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

class _ChangelogEntry extends StatelessWidget {
  final String version;
  final String text;

  const _ChangelogEntry({required this.version, required this.text});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      leading: CircleAvatar(radius: 14, child: Text(version.split('.').last, style: const TextStyle(fontSize: 12))),
      title: Text('v$version'),
      subtitle: Text(text),
    );
  }
}
