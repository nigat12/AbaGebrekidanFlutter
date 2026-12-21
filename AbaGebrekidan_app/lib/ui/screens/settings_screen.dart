import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../i18n/app_strings.dart';
import '../../services/ad_logger.dart';
import '../../services/notification_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

/// Settings: appearance, playback, OneSignal + Firebase push notification
/// subscriptions, LevelPlay ad preferences, storage housekeeping and app info.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final notif = context.watch<NotificationService>();
    final t = app.strings;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          t.navSettings,
          style: TextStyle(fontFamily: AppFonts.familyFor(t.navSettings)),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 40),
        children: [
          _Header(label: t.appearance, icon: Icons.palette_outlined),
          _Card(
            children: [
              _SettingBlock(
                title: t.themeMode,
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text(t.themeSystem, style: const TextStyle(fontSize: 11)),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text(t.themeLight, style: const TextStyle(fontSize: 11)),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text(t.themeDark, style: const TextStyle(fontSize: 11)),
                    ),
                  ],
                  selected: {app.themeMode},
                  onSelectionChanged: (value) => app.setThemeMode(value.first),
                ),
              ),
              const _CardDivider(),
              _SettingBlock(
                title: t.contentLanguage,
                subtitle: t.contentLanguageHint,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AppLanguage.values.map((language) {
                    final selected = app.language == language;
                    return ChoiceChip(
                      label: Text(
                        language.nativeLabel,
                        style: TextStyle(
                          fontFamily: language == AppLanguage.amharic
                              ? AppFonts.ethiopic
                              : AppFonts.latin,
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                        ),
                      ),
                      selected: selected,
                      onSelected: (_) => app.setLanguage(language),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),
          _Header(
            label: t.notificationsSection,
            icon: Icons.notifications_active_outlined,
          ),
          _Card(
            children: [
              _SwitchRow(
                title: t.pushNotifications,
                subtitle: t.pushNotificationsHint,
                value: notif.isSubscribed,
                onChanged: (v) => notif.setMasterSubscription(
                  v,
                  languageCode: app.language.code,
                ),
              ),
              if (notif.isSubscribed && notif.availableTopics.isNotEmpty) ...[
                const _CardDivider(),
                for (final topic in notif.availableTopics)
                  _SwitchRow(
                    title: app.text(topic.name),
                    subtitle: app.text(topic.description),
                    value: notif.isTopicEnabled(topic.id),
                    onChanged: (v) => notif.toggleTopic(
                      topic.id,
                      v,
                      languageCode: app.language.code,
                    ),
                  ),
              ],
            ],
          ),

          const SizedBox(height: 18),
          _Header(label: t.adPreferences, icon: Icons.campaign_outlined),
          _Card(
            children: [
              _SwitchRow(
                title: t.showAdsOnlyInEnglish,
                subtitle: t.showAdsOnlyInEnglishHint,
                value: app.adConfig.onlyInEnglish,
                onChanged: (value) {
                  AdLogger.info(
                    'Settings',
                    'User toggled showAdsOnlyInEnglish',
                    'onlyInEnglish=$value',
                  );
                  app.setAdsOnlyInEnglish(value);
                },
              ),
            ],
          ),

          const SizedBox(height: 18),
          _Header(label: t.playback, icon: Icons.play_circle_outline_rounded),
          _Card(
            children: [
              _SwitchRow(
                title: t.preferVideo,
                subtitle: t.preferVideoHint,
                value: app.preferVideo,
                onChanged: app.setPreferVideo,
              ),
              const _CardDivider(),
              _SwitchRow(
                title: t.autoResume,
                subtitle: t.autoResumeHint,
                value: app.autoResume,
                onChanged: app.setAutoResume,
              ),
              const _CardDivider(),
              _SwitchRow(
                title: t.wifiOnly,
                subtitle: t.wifiOnlyHint,
                value: app.wifiOnly,
                onChanged: app.setWifiOnly,
              ),
              const _CardDivider(),
              _SettingBlock(
                title: t.downloadQuality,
                child: Column(
                  children: [
                    RadioListTile<String>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: 'audio',
                      groupValue: app.downloadQuality,
                      title: Text(t.qualityAudio, style: const TextStyle(fontSize: 12.5)),
                      onChanged: (value) => app.setDownloadQuality(value ?? 'audio'),
                    ),
                    RadioListTile<String>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: 'video',
                      groupValue: app.downloadQuality,
                      title: Text(t.qualityVideo, style: const TextStyle(fontSize: 12.5)),
                      onChanged: (value) => app.setDownloadQuality(value ?? 'video'),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),
          _Header(label: t.storage, icon: Icons.sd_storage_outlined),
          _Card(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.download_done_rounded, size: 20),
                title: Text(t.totalStorage, style: const TextStyle(fontSize: 12.5)),
                trailing: Text(
                  '${app.downloads.length} · ${_bytes(app.totalDownloadBytes)}',
                  style: theme.textTheme.labelSmall,
                ),
              ),
              const _CardDivider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.history_rounded, size: 20, color: theme.colorScheme.error),
                title: Text(t.clearHistory, style: const TextStyle(fontSize: 12.5)),
                subtitle: Text(t.clearHistoryHint, style: const TextStyle(fontSize: 10)),
                onTap: () => _clearHistory(context, app),
              ),
              const _CardDivider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.delete_sweep_outlined,
                  size: 20,
                  color: theme.colorScheme.error,
                ),
                title: Text(t.clearAllDownloads, style: const TextStyle(fontSize: 12.5)),
                onTap: app.downloads.isEmpty ? null : () => app.removeAllDownloads(),
              ),
            ],
          ),

          const SizedBox(height: 18),
          _Header(label: t.about, icon: Icons.info_outline_rounded),
          _Card(
            children: [
              _SettingBlock(
                title: 'Aba Gebrekidan Sibkets',
                subtitle: t.aboutAppHint,
              ),
              const _CardDivider(),
              _KeyValueRow(label: t.version, value: app.payloadVersion),
            ],
          ),
        ],
      ),
    );
  }

  static String _bytes(int value) {
    if (value <= 0) return '0 MB';
    const units = ['B', 'KB', 'MB', 'GB'];
    var size = value.toDouble();
    var unit = 0;
    while (size >= 1024 && unit < units.length - 1) {
      size /= 1024;
      unit++;
    }
    return '${size.toStringAsFixed(size >= 100 ? 0 : 1)} ${units[unit]}';
  }

  Future<void> _clearHistory(BuildContext context, AppState app) async {
    final t = app.strings;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t.clearHistory),
        content: Text(t.clearHistoryConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(t.clear),
          ),
        ],
      ),
    );
    if (ok == true) await app.clearHistory();
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
      child: Row(
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 9.6,
                letterSpacing: 1.0,
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w800,
                fontFamily: AppFonts.familyFor(label),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }
}

class _CardDivider extends StatelessWidget {
  const _CardDivider();

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6),
  );
}

class _SettingBlock extends StatelessWidget {
  const _SettingBlock({required this.title, this.child, this.subtitle});

  final String title;
  final String? subtitle;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              fontFamily: AppFonts.familyFor(title),
            ),
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: Text(
                subtitle!,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 9.8,
                  height: 1.45,
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFamily: AppFonts.familyFor(subtitle!),
                ),
              ),
            ),
          if (child != null) ...[
            const SizedBox(height: 8),
            child!,
          ],
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 12.6,
                    fontWeight: FontWeight.w700,
                    fontFamily: AppFonts.familyFor(title),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 9.6,
                    height: 1.4,
                    color: theme.colorScheme.onSurfaceVariant,
                    fontFamily: AppFonts.familyFor(subtitle),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _KeyValueRow extends StatelessWidget {
  const _KeyValueRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Text(label, style: theme.textTheme.labelLarge?.copyWith(fontSize: 12)),
          const Spacer(),
          Text(
            value,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10.4,
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
