// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_icon.dart';
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';
import '../sf_symbols.dart';

/// Renders an SF Symbol with a real `UIImageView` (iOS) or `NSImageView`
/// (macOS).
///
/// This is not a public widget; [CupertinoIcon] builds it. It reports back when
/// the system does not have the symbol, which is the one failure the Dart side
/// cannot predict: the table of names is built from this Mac's catalogue, while
/// the device running the app may be older than the symbol.
class NativeCupertinoIcon extends StatefulWidget {
  /// Creates the native backing for a [CupertinoIcon].
  const NativeCupertinoIcon({
    super.key,
    required this.symbol,
    required this.size,
    required this.color,
    required this.weight,
    required this.scale,
    required this.onSymbolUnavailable,
    this.semanticsLabel,
  });

  /// The SF Symbol name, as `UIImage(systemName:)` takes it.
  final String symbol;

  /// The side of the square box the symbol is drawn in, which is the size an
  /// [Icon] would have occupied.
  final double size;

  /// The symbol's colour. Already resolved against the context.
  final Color color;

  /// The symbol's weight.
  final CupertinoSymbolWeight weight;

  /// The symbol's scale.
  final CupertinoSymbolScale scale;

  /// Called when the running OS has no symbol by this name, so the caller can
  /// fall back to the bundled font glyph.
  final VoidCallback onSymbolUnavailable;

  /// The label to publish for accessibility, if the Flutter widget had one.
  final String? semanticsLabel;

  @override
  State<NativeCupertinoIcon> createState() => _NativeCupertinoIconState();
}

/// Stateful only so that the object registered to receive the native view's
/// events outlives a rebuild. The widget itself is replaced on every build,
/// and the registration is made once, when the platform view is created.
class _NativeCupertinoIconState extends State<NativeCupertinoIcon> implements IconEvents {
  NativePropertyPush<IconProperties> _bind(String suffix) {
    IconEvents.setUp(this, messageChannelSuffix: suffix);
    return IconApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    IconEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onSymbolUnavailable(String symbol) {
    // Which symbol is not in question -- this view draws one -- but the
    // protocol carries the name, and the caller's job is to stop asking for
    // this symbol natively.
    widget.onSymbolUnavailable();
  }

  /// The wire form of [CupertinoSymbolWeight].
  ///
  /// Both enums are the nine `UIImage.SymbolWeight` steps in the same order,
  /// but a `switch` rather than an index keeps the two from drifting: a case
  /// added to either stops this compiling.
  static NativeSymbolWeight _weight(CupertinoSymbolWeight weight) {
    return switch (weight) {
      CupertinoSymbolWeight.ultraLight => NativeSymbolWeight.ultraLight,
      CupertinoSymbolWeight.thin => NativeSymbolWeight.thin,
      CupertinoSymbolWeight.light => NativeSymbolWeight.light,
      CupertinoSymbolWeight.regular => NativeSymbolWeight.regular,
      CupertinoSymbolWeight.medium => NativeSymbolWeight.medium,
      CupertinoSymbolWeight.semibold => NativeSymbolWeight.semibold,
      CupertinoSymbolWeight.bold => NativeSymbolWeight.bold,
      CupertinoSymbolWeight.heavy => NativeSymbolWeight.heavy,
      CupertinoSymbolWeight.black => NativeSymbolWeight.black,
    };
  }

  /// The wire form of [CupertinoSymbolScale].
  static NativeSymbolScale _scale(CupertinoSymbolScale scale) {
    return switch (scale) {
      CupertinoSymbolScale.small => NativeSymbolScale.small,
      CupertinoSymbolScale.medium => NativeSymbolScale.medium,
      CupertinoSymbolScale.large => NativeSymbolScale.large,
    };
  }

  @override
  Widget build(BuildContext context) {
    final IconProperties properties = IconProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      symbol: widget.symbol,
      pointSize: widget.size,
      color: NativeCodec.encodeColor(widget.color, context),
      weight: _weight(widget.weight),
      scale: _scale(widget.scale),
    );

    return SizedBox.square(
      dimension: widget.size,
      child: NativeControlView<IconProperties>(
        control: CupertinoNativeControl.icon,
        // An icon is decoration, not a control: it must not take touches away
        // from whatever it sits inside -- a CupertinoButton, a list row.
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        semanticsLabel: widget.semanticsLabel,
        properties: properties,
        bind: _bind,
        unbind: _unbind,
      ),
    );
  }
}
