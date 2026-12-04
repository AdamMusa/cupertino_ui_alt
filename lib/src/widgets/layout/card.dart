import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

/// Material-API-compatible card, drawn as a rounded container filled with
/// the native-sourced surface color.
class Card extends StatelessWidget {
  const Card({
    super.key,
    this.child,
    this.margin = const EdgeInsets.all(4.0),
    this.color,
  });

  final Widget? child;
  final EdgeInsetsGeometry margin;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
  }
}
