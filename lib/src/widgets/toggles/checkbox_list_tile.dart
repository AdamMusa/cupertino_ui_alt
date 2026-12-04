import 'package:flutter/widgets.dart';

import '../layout/list_tile.dart';
import 'checkbox.dart';

/// Material-API-compatible combination of [ListTile] + [Checkbox].
class CheckboxListTile extends StatelessWidget {
  const CheckboxListTile({
    super.key,
    required this.value,
    required this.onChanged,
    this.title,
    this.subtitle,
  });

  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final Widget? title;
  final Widget? subtitle;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: title,
      subtitle: subtitle,
      trailing: Checkbox(value: value, onChanged: onChanged),
      onTap: onChanged == null ? null : () => onChanged!(!(value ?? false)),
    );
  }
}
