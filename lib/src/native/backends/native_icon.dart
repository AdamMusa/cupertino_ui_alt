// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_icon.dart';
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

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
class NativeCupertinoIcon extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: NativeControlView(
        control: CupertinoNativeControl.icon,
        // An icon is decoration, not a control: it must not take touches away
        // from whatever it sits inside -- a CupertinoButton, a list row.
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        semanticsLabel: semanticsLabel,
        properties: <String, Object?>{
          ...NativeCodec.themeProperties(context),
          'symbol': symbol,
          'pointSize': size,
          'color': NativeCodec.encodeColor(color, context),
          'weight': weight.name,
          'scale': scale.name,
          'textDirection': NativeCodec.encodeTextDirection(Directionality.of(context)),
        },
        onEvent: (String event, Object? arguments) {
          if (event == 'onSymbolUnavailable') {
            onSymbolUnavailable();
          }
        },
      ),
    );
  }
}
