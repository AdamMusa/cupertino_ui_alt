import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

/// Material-API-compatible tooltip: shows [message] in a small bubble on
/// long-press. Hover-triggered display (desktop mouse-over) isn't
/// implemented yet -- long-press only on both platforms for now.
class Tooltip extends StatefulWidget {
  const Tooltip({super.key, required this.message, required this.child});

  final String message;
  final Widget child;

  @override
  State<Tooltip> createState() => _TooltipState();
}

class _TooltipState extends State<Tooltip> {
  OverlayEntry? _entry;

  void _show(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    final overlay = Overlay.of(context);
    final box = context.findRenderObject() as RenderBox;
    final position = box.localToGlobal(Offset(box.size.width / 2, 0));

    _entry = OverlayEntry(
      builder: (_) => Positioned(
        left: position.dx - 60,
        top: position.dy - 36,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: theme.brightness == Brightness.dark
                ? const Color(0xFFFFFFFF)
                : const Color(0xFF000000),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            widget.message,
            style: TextStyle(
              fontSize: 12,
              color: theme.brightness == Brightness.dark
                  ? const Color(0xFF000000)
                  : const Color(0xFFFFFFFF),
            ),
          ),
        ),
      ),
    );
    overlay.insert(_entry!);
  }

  void _hide() {
    _entry?.remove();
    _entry = null;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: () => _show(context),
      onLongPressUp: _hide,
      child: widget.child,
    );
  }
}
