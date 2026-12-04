import 'package:flutter/widgets.dart';

/// Material-API-compatible mirror of `Badge`: a small label/count overlay
/// anchored to the top-right of [child].
class Badge extends StatelessWidget {
  const Badge({super.key, this.label, this.child, this.backgroundColor});

  final Widget? label;
  final Widget? child;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final dot = _dot();
    if (child == null) return dot;
    return Stack(
      clipBehavior: Clip.none,
      children: [child!, Positioned(right: -4, top: -4, child: dot)],
    );
  }

  Widget _dot() {
    return Container(
      padding: label == null
          ? const EdgeInsets.all(4)
          : const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
      decoration: BoxDecoration(
        color: backgroundColor ?? const Color(0xFFFF3B30),
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: label == null
          ? null
          : DefaultTextStyle(
              style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 11),
              child: label!,
            ),
    );
  }
}
