import 'package:flutter/widgets.dart';

import '../../platform_view/native_control_view.dart';
import '../toggles/native_toggle.dart' show packColorArgb;

/// Material-API-compatible circular progress indicator rendered as a
/// native UIActivityIndicatorView/NSProgressIndicator (spinner style).
class CircularProgressIndicator extends StatefulWidget {
  const CircularProgressIndicator({super.key, this.color, this.value});

  final Color? color;

  /// Material's determinate `value` (0.0-1.0) isn't reflected by the
  /// indeterminate spinner views used on either platform here; accepted
  /// only for API-shape compatibility.
  final double? value;

  @override
  State<CircularProgressIndicator> createState() => _CircularProgressIndicatorState();
}

class _CircularProgressIndicatorState extends State<CircularProgressIndicator> {
  MethodChannel? _channel;

  @override
  void didUpdateWidget(CircularProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _channel?.invokeMethod<void>('setProperties', _properties);
  }

  Map<String, dynamic> get _properties => {'colorArgb': packColorArgb(widget.color)};

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      height: 24,
      child: NativeControlView(
        viewType: 'cupertino_ui_alt/circular_progress',
        creationParams: _properties,
        onPlatformViewCreated: (channel) => _channel = channel,
      ),
    );
  }
}
