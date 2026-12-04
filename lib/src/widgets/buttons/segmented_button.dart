import 'package:flutter/widgets.dart';

import '../../platform_view/native_control_view.dart';

@immutable
class ButtonSegment<T> {
  const ButtonSegment({required this.value, this.label, this.icon});

  final T value;
  final Widget? label;
  final Widget? icon;
}

/// Material-API-compatible single-select segmented button rendered as a
/// native UISegmentedControl/NSSegmentedControl. Material's own
/// `SegmentedButton` allows multi-select; this backend only supports a
/// single selected value (native segmented controls are single-select by
/// nature) -- `selected` is expected to contain exactly one value.
class SegmentedButton<T> extends StatefulWidget {
  const SegmentedButton({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelectionChanged,
  });

  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final void Function(Set<T>)? onSelectionChanged;

  @override
  State<SegmentedButton<T>> createState() => _SegmentedButtonState<T>();
}

class _SegmentedButtonState<T> extends State<SegmentedButton<T>> {
  MethodChannel? _channel;

  String _labelFor(ButtonSegment<T> segment) {
    final label = segment.label;
    return label is Text ? (label.data ?? '') : segment.value.toString();
  }

  int get _selectedIndex {
    if (widget.selected.isEmpty) return -1;
    final value = widget.selected.first;
    return widget.segments.indexWhere((s) => s.value == value);
  }

  @override
  void didUpdateWidget(SegmentedButton<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _channel?.invokeMethod<void>('setProperties', _properties);
  }

  Map<String, dynamic> get _properties => {
        'labels': widget.segments.map(_labelFor).toList(),
        'selectedIndex': _selectedIndex,
        'enabled': widget.onSelectionChanged != null,
      };

  Future<dynamic> _onMethodCall(MethodCall call) async {
    if (call.method == 'onChanged') {
      final index = call.arguments as int;
      if (index >= 0 && index < widget.segments.length) {
        widget.onSelectionChanged?.call({widget.segments[index].value});
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: NativeControlView(
        viewType: 'cupertino_ui_alt/segmented_control',
        creationParams: _properties,
        onPlatformViewCreated: (channel) {
          _channel = channel;
          channel.setMethodCallHandler(_onMethodCall);
        },
      ),
    );
  }
}
