import 'package:flutter/widgets.dart';

import 'native_button.dart';

/// Material-API-compatible floating action button rendered as a native
/// circular UIButton/NSButton.
class FloatingActionButton extends StatelessWidget {
  const FloatingActionButton({super.key, required this.onPressed, this.child, this.tooltip});

  final VoidCallback? onPressed;
  final Widget? child;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final iconData = child is Icon ? (child as Icon).icon : null;
    return SizedBox(
      width: 56,
      height: 56,
      child: NativeButton(
        variant: NativeButtonVariant.fab,
        label: iconData == null ? extractButtonLabel(child) : null,
        icon: iconData,
        enabled: onPressed != null,
        onPressed: onPressed,
      ),
    );
  }
}
