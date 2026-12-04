import 'package:flutter/widgets.dart';

import 'native_button.dart';

/// Material-API-compatible icon button rendered as a native image-style
/// UIButton/NSButton. Mirrors [IconButton]'s common constructor shape.
class IconButton extends StatelessWidget {
  const IconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final iconData = icon is Icon ? (icon as Icon).icon : null;
    return NativeButton(
      variant: NativeButtonVariant.icon,
      label: null,
      enabled: onPressed != null,
      icon: iconData,
      onPressed: onPressed,
    );
  }
}
