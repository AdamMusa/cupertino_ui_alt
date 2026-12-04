import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

/// Material-API-compatible chip, composited from native-sourced theme
/// tokens.
class Chip extends StatelessWidget {
  const Chip({super.key, required this.label, this.onDeleted, this.avatar});

  final Widget label;
  final VoidCallback? onDeleted;
  final Widget? avatar;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: theme.brightness == Brightness.dark
            ? const Color(0xFF2C2C2E)
            : const Color(0xFFE5E5EA),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (avatar != null) Padding(padding: const EdgeInsets.only(right: 6), child: avatar),
          DefaultTextStyle(style: theme.textTheme.bodyMedium.copyWith(fontSize: 13), child: label),
          if (onDeleted != null)
            GestureDetector(
              onTap: onDeleted,
              child: const Padding(
                padding: EdgeInsets.only(left: 6),
                child: Icon(IconData(0xe5cd)),
              ),
            ),
        ],
      ),
    );
  }
}
