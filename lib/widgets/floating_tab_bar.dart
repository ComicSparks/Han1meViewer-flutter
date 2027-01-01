import 'package:flutter/material.dart';

class FloatingTabItem {
  final String label;
  final Widget icon;
  final Widget activeIcon;

  const FloatingTabItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

/// Marie 风格悬浮胶囊底栏：只复用形状与动效，颜色走当前主题。
class FloatingTabBar extends StatelessWidget {
  final List<FloatingTabItem> items;
  final int index;
  final ValueChanged<int> onChanged;

  static const double height = 54;
  static const double _item = 68;
  static const double _inset = 10;

  /// 内容底部应留出的高度，避免被悬浮胶囊挡住。
  static double reserved(BuildContext context) =>
      height + 16 + MediaQuery.paddingOf(context).bottom;

  const FloatingTabBar({
    super.key,
    required this.items,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final bg = scheme.surface;
    final selected = scheme.primary;
    final unselected = scheme.onSurfaceVariant;
    final hairline = scheme.outlineVariant;
    final selectedBg = selected.withValues(alpha: dark ? .28 : .16);
    final width = _inset * 2 + _item * items.length;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: hairline, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? .35 : .08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedPositioned(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            left: _inset - 1 + _item * index,
            top: 6,
            bottom: 6,
            width: _item,
            child: Container(
              decoration: BoxDecoration(
                color: selectedBg,
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _inset - 1),
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(i),
                    child: SizedBox(
                      width: _item,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconTheme(
                            data: IconThemeData(
                              size: 20,
                              color: i == index ? selected : unselected,
                            ),
                            child: i == index ? items[i].activeIcon : items[i].icon,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            items[i].label,
                            style: TextStyle(
                              fontSize: 10.5,
                              height: 1.2,
                              fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                              color: i == index ? selected : unselected,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class IconCapsuleItem {
  final String tooltip;
  final Widget icon;
  final Widget activeIcon;

  const IconCapsuleItem({
    required this.tooltip,
    required this.icon,
    required this.activeIcon,
  });
}

/// 仅图标的悬浮胶囊，用来代替聚合页里的文字 tab。
class IconCapsuleBar extends StatelessWidget {
  final List<IconCapsuleItem> items;
  final int index;
  final ValueChanged<int> onChanged;

  static const double height = 46;
  static const double _inset = 8;
  static const double gap = 8;

  const IconCapsuleBar({
    super.key,
    required this.items,
    required this.index,
    required this.onChanged,
  });

  /// 图标胶囊额外占用的底部高度，叠在主导航胶囊之上。
  static double extraInset(BuildContext context) {
    final shell = FloatingTabScope.of(context) > 0;
    return height + gap + (shell ? gap : 10 + MediaQuery.paddingOf(context).bottom);
  }

  static double bottomOffset(BuildContext context) {
    final safe = MediaQuery.paddingOf(context).bottom;
    if (FloatingTabScope.of(context) > 0) {
      return safe + 10 + FloatingTabBar.height + gap;
    }
    return safe + 10;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final bg = scheme.surface;
    final selected = scheme.primary;
    final unselected = scheme.onSurfaceVariant;
    final hairline = scheme.outlineVariant;
    final selectedBg = selected.withValues(alpha: dark ? .28 : .16);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : 360.0;
        final item = ((maxWidth - 2 - _inset * 2) / items.length).clamp(34.0, 46.0);
        final width = 2 + _inset * 2 + item * items.length;
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(height / 2),
            border: Border.all(color: hairline, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? .35 : .08),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                left: _inset + item * index + (item - 34) / 2,
                top: 5,
                width: 34,
                height: 34,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: selectedBg,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _inset),
                child: Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Tooltip(
                        message: items[i].tooltip,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onChanged(i),
                          child: SizedBox(
                            width: item,
                            height: height - 2,
                            child: Center(
                              child: IconTheme(
                                data: IconThemeData(
                                  size: 21,
                                  color: i == index ? selected : unselected,
                                ),
                                child: i == index ? items[i].activeIcon : items[i].icon,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 列表用它给底部留出可滚动空隙，内容本身仍铺到屏幕底，从胶囊下面穿过。
class FloatingTabScope extends InheritedWidget {
  final double bottomInset;

  const FloatingTabScope({
    super.key,
    required this.bottomInset,
    required super.child,
  });

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FloatingTabScope>()?.bottomInset ??
      0;

  @override
  bool updateShouldNotify(FloatingTabScope oldWidget) =>
      bottomInset != oldWidget.bottomInset;
}

/// Marie 的壳层：内容铺满，胶囊叠在底部，不占用 bottomNavigationBar。
Scaffold floatingTabShell({
  required BuildContext context,
  required Widget body,
  required List<FloatingTabItem> items,
  required int index,
  required ValueChanged<int> onChanged,
}) {
  return Scaffold(
    resizeToAvoidBottomInset: false,
    body: Stack(
      children: [
        Positioned.fill(
          child: FloatingTabScope(
            bottomInset: FloatingTabBar.reserved(context),
            child: body,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 10 + MediaQuery.paddingOf(context).bottom,
          child: Center(
            child: FloatingTabBar(
              items: items,
              index: index,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    ),
  );
}
