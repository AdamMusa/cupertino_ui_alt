// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../checkbox.dart';
/// @docImport '../../radio.dart';
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoCheckbox] as a real `NSButton` with the `.switch`
/// button type, which is AppKit's checkbox.
///
/// macOS only. UIKit has no checkbox control, so on iOS a checkbox always
/// keeps upstream's Flutter-painted implementation.
class NativeCupertinoCheckbox extends StatefulWidget {
  /// Creates the native backing for a [CupertinoCheckbox].
  const NativeCupertinoCheckbox({
    super.key,
    required this.value,
    required this.tristate,
    required this.onChanged,
    required this.size,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
  });

  /// Whether the checkbox is checked, unchecked, or — when [tristate] — mixed.
  final bool? value;

  /// Whether [value] may be null, meaning a mixed state.
  final bool tristate;

  /// Called when the user toggles the checkbox. Null disables it.
  final ValueChanged<bool?>? onChanged;

  /// The box the checkbox must occupy, from upstream's own metric.
  final Size size;

  /// {@macro flutter.widgets.Semantics.label}
  final String? semanticLabel;

  /// {@macro flutter.widgets.Focus.focusNode}
  final FocusNode? focusNode;

  /// {@macro flutter.widgets.Focus.autofocus}
  final bool autofocus;

  /// Why this configuration cannot be rendered by a system checkbox, or null
  /// if it can.
  ///
  /// `NSButton`'s checkbox draws itself in the user's accent colour and offers
  /// no colour or shape customisation at all, so any checkbox that asks for a
  /// specific colour, border or shape keeps the Flutter painter. That is the
  /// honest trade: a recoloured "native" checkbox would have to be painted by
  /// Flutter anyway.
  static String? fallbackReason({
    required Object? activeColor,
    required Object? inactiveColor,
    required Object? checkColor,
    required Object? fillColor,
    required Object? side,
    required Object? shape,
    required Object? focusColor,
  }) {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'activeColor has no NSButton equivalent': activeColor != null,
      'inactiveColor has no NSButton equivalent': inactiveColor != null,
      'checkColor has no NSButton equivalent': checkColor != null,
      'fillColor has no NSButton equivalent': fillColor != null,
      'side has no NSButton equivalent': side != null,
      'shape has no NSButton equivalent': shape != null,
      'focusColor has no NSButton equivalent': focusColor != null,
    });
  }

  @override
  State<NativeCupertinoCheckbox> createState() => _NativeCupertinoCheckboxState();
}

class _NativeCupertinoCheckboxState extends State<NativeCupertinoCheckbox> {
  void _handleEvent(String event, Object? arguments) {
    if (event != 'onChanged') {
      return;
    }
    // AppKit reports its three states as 1 (on), 0 (off) and -1 (mixed), which
    // map onto CupertinoCheckbox's true / false / null.
    final bool? value = switch (arguments) {
      1 => true,
      0 => false,
      -1 => null,
      _ => null,
    };
    widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      canRequestFocus: widget.onChanged != null,
      child: Semantics(
        label: widget.semanticLabel,
        checked: widget.value ?? false,
        mixed: widget.tristate ? widget.value == null : null,
        enabled: widget.onChanged != null,
        child: SizedBox.fromSize(
          size: widget.size,
          child: NativeControlView(
            control: CupertinoNativeControl.checkbox,
            properties: <String, Object?>{
              ...NativeCodec.themeProperties(context),
              'value': switch (widget.value) {
                true => 1,
                false => 0,
                null => -1,
              },
              'tristate': widget.tristate,
              'enabled': widget.onChanged != null,
              'textDirection': NativeCodec.encodeTextDirection(Directionality.of(context)),
            },
            onEvent: _handleEvent,
          ),
        ),
      ),
    );
  }
}

/// Renders a [CupertinoRadio]'s appearance with a real `NSButton` of the
/// `.radio` button type.
///
/// macOS only, for the same reason as [NativeCupertinoCheckbox]: UIKit has no
/// radio control.
///
/// Unlike the other backends this one is **display-only**: it draws, and it
/// does not handle its own clicks. A radio is not a self-contained control —
/// picking one deselects its siblings, and that logic lives in [RawRadio] and
/// the [RadioGroup] registry above it, together with toggleable handling,
/// focus traversal and mutually-exclusive semantics. Letting an `NSButton`
/// take the click would mean reimplementing all of that against AppKit and
/// getting it subtly wrong. So upstream keeps driving the behaviour and only
/// the pixels come from AppKit, which is the part a user can actually see.
class NativeCupertinoRadio extends StatelessWidget {
  /// Creates the native appearance for a [CupertinoRadio].
  const NativeCupertinoRadio({
    super.key,
    required this.selected,
    required this.enabled,
    required this.focused,
    required this.size,
  });

  /// Whether this radio is the selected one of its group.
  final bool selected;

  /// Whether the radio is interactive. Drawn dimmed when false.
  final bool enabled;

  /// Whether [RawRadio] currently holds focus, so AppKit can draw its ring.
  final bool focused;

  /// The box the radio must occupy, from upstream's own metric.
  final Size size;

  /// Why this configuration cannot be rendered by a system radio, or null if
  /// it can.
  static String? fallbackReason({
    required Object? activeColor,
    required Object? inactiveColor,
    required Object? fillColor,
    required Object? focusColor,
    required bool useCheckmarkStyle,
  }) {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'activeColor has no NSButton equivalent': activeColor != null,
      'inactiveColor has no NSButton equivalent': inactiveColor != null,
      'fillColor has no NSButton equivalent': fillColor != null,
      'focusColor has no NSButton equivalent': focusColor != null,
      // useCheckmarkStyle draws a checkmark instead of a filled dot, which is
      // an iOS list idiom with no AppKit radio equivalent.
      'useCheckmarkStyle has no NSButton equivalent': useCheckmarkStyle,
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.fromSize(
      size: size,
      child: NativeControlView(
        control: CupertinoNativeControl.radio,
        // Display-only: the click belongs to RawRadio's gesture handling, so
        // the platform view must not consume it.
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        properties: <String, Object?>{
          ...NativeCodec.themeProperties(context),
          'selected': selected,
          'enabled': enabled,
          'focused': focused,
          'textDirection': NativeCodec.encodeTextDirection(Directionality.of(context)),
        },
      ),
    );
  }
}
