// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_color_well.dart';
library;

import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoColorWell] as a real `UIColorWell` (iOS) or
/// `NSColorWell` (macOS).
///
/// Not a public widget: [CupertinoColorWell] builds it when the running system
/// can supply the well, and paints a swatch otherwise.
class NativeCupertinoColorWell extends StatefulWidget {
  /// Creates the native backing for a [CupertinoColorWell].
  const NativeCupertinoColorWell({
    super.key,
    required this.color,
    required this.onChanged,
    required this.supportsAlpha,
    required this.title,
  });

  /// The colour the well shows.
  final Color color;

  /// Called with each colour the user moves through in the picker. Null
  /// disables the well.
  final ValueChanged<Color>? onChanged;

  /// Whether the picker offers an opacity slider, or null to leave the
  /// system's own setting alone.
  final bool? supportsAlpha;

  /// What the picker is picking a colour for.
  final String? title;

  @override
  State<NativeCupertinoColorWell> createState() => _NativeCupertinoColorWellState();
}

class _NativeCupertinoColorWellState extends State<NativeCupertinoColorWell>
    implements ColorWellEvents {
  NativePropertyPush<ColorWellProperties> _bind(String suffix) {
    ColorWellEvents.setUp(this, messageChannelSuffix: suffix);
    return ColorWellApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    ColorWellEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onColorChanged(int color) {
    // The well has already shown the colour it is reporting. As with every
    // other control here, the parent decides whether the change sticks and the
    // rebuild pushes the authoritative colour back down.
    widget.onChanged?.call(Color(color));
  }

  @override
  Widget build(BuildContext context) {
    final ColorWellProperties properties = ColorWellProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      color: NativeCodec.encodeColor(widget.color, context),
      supportsAlpha: widget.supportsAlpha,
      title: widget.title,
      enabled: widget.onChanged != null,
    );

    // No Semantics wrapper beyond the label: a system well publishes its own
    // accessibility tree, and the title is the one thing this widget knows
    // that the control does not call itself.
    return NativeControlView<ColorWellProperties>(
      control: CupertinoNativeControl.colorWell,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
      semanticsLabel: widget.title,
    );
  }
}
