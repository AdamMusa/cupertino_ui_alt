import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

@immutable
class PopupMenuItem<T> {
  const PopupMenuItem({required this.value, required this.child});

  final T value;
  final Widget child;
}

/// Material-API-compatible mirror of `PopupMenuButton<T>`: shows an
/// Overlay-based menu below the trigger icon when tapped.
class PopupMenuButton<T> extends StatefulWidget {
  const PopupMenuButton({super.key, required this.itemBuilder, this.onSelected, this.icon});

  final List<PopupMenuItem<T>> Function(BuildContext) itemBuilder;
  final ValueChanged<T>? onSelected;
  final Widget? icon;

  @override
  State<PopupMenuButton<T>> createState() => _PopupMenuButtonState<T>();
}

class _PopupMenuButtonState<T> extends State<PopupMenuButton<T>> {
  final _layerLink = LayerLink();
  OverlayEntry? _entry;

  void _open() {
    final theme = CupertinoUiAltTheme.of(context);
    final items = widget.itemBuilder(context);
    _entry = OverlayEntry(
      builder: (_) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(onTap: _close, behavior: HitTestBehavior.opaque),
          ),
          CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            offset: const Offset(0, 36),
            child: Container(
              width: 200,
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final item in items)
                    GestureDetector(
                      onTap: () {
                        _close();
                        widget.onSelected?.call(item.value);
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        child: DefaultTextStyle(style: theme.textTheme.bodyMedium, child: item.child),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    Overlay.of(context).insert(_entry!);
  }

  void _close() {
    _entry?.remove();
    _entry = null;
  }

  @override
  void dispose() {
    _entry?.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: GestureDetector(onTap: _open, child: widget.icon ?? const SizedBox(width: 24, height: 24)),
    );
  }
}
