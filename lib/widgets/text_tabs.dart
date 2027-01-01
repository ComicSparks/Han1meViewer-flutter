import 'package:flutter/material.dart';

class TextTabs extends StatelessWidget implements PreferredSizeWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  const TextTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  @override
  Size get preferredSize => const Size.fromHeight(44);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const fontSize = 15.0;
    const gap = 20.0;
    final scaler = MediaQuery.textScalerOf(context);
    const style = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      height: 1.2,
    );
    final widths = labels.map((label) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      return painter.width;
    }).toList();
    var left = 0.0;
    for (var i = 0; i < index && i < widths.length; i++) {
      left += widths[i] + gap;
    }
    final barLeft =
        left + (widths.isEmpty ? 0 : widths[index.clamp(0, widths.length - 1)]) / 2 - 9;
    return Align(
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < labels.length; i++)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(i),
                    child: Padding(
                      padding: EdgeInsets.only(right: i == labels.length - 1 ? 0 : gap),
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 180),
                        style: style.copyWith(
                          color: i == index ? scheme.onSurface : scheme.onSurfaceVariant,
                        ),
                        child: Text(labels[i]),
                      ),
                    ),
                  ),
              ],
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              left: barLeft,
              bottom: -7,
              child: Container(
                width: 18,
                height: 3,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
