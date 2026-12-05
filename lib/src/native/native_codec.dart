// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart';

import '../colors.dart';
import '../theme.dart';

/// Encoding helpers shared by every native backend.
///
/// The platform-view creation parameters and the `setProperties` payloads both
/// travel over [StandardMessageCodec], so everything has to reduce to its
/// primitives. These helpers keep that encoding in one place and identical on
/// both sides of the bridge.
abstract final class NativeCodec {
  /// Encodes [color] as a 32-bit ARGB integer, the form `UIColor`/`NSColor` are
  /// reconstructed from natively.
  ///
  /// [CupertinoDynamicColor]s are resolved against [context] first, so the
  /// value sent down already accounts for brightness, contrast and interface
  /// elevation. The native side therefore never has to know about Flutter's
  /// colour resolution.
  static int? encodeColor(Color? color, BuildContext context) {
    if (color == null) {
      return null;
    }
    final Color resolved = CupertinoDynamicColor.maybeResolve(color, context) ?? color;
    // Color's channels are doubles in the 0..1 range; ARGB wants 0..255.
    int channel(double value) => (value * 255.0).round().clamp(0, 255);
    return (channel(resolved.a) << 24) |
        (channel(resolved.r) << 16) |
        (channel(resolved.g) << 8) |
        channel(resolved.b);
  }

  /// The properties every native control needs in order to match the
  /// surrounding Flutter theme.
  ///
  /// A system control left to its own devices picks up the *process* appearance
  /// and the *system* accent colour. That is wrong whenever the app has set a
  /// [CupertinoThemeData] of its own — a dark-themed app inside a light-mode
  /// system would otherwise get light switches. Sending the resolved theme down
  /// makes the native control follow Flutter, which is the behaviour a reader
  /// of `CupertinoTheme.of(context)` expects.
  static Map<String, Object?> themeProperties(BuildContext context) {
    final CupertinoThemeData theme = CupertinoTheme.of(context);
    return <String, Object?>{
      'brightness': (theme.brightness ?? MediaQuery.platformBrightnessOf(context)).name,
      'primaryColor': encodeColor(theme.primaryColor, context),
      'textScaleFactor': MediaQuery.textScalerOf(context).scale(1.0),
    };
  }

  /// Encodes [brightness] as the string the native side switches on.
  static String encodeBrightness(Brightness brightness) => brightness.name;

  /// Encodes [textDirection] as the string the native side switches on.
  static String encodeTextDirection(TextDirection direction) => direction.name;
}
