import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

@immutable
class NavigationRailDestination {
  const NavigationRailDestination({required this.icon, this.label});

  final Widget icon;
  final Widget? label;
}

/// Material-API-compatible mirror of `NavigationRail`: a vertical strip
/// of destinations, composited from native-sourced theme tokens.
class NavigationRail extends StatelessWidget {
  const NavigationRail({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final List<NavigationRailDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int>? onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return Container(
      width: 72,
      color: theme.colorScheme.surface,
      child: Column(
        children: [
          const SizedBox(height: 16),
          for (var i = 0; i < destinations.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: GestureDetector(
                onTap: () => onDestinationSelected?.call(i),
                behavior: HitTestBehavior.opaque,
                child: Column(
                  children: [
                    IconTheme(
                      data: IconThemeData(
                        color: i == selectedIndex ? theme.colorScheme.primary : const Color(0xFF8E8E93),
                        size: 24,
                      ),
                      child: destinations[i].icon,
                    ),
                    if (destinations[i].label != null)
                      DefaultTextStyle(
                        style: theme.textTheme.bodyMedium.copyWith(
                          fontSize: 11,
                          color: i == selectedIndex ? theme.colorScheme.primary : const Color(0xFF8E8E93),
                        ),
                        child: destinations[i].label!,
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
