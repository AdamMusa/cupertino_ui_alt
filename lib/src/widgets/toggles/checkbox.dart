import 'package:flutter/widgets.dart';

import 'native_toggle.dart';

/// Material-API-compatible checkbox. Neither iOS nor macOS has a native
/// "checkbox" the way Material does; this renders a native button styled
/// with SF Symbols checkmark/square images on iOS and NSButton's checkbox
/// style on macOS. Tristate (`value == null`) is not yet supported --
/// treated as unchecked.
class Checkbox extends StatelessWidget {
  const Checkbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
  });

  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    return NativeToggle(
      viewType: 'cupertino_ui_alt/checkbox',
      value: value ?? false,
      enabled: onChanged != null,
      onChanged: onChanged == null ? null : (v) => onChanged!(v),
      activeColor: activeColor,
    );
  }
}
