import 'package:flutter/material.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../../core/app_update.dart';
import '../../core/nav.dart';
import '../../core/prefs.dart';
import '../../core/pro.dart';
import '../../core/session.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/common.dart';
import '../../widgets/floating_tab_bar.dart';
import '../../widgets/me_style.dart';
import '../../widgets/net_image.dart';
import '../downloads/downloads_page.dart';
import '../login_page.dart';
import '../pro/pro_page.dart';
import '../settings/about_page.dart';
import '../settings/settings_page.dart';
import 'account_page.dart';
import 'keyframes_page.dart';
import 'local_history_page.dart';

class MinePage extends StatelessWidget {
  const MinePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    return Scaffold(
      body: SignalBuilder(
        builder: (context) {
          final s = Session.state.value;
          final links = AppUpdate.links.value.entries.toList();
          final powered = Pro.powered.value;
          return ListView(
            padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 8,
              bottom: FloatingTabScope.of(context),
            ),
            children: [
              if (links.isNotEmpty) ...[
                const MeGroupLabel('推荐'),
                MeCardGroup(
                  children: [
                    for (final entry in links)
                      MeRow(
                        icon: Icons.send_outlined,
                        color: accent,
                        label: entry.key,
                        onTap: () => AppUpdate.openHttp(entry.value),
                      ),
                  ],
                ),
              ],
              const MeGroupLabel('账号'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Material(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => push(
                      context,
                      s.loggedIn ? const AccountPage() : const LoginPage(),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          ClipOval(
                            child: SizedBox(
                              width: 52,
                              height: 52,
                              child: s.avatarUrl == null
                                  ? ColoredBox(
                                      color: Theme.of(context).colorScheme.surface,
                                      child: const Icon(Icons.person),
                                    )
                                  : NetImage(s.avatarUrl, width: 52, height: 52),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.loggedIn ? (s.username ?? '-') : l.notLoggedIn,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  s.loggedIn ? l.tapToManageAccount : l.tapToLogin,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            color: Theme.of(context).colorScheme.outline,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (!Prefs.hideMeHubNav.signal.value) ...[
                const SizedBox(height: 12),
                MeCardGroup(
                  children: [
                    MeRow(
                      icon: Icons.subscriptions_outlined,
                      color: accent,
                      label: l.subscriptions,
                      onTap: () => openMineHubTab?.call(0),
                    ),
                    MeRow(
                      icon: Icons.cloud_sync_outlined,
                      color: accent,
                      label: l.onlineHistory,
                      onTap: () => openMineHubTab?.call(1),
                    ),
                    MeRow(
                      icon: Icons.favorite_border,
                      color: accent,
                      label: l.favorites,
                      onTap: () => openMineHubTab?.call(2),
                    ),
                    MeRow(
                      icon: Icons.watch_later_outlined,
                      color: accent,
                      label: l.watchLater,
                      onTap: () => openMineHubTab?.call(3),
                    ),
                    MeRow(
                      icon: Icons.playlist_play,
                      color: accent,
                      label: l.playlists,
                      onTap: () => openMineHubTab?.call(4),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              MeCardGroup(
                children: [
                  MeRow(
                    icon: Icons.history,
                    color: accent,
                    label: l.localHistory,
                    onTap: () => push(context, const LocalHistoryPage()),
                  ),
                  MeRow(
                    icon: Icons.download_outlined,
                    color: accent,
                    label: l.downloads,
                    onTap: () => push(context, const DownloadsPage()),
                  ),
                  MeRow(
                    icon: Icons.bookmarks_outlined,
                    color: accent,
                    label: l.hKeyframes,
                    onTap: () => push(context, const KeyframesPage()),
                  ),
                  if (s.loggedIn)
                    MeRow(
                      icon: Icons.logout,
                      color: Colors.red.shade400,
                      label: l.logout,
                      onTap: () async {
                        if (await confirm(context, l.logoutConfirm)) {
                          await Session.logout();
                        }
                      },
                    ),
                ],
              ),
              MeGroupLabel(l.system),
              MeCardGroup(
                children: [
                  MeRow(
                    icon: powered ? Icons.offline_bolt : Icons.offline_bolt_outlined,
                    color: Colors.orange.shade700,
                    label: powered ? l.proPowered : l.proTitle,
                    onTap: () async {
                      await push(context, const ProPage());
                      Pro.refresh();
                    },
                  ),
                  MeRow(
                    icon: Icons.settings_outlined,
                    color: accent,
                    label: l.settings,
                    onTap: () => push(context, const SettingsPage()),
                  ),
                  MeRow(
                    icon: Icons.info_outline,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    label: l.about,
                    badge: AppUpdate.showDot ? const Badge(child: SizedBox(width: 8, height: 8)) : null,
                    onTap: () => push(context, const AboutPage()),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}
