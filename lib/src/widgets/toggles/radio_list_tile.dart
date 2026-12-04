import 'package:flutter/widgets.dart';

import '../layout/list_tile.dart';
import 'radio.dart';

/// Material-API-compatible combination of [ListTile] + [Radio].
class RadioListTile<T> extends StatelessWidget {
  const RadioListTile({
    super.key,
    required this.value,
    required this.groupValue,
    required this.onChanged,
    this.title,
    this.subtitle,
  });

  final T value;
  final T? groupValue;
  final ValueChanged<T?>? onChanged;
  final Widget? title;
  final Widget? subtitle;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: title,
      subtitle: subtitle,
      trailing: Radio<T>(value: value, groupValue: groupValue, onChanged: onChanged),
      onTap: onChanged == null ? null : () => onChanged!(value),
    );
  }
}
