import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

/// Material-API-compatible app bar. Styled with native-sourced colors; a
/// blurred native navigation-bar material is a later enhancement -- this
/// is a flat-colored Dart container for now.
class AppBar extends StatelessWidget implements PreferredSizeWidget {
  AppBar({
    super.key,
    this.title,
    this.leading,
    this.actions,
    this.backgroundColor,
    this.toolbarHeight = 44.0,
  }) : preferredSize = Size.fromHeight(toolbarHeight);

  final Widget? title;
  final Widget? leading;
  final List<Widget>? actions;
  final Color? backgroundColor;
  final double toolbarHeight;

  @override
  final Size preferredSize;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return Container(
      height: toolbarHeight,
      color: backgroundColor ?? theme.colorScheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          if (leading != null) leading!,
          Expanded(
            child: Center(
              child: title == null
                  ? null
                  : DefaultTextStyle(style: theme.textTheme.titleLarge, child: title!),
            ),
          ),
          if (actions != null) ...actions!,
        ],
      ),
    );
  }
}
