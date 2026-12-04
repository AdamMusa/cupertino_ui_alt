import 'package:flutter/widgets.dart';

import '../../platform_view/native_control_view.dart';

/// Material-API-compatible mirror of `SearchBar`, rendered as a native
/// UISearchBar/NSSearchField.
class SearchBar extends StatefulWidget {
  const SearchBar({super.key, this.controller, this.hintText, this.onChanged, this.onSubmitted});

  final TextEditingController? controller;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<SearchBar> {
  MethodChannel? _channel;
  TextEditingController? _internalController;

  TextEditingController get _effectiveController =>
      widget.controller ?? (_internalController ??= TextEditingController());

  @override
  void didUpdateWidget(SearchBar oldWidget) {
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
        'placeholder': widget.hintText,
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
    return SizedBox(
      height: 44,
      child: NativeControlView(
        viewType: 'cupertino_ui_alt/search_bar',
        creationParams: _properties,
        onPlatformViewCreated: (channel) {
          _channel = channel;
          channel.setMethodCallHandler(_onMethodCall);
        },
      ),
    );
  }
}
