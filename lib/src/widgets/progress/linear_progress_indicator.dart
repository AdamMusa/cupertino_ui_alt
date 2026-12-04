import 'package:flutter/widgets.dart';

import '../../platform_view/native_control_view.dart';
import '../toggles/native_toggle.dart' show packColorArgb;

/// Material-API-compatible linear progress indicator rendered as a
/// native UIProgressView/NSProgressIndicator (determinate bar style).
class LinearProgressIndicator extends StatefulWidget {
  const LinearProgressIndicator({super.key, this.value, this.color});

  final double? value;
  final Color? color;

  @override
  State<LinearProgressIndicator> createState() => _LinearProgressIndicatorState();
}

class _LinearProgressIndicatorState extends State<LinearProgressIndicator> {
  MethodChannel? _channel;

  @override
  void didUpdateWidget(LinearProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _channel?.invokeMethod<void>('setProperties', _properties);
  }

  Map<String, dynamic> get _properties => {
        'value': widget.value,
        'colorArgb': packColorArgb(widget.color),
      };

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 4,
      child: NativeControlView(
        viewType: 'cupertino_ui_alt/linear_progress',
        creationParams: _properties,
        onPlatformViewCreated: (channel) => _channel = channel,
      ),
    );
  }
}
