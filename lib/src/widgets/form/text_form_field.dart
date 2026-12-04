import 'package:flutter/widgets.dart';

import '../textfield/input_decoration.dart';
import '../textfield/text_field.dart';
import 'form_field.dart';

/// Material-API-compatible mirror of `TextFormField`: a [TextField]
/// wired into the nearest [Form] via [FormField].
class TextFormField extends StatelessWidget {
  const TextFormField({
    super.key,
    this.controller,
    this.decoration = const InputDecoration(),
    this.obscureText = false,
    this.validator,
    this.onSaved,
    this.onChanged,
    this.initialValue,
  });

  final TextEditingController? controller;
  final InputDecoration decoration;
  final bool obscureText;
  final FormFieldValidator<String>? validator;
  final FormFieldSetter<String>? onSaved;
  final ValueChanged<String>? onChanged;
  final String? initialValue;

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      initialValue: controller?.text ?? initialValue ?? '',
      validator: validator,
      onSaved: onSaved,
      builder: (field) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              decoration: decoration,
              obscureText: obscureText,
              onChanged: (value) {
                field.didChange(value);
                onChanged?.call(value);
              },
            ),
            if (field.errorText != null)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 4),
                child: Text(
                  field.errorText!,
                  style: const TextStyle(color: Color(0xFFFF3B30), fontSize: 12),
                ),
              ),
          ],
        );
      },
    );
  }
}
