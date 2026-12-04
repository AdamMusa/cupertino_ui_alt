import 'package:flutter/widgets.dart';

import 'button_style.dart';
import 'native_button.dart';

/// Material-API-compatible button rendered as a native filled
/// UIButton/NSButton. Mirrors [ElevatedButton]'s common constructor shape.
class ElevatedButton extends StatelessWidget {
  const ElevatedButton({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.style,
    this.child,
  });

  factory ElevatedButton.icon({
    Key? key,
    required VoidCallback? onPressed,
    VoidCallback? onLongPress,
    ButtonStyle? style,
    required Widget icon,
    required Widget label,
  }) {
    return ElevatedButton(
      key: key,
      onPressed: onPressed,
      onLongPress: onLongPress,
      style: style,
      child: label,
    );
  }

  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final ButtonStyle? style;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return NativeButton(
      variant: NativeButtonVariant.elevated,
      label: extractButtonLabel(child),
      enabled: onPressed != null,
      onPressed: onPressed,
    );
  }
}
