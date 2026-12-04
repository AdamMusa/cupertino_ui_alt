import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

/// Material-API-compatible mirror of `ExpansionTile`.
class ExpansionTile extends StatefulWidget {
  const ExpansionTile({
    super.key,
    this.title,
    this.children = const [],
    this.initiallyExpanded = false,
  });

  final Widget? title;
  final List<Widget> children;
  final bool initiallyExpanded;

  @override
  State<ExpansionTile> createState() => _ExpansionTileState();
}

class _ExpansionTileState extends State<ExpansionTile> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          onTap: () => setState(() => _expanded = !_expanded),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                if (widget.title != null)
                  Expanded(
                    child: DefaultTextStyle(style: theme.textTheme.bodyMedium, child: widget.title!),
                  ),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: const Text('▾'),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          child: _expanded
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.children)
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
