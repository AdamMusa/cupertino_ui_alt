import 'package:flutter/widgets.dart';

import 'form.dart';

typedef FormFieldValidator<T> = String? Function(T? value);
typedef FormFieldSetter<T> = void Function(T? value);
typedef FormFieldBuilder<T> = Widget Function(FormFieldState<T> field);

/// Material-API-compatible mirror of `FormField<T>`: registers itself
/// with the nearest [Form] so `Form.of(context).validate()`/`save()` can
/// reach it.
class FormField<T> extends StatefulWidget {
  const FormField({
    super.key,
    required this.builder,
    this.validator,
    this.onSaved,
    this.initialValue,
  });

  final FormFieldBuilder<T> builder;
  final FormFieldValidator<T>? validator;
  final FormFieldSetter<T>? onSaved;
  final T? initialValue;

  @override
  FormFieldState<T> createState() => FormFieldState<T>();
}

class FormFieldState<T> extends State<FormField<T>> {
  T? _value;
  String? _errorText;
  FormState? _form;

  T? get value => _value;
  String? get errorText => _errorText;

  @override
  void initState() {
    super.initState();
    _value = widget.initialValue;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final form = context.findAncestorStateOfType<FormState>();
    if (form != _form) {
      _form?.unregister(this);
      _form = form;
      _form?.register(this);
    }
  }

  @override
  void dispose() {
    _form?.unregister(this);
    super.dispose();
  }

  void didChange(T? value) {
    setState(() => _value = value);
  }

  bool validate() {
    setState(() => _errorText = widget.validator?.call(_value));
    return _errorText == null;
  }

  void save() => widget.onSaved?.call(_value);

  void reset() {
    setState(() {
      _value = widget.initialValue;
      _errorText = null;
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(this);
}
