import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

@immutable
class DropdownMenuItem<T> {
  const DropdownMenuItem({required this.value, required this.child});

  final T value;
  final Widget child;
}

/// Material-API-compatible mirror of `DropdownButton<T>`: shows an
/// Overlay-based option list below the trigger when tapped.
class DropdownButton<T> extends StatefulWidget {
  const DropdownButton({super.key, required this.items, required this.value, required this.onChanged});

  final List<DropdownMenuItem<T>> items;
  final T? value;
  final ValueChanged<T?>? onChanged;

  @override
  State<DropdownButton<T>> createState() => _DropdownButtonState<T>();
}

class _DropdownButtonState<T> extends State<DropdownButton<T>> {
  final _layerLink = LayerLink();
  OverlayEntry? _entry;

  void _open() {
    final theme = CupertinoUiAltTheme.of(context);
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
                  for (final item in widget.items)
                    GestureDetector(
                      onTap: () {
                        _close();
                        widget.onChanged?.call(item.value);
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
    final theme = CupertinoUiAltTheme.of(context);
    final selected = widget.items.where((i) => i.value == widget.value);
    return CompositedTransformTarget(
      link: _layerLink,
      child: GestureDetector(
        onTap: widget.onChanged == null ? null : _open,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: DefaultTextStyle(
            style: theme.textTheme.bodyMedium,
            child: selected.isEmpty ? const SizedBox.shrink() : selected.first.child,
          ),
        ),
      ),
    );
  }
}
