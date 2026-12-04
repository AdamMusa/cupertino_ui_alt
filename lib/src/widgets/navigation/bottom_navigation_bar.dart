import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

/// Material-API-compatible bottom navigation bar, composited from
/// native-sourced theme tokens (no native UITabBar embed yet -- that
/// would also need to own page-switching, which Material's own
/// BottomNavigationBar leaves to the caller, so it's a later enhancement).
class BottomNavigationBar extends StatelessWidget {
  const BottomNavigationBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<BottomNavigationBarItem> items;
  final int currentIndex;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return Container(
      height: 50,
      color: theme.colorScheme.surface,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onTap?.call(i),
                behavior: HitTestBehavior.opaque,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconTheme(
                      data: IconThemeData(
                        color: i == currentIndex ? theme.colorScheme.primary : const Color(0xFF8E8E93),
                        size: 24,
                      ),
                      child: items[i].icon,
                    ),
                    if (items[i].label != null)
                      DefaultTextStyle(
                        style: theme.textTheme.bodyMedium.copyWith(
                          fontSize: 11,
                          color: i == currentIndex ? theme.colorScheme.primary : const Color(0xFF8E8E93),
                        ),
                        child: Text(items[i].label!),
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

@immutable
class BottomNavigationBarItem {
  const BottomNavigationBarItem({required this.icon, this.label});

  final Widget icon;
  final String? label;
}
