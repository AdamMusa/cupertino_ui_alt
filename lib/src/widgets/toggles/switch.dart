import 'package:flutter/widgets.dart';

import 'native_toggle.dart';

/// Material-API-compatible switch rendered as a native UISwitch/NSSwitch.
class Switch extends StatelessWidget {
  const Switch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    return NativeToggle(
      viewType: 'cupertino_ui_alt/switch',
      value: value,
      enabled: onChanged != null,
      onChanged: onChanged,
      activeColor: activeColor,
    );
  }
}
