import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

/// Material-API-compatible drawer content container. Pass to [Scaffold]'s
/// `drawer` slot; open/close it via `Scaffold.of(context).openDrawer()` /
/// `closeDrawer()`, mirroring Material's own pattern.
class Drawer extends StatelessWidget {
  const Drawer({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return Container(
      width: 304,
      color: theme.colorScheme.surface,
      child: SafeArea(child: child ?? const SizedBox.shrink()),
    );
  }
}
