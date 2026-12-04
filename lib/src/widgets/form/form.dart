import 'package:flutter/widgets.dart';

import 'form_field.dart';

/// Material-API-compatible mirror of `Form`/`FormState`: tracks
/// registered [FormField]s so `validate()`/`save()`/`reset()` can run
/// across all of them at once, same pattern as Material's own Form.
class Form extends StatefulWidget {
  const Form({super.key, required this.child});

  final Widget child;

  static FormState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_FormScope>();
    assert(scope != null, 'No Form found in context');
    return scope!.formState;
  }

  @override
  State<Form> createState() => FormState();
}

class FormState extends State<Form> {
  final Set<FormFieldState<dynamic>> _fields = {};

  void register(FormFieldState<dynamic> field) => _fields.add(field);
  void unregister(FormFieldState<dynamic> field) => _fields.remove(field);

  bool validate() {
    var isValid = true;
    for (final field in _fields) {
      isValid = field.validate() && isValid;
    }
    return isValid;
  }

  void save() {
    for (final field in _fields) {
      field.save();
    }
  }

  void reset() {
    for (final field in _fields) {
      field.reset();
    }
  }

  @override
  Widget build(BuildContext context) {
    return _FormScope(formState: this, child: widget.child);
  }
}

class _FormScope extends InheritedWidget {
  const _FormScope({required this.formState, required super.child});

  final FormState formState;

  @override
  bool updateShouldNotify(_FormScope oldWidget) => true;
}
