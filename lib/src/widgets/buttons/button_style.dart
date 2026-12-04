import 'package:flutter/widgets.dart';

/// Minimal mirror of Material's `ButtonStyle` shape, so code written
/// against Material keeps compiling unmodified against this package's
/// button widgets. Styling itself is sourced natively (see NativeButton's
/// per-variant style on the Swift side); these fields are accepted for API
/// compatibility only and are not yet applied.
@immutable
class ButtonStyle {
  const ButtonStyle({this.backgroundColor, this.foregroundColor});

  final Color? backgroundColor;
  final Color? foregroundColor;
}
