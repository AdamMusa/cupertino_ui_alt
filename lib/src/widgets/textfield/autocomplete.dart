import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';
import 'text_field.dart';

/// Simplified Material-API-adjacent mirror of `Autocomplete<T>`: a native
/// text field plus a composited Dart suggestions list shown in an
/// Overlay. Material's real widget (`RawAutocomplete`-based, with
/// keyboard navigation and a pluggable `optionsViewBuilder`) is more
/// elaborate; this covers the common optionsBuilder/onSelected path only.
class Autocomplete<T extends Object> extends StatefulWidget {
  const Autocomplete({
    super.key,
    required this.optionsBuilder,
    required this.onSelected,
    this.displayStringForOption,
  });

  final Iterable<T> Function(TextEditingValue) optionsBuilder;
  final ValueChanged<T> onSelected;
  final String Function(T)? displayStringForOption;

  @override
  State<Autocomplete<T>> createState() => _AutocompleteState<T>();
}

class _AutocompleteState<T extends Object> extends State<Autocomplete<T>> {
  final _controller = TextEditingController();
  final _layerLink = LayerLink();
  OverlayEntry? _entry;

  String _displayString(T option) =>
      widget.displayStringForOption?.call(option) ?? option.toString();

  void _updateOptions() {
    _entry?.remove();
    _entry = null;

    final options = widget.optionsBuilder(_controller.value).toList();
    if (options.isEmpty) return;

    final theme = CupertinoUiAltTheme.of(context);
    _entry = OverlayEntry(
      builder: (_) => CompositedTransformFollower(
        link: _layerLink,
        showWhenUnlinked: false,
        offset: const Offset(0, 44),
        child: Container(
          width: 280,
          constraints: const BoxConstraints(maxHeight: 200),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final option in options)
                GestureDetector(
                  onTap: () => _select(option),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: DefaultTextStyle(
                      style: theme.textTheme.bodyMedium,
                      child: Text(_displayString(option)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    Overlay.of(context).insert(_entry!);
  }

  void _select(T option) {
    _entry?.remove();
    _entry = null;
    _controller.text = _displayString(option);
    widget.onSelected(option);
  }

  @override
  void dispose() {
    _entry?.remove();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: TextField(controller: _controller, onChanged: (_) => _updateOptions()),
    );
  }
}
