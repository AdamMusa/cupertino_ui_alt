import 'package:flutter/widgets.dart';

/// Minimal mirror of Material's `InputDecoration` shape, enough for call
/// sites written against Material to keep compiling against this
/// package's [TextField] unmodified. Only [hintText] is currently applied
/// (as the native placeholder); the rest are accepted but not yet used.
@immutable
class InputDecoration {
  const InputDecoration({this.hintText, this.labelText});

  final String? hintText;
  final String? labelText;
}
