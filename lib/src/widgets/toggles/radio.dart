import 'package:flutter/widgets.dart';

import 'native_toggle.dart';

/// Material-API-compatible radio button. Mirrors [Radio]'s common
/// constructor shape (value/groupValue/onChanged); grouping/exclusivity is
/// handled by the caller setting `groupValue`, same as Material's own
/// Radio -- this widget only renders one option's native selected state.
class Radio<T> extends StatelessWidget {
  const Radio({
    super.key,
    required this.value,
    required this.groupValue,
    required this.onChanged,
    this.activeColor,
  });

  final T value;
  final T? groupValue;
  final ValueChanged<T?>? onChanged;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final isSelected = value == groupValue;
    return NativeToggle(
      viewType: 'cupertino_ui_alt/radio',
      value: isSelected,
      enabled: onChanged != null,
      onChanged: onChanged == null ? null : (_) => onChanged!(value),
      activeColor: activeColor,
    );
  }
}
