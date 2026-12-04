import 'package:flutter/widgets.dart';

@immutable
class ExpansionPanel {
  const ExpansionPanel({required this.headerBuilder, required this.body, this.isExpanded = false});

  final Widget Function(BuildContext, bool) headerBuilder;
  final Widget body;
  final bool isExpanded;
}

/// Minimal mirror of Material's `ExpansionPanelList`: renders each
/// [ExpansionPanel]'s header, and its body when `isExpanded` is true.
/// Expand/collapse animation and the "radio" (single-open) variant
/// aren't implemented.
class ExpansionPanelList extends StatelessWidget {
  const ExpansionPanelList({super.key, required this.children, this.expansionCallback});

  final List<ExpansionPanel> children;
  final void Function(int, bool)? expansionCallback;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          GestureDetector(
            onTap: () => expansionCallback?.call(i, !children[i].isExpanded),
            behavior: HitTestBehavior.opaque,
            child: children[i].headerBuilder(context, children[i].isExpanded),
          ),
          if (children[i].isExpanded) children[i].body,
        ],
      ],
    );
  }
}
