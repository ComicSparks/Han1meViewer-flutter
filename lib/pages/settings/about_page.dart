import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../../core/app_update.dart';
import '../../core/crash_log.dart';
import '../../core/errors.dart';
import '../../core/nav.dart';
import '../../core/prefs.dart';
import '../../core/pro.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/me_style.dart';
import '../pro/pro_page.dart';

class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((p) {
      if (mounted) setState(() => _version = '${p.version} (${p.buildNumber})');
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final pro = Colors.orange.shade700;
    return Scaffold(
      appBar: AppBar(title: Text(l.about)),
      body: SignalBuilder(
        builder: (context) => ListView(
          padding: EdgeInsets.only(bottom: 32 + MediaQuery.paddingOf(context).bottom),
          children: [
            const SizedBox(height: 8),
            MeCardGroup(
              children: [
                MeRow(
                  icon: Icons.info_outline,
                  color: muted,
                  label: l.appName,
                  value: _version.isEmpty ? null : _version,
                  chevron: false,
                ),
                MeRow(
                  icon: Icons.bug_report_outlined,
                  color: accent,
                  label: l.exportLog,
                  subtitle: l.exportLogHint,
                  onTap: () async {
                    final file = CrashLog.file;
                    if (file == null) {
                      toast(context, l.exportLogEmpty);
                      return;
                    }
                    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], title: l.exportLog));
                  },
                ),
                MeRow(
                  icon: Icons.system_update_alt,
                  color: accent,
                  label: l.checkUpdate,
                  badge: AppUpdate.showDot ? const Badge(child: SizedBox(width: 8, height: 8)) : null,
                  onTap: () async {
                    toast(context, l.checkingUpdate);
                    await AppUpdate.refresh();
                    if (!context.mounted) return;
                    if (AppUpdate.latest.value == null) {
                      toast(context, l.alreadyLatest);
                      return;
                    }
                    await AppUpdate.present(context, manual: true);
                  },
                ),
                MeSwitchRow(
                  icon: Icons.notifications_outlined,
                  color: Pro.isPro ? accent : pro,
                  label: l.updateRemind,
                  subtitle: l.updateRemindHint,
                  value: Pro.isPro ? Prefs.updateRemind.signal.value : true,
                  onChanged: (_) {
                    if (!Pro.isPro) {
                      toast(context, l.needPro);
                      push(context, const ProPage());
                      return;
                    }
                    Prefs.updateRemind.value = !Prefs.updateRemind.value;
                  },
                ),
                MeSwitchRow(
                  icon: Icons.campaign_outlined,
                  color: Pro.isPro ? accent : pro,
                  label: _hideAnnouncementTitle(context),
                  value: Pro.isPro && Prefs.hideAnnouncement.signal.value,
                  onChanged: (_) {
                    if (!Pro.isPro) {
                      toast(context, l.needPro);
                      push(context, const ProPage());
                      return;
                    }
                    Prefs.hideAnnouncement.value = !Prefs.hideAnnouncement.value;
                  },
                ),
                if (AppUpdate.latest.value != null)
                  MeRow(
                    icon: Icons.new_releases_outlined,
                    color: accent,
                    label: l.newVersionFound(AppUpdate.latest.value!),
                    subtitle: AppUpdate.changeLog.value.isEmpty ? l.downloadUpdate : AppUpdate.changeLog.value,
                    onTap: AppUpdate.openDownload,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _hideAnnouncementTitle(BuildContext context) {
  final locale = Localizations.localeOf(context);
  if (locale.languageCode == 'zh' &&
      (locale.scriptCode == 'Hant' || locale.countryCode == 'TW' || locale.countryCode == 'HK')) {
    return '不展示公告';
  }
  return switch (locale.languageCode) {
    'en' => 'Hide announcements',
    'ja' => 'お知らせを表示しない',
    'zh' => '不展示公告',
    _ => '不展示公告',
  };
}
