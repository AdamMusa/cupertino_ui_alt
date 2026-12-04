import 'package:flutter/widgets.dart';

/// Material-API-compatible mirror of `ButtonBar`: lays out [children] in a
/// row with spacing, same common usage as Material's.
class ButtonBar extends StatelessWidget {
  const ButtonBar({super.key, required this.children, this.alignment = MainAxisAlignment.end});

  final List<Widget> children;
  final MainAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: alignment,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          children[i],
        ],
      ],
    );
  }
}

/// Material-API-compatible mirror of `OverflowBar`: same idea as
/// [ButtonBar] without the overflow-to-column behavior Material's version
/// adds on narrow widths (not yet implemented here).
class OverflowBar extends StatelessWidget {
  const OverflowBar({
    super.key,
    required this.children,
    this.spacing = 0.0,
    this.alignment = MainAxisAlignment.start,
  });

  final List<Widget> children;
  final double spacing;
  final MainAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: alignment,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(width: spacing),
          children[i],
        ],
      ],
    );
  }
}
