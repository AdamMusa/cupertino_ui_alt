import 'package:flutter/widgets.dart';

import '../../platform_view/native_control_view.dart';
import 'input_decoration.dart';

/// Material-API-compatible text field rendered as a native
/// UITextField/NSTextField. `obscureText` is honored on iOS; the macOS
/// backend doesn't yet swap to a secure field (see macos/Classes --
/// NSSecureTextField would be needed), it's accepted but not applied there.
class TextField extends StatefulWidget {
  const TextField({
    super.key,
    this.controller,
    this.decoration = const InputDecoration(),
    this.obscureText = false,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final InputDecoration decoration;
  final bool obscureText;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<TextField> createState() => _TextFieldState();
}

class _TextFieldState extends State<TextField> {
  MethodChannel? _channel;
  TextEditingController? _internalController;

  TextEditingController get _effectiveController =>
      widget.controller ?? (_internalController ??= TextEditingController());

  @override
  void didUpdateWidget(TextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    _channel?.invokeMethod<void>('setProperties', _properties);
  }

  @override
  void dispose() {
    _internalController?.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _properties => {
        'text': _effectiveController.text,
        'placeholder': widget.decoration.hintText,
        'obscureText': widget.obscureText,
        'enabled': widget.enabled,
      };

  Future<dynamic> _onMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onChanged':
        final text = call.arguments as String;
        _effectiveController.value = _effectiveController.value.copyWith(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
        widget.onChanged?.call(text);
        break;
      case 'onSubmitted':
        widget.onSubmitted?.call(call.arguments as String);
        break;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return NativeControlView(
      viewType: 'cupertino_ui_alt/textfield',
      creationParams: _properties,
      onPlatformViewCreated: (channel) {
        _channel = channel;
        channel.setMethodCallHandler(_onMethodCall);
      },
    );
  }
}
