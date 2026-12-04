import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

/// Material-API-compatible alert dialog content. Pair with [showDialog]
/// the same way Material's AlertDialog is used -- this only supplies the
/// native-themed visual, not a different show mechanism.
class AlertDialog extends StatelessWidget {
  const AlertDialog({super.key, this.title, this.content, this.actions});

  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return Center(
      child: Container(
        width: 270,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: DefaultTextStyle(
                  style: theme.textTheme.titleLarge.copyWith(fontSize: 17),
                  textAlign: TextAlign.center,
                  child: title!,
                ),
              ),
            if (content != null)
              DefaultTextStyle(
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
                child: content!,
              ),
            if (actions != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: actions!),
              ),
          ],
        ),
      ),
    );
  }
}
