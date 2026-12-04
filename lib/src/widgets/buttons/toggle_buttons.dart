import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

/// Material-API-compatible mirror of `ToggleButtons`: composited from
/// Dart layout primitives and native-sourced theme tokens -- no single
/// native control maps onto independently-toggleable multi-select
/// segments the way this widget allows.
class ToggleButtons extends StatelessWidget {
  const ToggleButtons({
    super.key,
    required this.children,
    required this.isSelected,
    required this.onPressed,
  });

  final List<Widget> children;
  final List<bool> isSelected;
  final void Function(int)? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < children.length; i++)
          GestureDetector(
            onTap: onPressed == null ? null : () => onPressed!(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected[i] ? theme.colorScheme.primary : const Color(0x00000000),
                border: Border.all(color: theme.colorScheme.primary),
              ),
              child: DefaultTextStyle(
                style: theme.textTheme.bodyMedium.copyWith(
                  color: isSelected[i] ? const Color(0xFFFFFFFF) : theme.colorScheme.primary,
                ),
                child: children[i],
              ),
            ),
          ),
      ],
    );
  }
}
