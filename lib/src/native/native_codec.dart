// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart';

import '../colors.dart';
import '../theme.dart';
import 'generated/cupertino_native.g.dart';
import 'sf_symbols.dart';

/// Encoding helpers shared by every native backend.
///
/// These turn the Flutter types a widget holds — a [Color] that may be a
/// [CupertinoDynamicColor], a [TextDirection], a [FontWeight] — into the
/// generated wire types in `generated/cupertino_native.g.dart`. Keeping the
/// conversions here means a control never spells one out itself, and the
/// generated enums mean a conversion that misses a case does not compile.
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
  static NativeTheme theme(BuildContext context) {
    final CupertinoThemeData theme = CupertinoTheme.of(context);
    return NativeTheme(
      brightness: brightness(
        theme.brightness ?? MediaQuery.platformBrightnessOf(context),
      ),
      textScaleFactor: MediaQuery.textScalerOf(context).scale(1.0),
      // No primaryColor. Every control that takes a colour from the theme is
      // given it already resolved -- CupertinoButton works out its own
      // effectiveForegroundColor upstream and passes that down -- so sending
      // the accent again would be encoding a colour on every rebuild of every
      // control for nobody to read. Keeping upstream's resolution
      // authoritative is also the only way a theme change means here exactly
      // what it means there.
    );
  }

  /// The plain string [child] shows, or null if it is not plain text.
  ///
  /// A native control holds a string, not a widget tree. A [Text] with a
  /// `data` string has a native form; a `Text.rich` does not, because
  /// flattening its spans would lose the per-span styling the caller asked
  /// for, and neither does anything else.
  static String? titleOf(Widget child) {
    if (child is! Text) {
      return null;
    }
    return child.textSpan == null ? child.data : null;
  }

  /// The SF Symbol [child] draws, or null if it draws something else.
  ///
  /// Covers both [CupertinoIcon], which knows its own symbol, and [Icon], whose
  /// glyph is looked up in [CupertinoSfSymbols].
  static String? symbolOf(Widget child) {
    if (child case final CupertinoIconLabel label) {
      return label.symbolName;
    }
    if (child is Icon) {
      return CupertinoSfSymbols.nameFor(child.icon);
    }
    return null;
  }

  /// The appearance a control is pinned to.
  static NativeBrightness brightness(Brightness brightness) {
    return switch (brightness) {
      Brightness.light => NativeBrightness.light,
      Brightness.dark => NativeBrightness.dark,
    };
  }

  /// The reading direction a control lays itself out in.
  static NativeTextDirection textDirection(TextDirection direction) {
    return switch (direction) {
      TextDirection.ltr => NativeTextDirection.ltr,
      TextDirection.rtl => NativeTextDirection.rtl,
    };
  }

  /// One of the nine `FontWeight` steps, or null when the caller named none.
  ///
  /// Spelled out rather than sent as `FontWeight.index`, which made the wire
  /// format depend on the order of a Flutter enum this package does not own.
  static NativeFontWeight? fontWeight(FontWeight? weight) {
    if (weight == null) {
      return null;
    }
    return switch (weight.value) {
      100 => NativeFontWeight.w100,
      200 => NativeFontWeight.w200,
      300 => NativeFontWeight.w300,
      400 => NativeFontWeight.w400,
      500 => NativeFontWeight.w500,
      600 => NativeFontWeight.w600,
      700 => NativeFontWeight.w700,
      800 => NativeFontWeight.w800,
      900 => NativeFontWeight.w900,
      // FontWeight is a closed set of those nine today, but it is Flutter's
      // enum and not this package's, so an unknown step rounds to regular
      // rather than throwing inside a build.
      _ => NativeFontWeight.w400,
    };
  }

  /// Insets in logical pixels.
  static NativeEdgeInsets insets(EdgeInsets padding) {
    return NativeEdgeInsets(
      left: padding.left,
      top: padding.top,
      right: padding.right,
      bottom: padding.bottom,
    );
  }
}
