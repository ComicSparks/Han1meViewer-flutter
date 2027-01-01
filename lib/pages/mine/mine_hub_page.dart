import 'package:flutter/material.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../../core/sub_updates.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/floating_tab_bar.dart';
import 'my_list_page.dart';
import 'online_history_page.dart';
import 'playlists_page.dart';
import 'subscriptions_page.dart';

/// 底栏「我的」：订阅和云端片单收在同一个聚合页，用图标胶囊切换。
class MineHubPage extends StatefulWidget {
  const MineHubPage({super.key});

  @override
  State<MineHubPage> createState() => MineHubPageState();
}

class MineHubPageState extends State<MineHubPage> {
  int _index = 0;
  final _subscriptionsKey = GlobalKey<SubscriptionsPageState>();
  List<Widget>? _pages;

  void refreshSubscriptions() => _subscriptionsKey.currentState?.refresh();

  void markSubscriptionsSeen() => _subscriptionsKey.currentState?.markSeen();

  void selectTab(int i) => _select(i);

  void _select(int i) {
    if (i == _index) return;
    if (_index == 0) markSubscriptionsSeen();
    setState(() => _index = i);
    if (i == 0 && takeSubscriptionListDirty()) refreshSubscriptions();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l = AppLocalizations.of(context);
    _pages ??= [
      SubscriptionsPage(key: _subscriptionsKey),
      const OnlineHistoryPage(),
      MyListPage(listType: 'likes', title: l.favorites),
      MyListPage(listType: 'saves', title: l.watchLater),
      const PlaylistsPage(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final pages = _pages!;
    return SignalBuilder(builder: (context) {
      final newCount = subscriptionNewCount.value;
      Widget subIcon(IconData icon) {
        if (newCount <= 0) return Icon(icon);
        final text = newCount > 99 ? '99+' : '$newCount';
        return Badge(label: Text(text), child: Icon(icon));
      }

      return Stack(
        children: [
          Positioned.fill(
            child: FloatingTabScope(
              bottomInset: FloatingTabScope.of(context) + IconCapsuleBar.extraInset(context),
              child: IndexedStack(index: _index, children: pages),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: IconCapsuleBar.bottomOffset(context),
            child: Center(
              child: IconCapsuleBar(
                index: _index,
                onChanged: _select,
                items: [
                  IconCapsuleItem(
                    tooltip: l.subscriptions,
                    icon: subIcon(Icons.subscriptions_outlined),
                    activeIcon: subIcon(Icons.subscriptions),
                  ),
                  IconCapsuleItem(
                    tooltip: l.onlineHistory,
                    icon: const Icon(Icons.cloud_sync_outlined),
                    activeIcon: const Icon(Icons.cloud_sync),
                  ),
                  IconCapsuleItem(
                    tooltip: l.favorites,
                    icon: const Icon(Icons.favorite_border),
                    activeIcon: const Icon(Icons.favorite),
                  ),
                  IconCapsuleItem(
                    tooltip: l.watchLater,
                    icon: const Icon(Icons.watch_later_outlined),
                    activeIcon: const Icon(Icons.watch_later),
                  ),
                  IconCapsuleItem(
                    tooltip: l.playlists,
                    icon: const Icon(Icons.playlist_play),
                    activeIcon: const Icon(Icons.playlist_play),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }
}
