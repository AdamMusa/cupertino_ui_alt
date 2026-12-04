import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

/// Simplified Material-API-adjacent tab bar. Material's own `TabBar`
/// requires a `TabController` (defined in package:flutter/material.dart,
/// which this package deliberately never imports); this takes
/// `selectedIndex`/`onTap` instead. That's a real deviation from strict
/// parity -- documented here rather than silently breaking if you copy a
/// Material TabBar call site verbatim.
class TabBar extends StatelessWidget implements PreferredSizeWidget {
  const TabBar({super.key, required this.tabs, required this.selectedIndex, required this.onTap});

  final List<Widget> tabs;
  final int selectedIndex;
  final ValueChanged<int>? onTap;

  @override
  Size get preferredSize => const Size.fromHeight(44);

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return Container(
      height: 44,
      color: theme.colorScheme.surface,
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onTap?.call(i),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: i == selectedIndex
                            ? theme.colorScheme.primary
                            : const Color(0x00000000),
                        width: 2,
                      ),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: DefaultTextStyle(
                    style: theme.textTheme.bodyMedium.copyWith(
                      color: i == selectedIndex ? theme.colorScheme.primary : const Color(0xFF8E8E93),
                    ),
                    child: tabs[i],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
