import 'package:flutter/widgets.dart';

import '../../platform_view/native_control_view.dart';

/// Shared native-rendered boolean toggle backing [Switch], [Checkbox], and
/// each option of [Radio] -- same wiring, a different native view type and
/// per-platform visual per widget.
class NativeToggle extends StatefulWidget {
  const NativeToggle({
    super.key,
    required this.viewType,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.activeColor,
  });

  final String viewType;
  final bool value;
  final bool enabled;
  final ValueChanged<bool>? onChanged;
  final Color? activeColor;

  @override
  State<NativeToggle> createState() => _NativeToggleState();
}

class _NativeToggleState extends State<NativeToggle> {
  MethodChannel? _channel;

  @override
  void didUpdateWidget(NativeToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    _channel?.invokeMethod<void>('setProperties', _properties);
  }

  Map<String, dynamic> get _properties => {
        'value': widget.value,
        'enabled': widget.enabled,
        'activeColorArgb': packColorArgb(widget.activeColor),
      };

  Future<dynamic> _onMethodCall(MethodCall call) async {
    if (call.method == 'onChanged') {
      widget.onChanged?.call(call.arguments as bool);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return NativeControlView(
      viewType: widget.viewType,
      creationParams: _properties,
      onPlatformViewCreated: (channel) {
        _channel = channel;
        channel.setMethodCallHandler(_onMethodCall);
      },
    );
  }
}

/// Packs a [Color] into 0xAARRGGBB for the wire, avoiding Color's
/// deprecated `.value` getter.
int? packColorArgb(Color? color) {
  if (color == null) return null;
  return (color.alpha << 24) | (color.red << 16) | (color.green << 8) | color.blue;
}
