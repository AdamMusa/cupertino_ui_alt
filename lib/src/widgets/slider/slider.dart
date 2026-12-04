import 'package:flutter/widgets.dart';

import '../../platform_view/native_control_view.dart';

/// Material-API-compatible slider rendered as a native UISlider/NSSlider.
class Slider extends StatefulWidget {
  const Slider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0.0,
    this.max = 1.0,
    this.activeColor,
  });

  final double value;
  final ValueChanged<double>? onChanged;
  final double min;
  final double max;
  final Color? activeColor;

  @override
  State<Slider> createState() => _SliderState();
}

class _SliderState extends State<Slider> {
  MethodChannel? _channel;

  @override
  void didUpdateWidget(Slider oldWidget) {
    super.didUpdateWidget(oldWidget);
    _channel?.invokeMethod<void>('setProperties', _properties);
  }

  Map<String, dynamic> get _properties => {
        'value': widget.value,
        'min': widget.min,
        'max': widget.max,
        'enabled': widget.onChanged != null,
      };

  Future<dynamic> _onMethodCall(MethodCall call) async {
    if (call.method == 'onChanged') {
      widget.onChanged?.call((call.arguments as num).toDouble());
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return NativeControlView(
      viewType: 'cupertino_ui_alt/slider',
      creationParams: _properties,
      onPlatformViewCreated: (channel) {
        _channel = channel;
        channel.setMethodCallHandler(_onMethodCall);
      },
    );
  }
}
