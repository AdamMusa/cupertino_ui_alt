import 'package:flutter/widgets.dart';

import '../../platform_view/native_control_view.dart';

/// The native control (UIButton on iOS, NSButton on macOS) registered by
/// this plugin under view type "cupertino_ui_alt/button". One native view
/// backs all four button widgets; [variant] selects its visual style.
enum NativeButtonVariant { elevated, text, outlined, icon, fab }

class NativeButton extends StatefulWidget {
  const NativeButton({
    super.key,
    required this.variant,
    required this.label,
    required this.enabled,
    required this.onPressed,
    this.icon,
  });

  final NativeButtonVariant variant;
  final String? label;
  final bool enabled;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  State<NativeButton> createState() => _NativeButtonState();
}

class _NativeButtonState extends State<NativeButton> {
  MethodChannel? _channel;

  @override
  void didUpdateWidget(NativeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _channel?.invokeMethod<void>('setProperties', _properties);
  }

  Map<String, dynamic> get _properties => {
        'label': widget.label,
        'enabled': widget.enabled,
        'variant': widget.variant.name,
        'iconCodePoint': widget.icon?.codePoint,
      };

  Future<dynamic> _onMethodCall(MethodCall call) async {
    if (call.method == 'onPressed') {
      widget.onPressed?.call();
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return NativeControlView(
      viewType: 'cupertino_ui_alt/button',
      creationParams: _properties,
      onPlatformViewCreated: (channel) {
        _channel = channel;
        channel.setMethodCallHandler(_onMethodCall);
      },
    );
  }
}

/// Best-effort label extraction for call sites that pass a [Text] child, as
/// Material's button constructors commonly do. A child that isn't a [Text]
/// (e.g. a custom Row of icon + label) renders with no label for now.
String? extractButtonLabel(Widget? child) {
  if (child is Text) return child.data;
  return null;
}
