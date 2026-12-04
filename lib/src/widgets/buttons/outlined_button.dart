import 'package:flutter/widgets.dart';

import 'button_style.dart';
import 'native_button.dart';

/// Material-API-compatible button rendered as a native bordered
/// UIButton/NSButton. Mirrors [OutlinedButton]'s common constructor shape.
class OutlinedButton extends StatelessWidget {
  const OutlinedButton({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.style,
    this.child,
  });

  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final ButtonStyle? style;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return NativeButton(
      variant: NativeButtonVariant.outlined,
      label: extractButtonLabel(child),
      enabled: onPressed != null,
      onPressed: onPressed,
    );
  }
}
