// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:ffi';
import 'dart:io' show Platform;

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';

import '../native_control.dart';

/// The C ABI exported by the plugin's Swift sources, as declared in
/// `ios/Classes/include/cupertino_ui_alt/cupertino_ui_alt.h`.
///
/// These calls are deliberately **not** on a [MethodChannel]. Everything here
/// is a synchronous read of a system trait that a widget needs during `build`,
/// where awaiting a channel round trip is not an option — you cannot await
/// inside `build`, and a one-frame-late accent colour is a visible flicker.
///
/// Rendering goes through the platform views in `native_view.dart` instead —
/// with one exception, [rasterizeSymbol], which is there because an icon is a
/// still picture and a platform view per icon is what made a control-dense
/// screen drop frames (#44).
typedef _BoolQuery = int Function();
typedef _IntQuery = int Function();
typedef _ColorQuery = int Function();
typedef _DoubleQuery = double Function();
typedef _DoubleQueryOf = double Function(int which);
typedef _DoubleQueryOfDouble = double Function(double value);
typedef _DoubleQueryOf3 = double Function(int a, int b, int c);
typedef _HapticCall = void Function(int style);
typedef _RasterizeNative =
    Pointer<Uint8> Function(
      Pointer<Utf8> name,
      Double pointSize,
      Int32 weight,
      Int32 scale,
      Double pixelRatio,
      Int32 rightToLeft,
      Pointer<Int32> outWidth,
      Pointer<Int32> outHeight,
    );
typedef _Rasterize =
    Pointer<Uint8> Function(
      Pointer<Utf8> name,
      double pointSize,
      int weight,
      int scale,
      double pixelRatio,
      int rightToLeft,
      Pointer<Int32> outWidth,
      Pointer<Int32> outHeight,
    );
typedef _FreeSymbol = void Function(Pointer<Uint8> pixels);

/// Lazily resolved handles to the native symbols.
///
/// Both platforms link the plugin's Swift statically into the host binary, so
/// the symbols live in the running process and there is no library to open.
/// Every lookup is tolerant: if the plugin's native side is missing — an
/// unregistered plugin, a `flutter test` run, a platform with no backend — the
/// getters below report "unavailable" rather than throwing, and callers use
/// Flutter's own values instead.
abstract final class NativeBindings {
  static final _Symbols? _symbols = _resolve();

  static _Symbols? _resolve() {
    if (kIsWeb || (!Platform.isIOS && !Platform.isMacOS)) {
      return null;
    }
    try {
      final DynamicLibrary process = DynamicLibrary.process();
      return _Symbols(
        osVersion: process.lookupFunction<Int32 Function(), _IntQuery>(
          'cupertino_ui_alt_os_version',
        ),
        isDarkMode: process.lookupFunction<Int32 Function(), _BoolQuery>(
          'cupertino_ui_alt_is_dark_mode',
        ),
        accentColor: process.lookupFunction<Int32 Function(), _ColorQuery>(
          'cupertino_ui_alt_accent_color',
        ),
        textScaleFactor: process.lookupFunction<Double Function(), _DoubleQuery>(
          'cupertino_ui_alt_text_scale_factor',
        ),
        isReduceMotionEnabled: process.lookupFunction<Int32 Function(), _BoolQuery>(
          'cupertino_ui_alt_is_reduce_motion_enabled',
        ),
        isReduceTransparencyEnabled: process.lookupFunction<Int32 Function(), _BoolQuery>(
          'cupertino_ui_alt_is_reduce_transparency_enabled',
        ),
        isIncreaseContrastEnabled: process.lookupFunction<Int32 Function(), _BoolQuery>(
          'cupertino_ui_alt_is_increase_contrast_enabled',
        ),
        systemBarHeight: process.lookupFunction<Double Function(Int32), _DoubleQueryOf>(
          'cupertino_ui_alt_system_bar_height',
        ),
        tabBarHeight: process.lookupFunction<Double Function(Double), _DoubleQueryOfDouble>(
          'cupertino_ui_alt_tab_bar_height',
        ),
        boxContentInset:
            process.lookupFunction<Double Function(Int32, Int32, Int32), _DoubleQueryOf3>(
              'cupertino_ui_alt_box_content_inset',
            ),
        triggerHaptic: process.lookupFunction<Void Function(Int32), _HapticCall>(
          'cupertino_ui_alt_trigger_haptic',
        ),
        rasterizeSymbol: process.lookupFunction<_RasterizeNative, _Rasterize>(
          'cupertino_ui_alt_rasterize_symbol',
        ),
        freeSymbol: process.lookupFunction<Void Function(Pointer<Uint8>), _FreeSymbol>(
          'cupertino_ui_alt_free_symbol',
        ),
      );
    } on ArgumentError {
      // Symbol not found: the plugin's native side is not linked in.
      return null;
    }
  }

  /// Whether the synchronous native bridge is usable in this process.
  static bool get isAvailable => _symbols != null;

  /// The version of the OS this process is running on.
  ///
  /// Null when the bridge is unavailable. This is the running system's
  /// version, not the SDK the app was built against — which is the
  /// distinction that decides whether a control introduced after this
  /// plugin's deployment floor actually has a backend here. See
  /// [CupertinoNativeControl.minimumIOS].
  static CupertinoOSVersion? get osVersion {
    final _Symbols? symbols = _symbols;
    if (symbols == null) {
      return null;
    }
    final int packed = symbols.osVersion();
    if (packed <= 0) {
      return null;
    }
    return CupertinoOSVersion(
      packed ~/ 10000,
      (packed ~/ 100) % 100,
      packed % 100,
    );
  }

  /// Whether the *system* is in dark mode, regardless of what the Flutter app's
  /// theme says.
  ///
  /// Null when the bridge is unavailable. Prefer
  /// `MediaQuery.platformBrightnessOf(context)` for ordinary theming; this is
  /// for the cases where you need the system value even though the app has
  /// overridden its own brightness.
  static bool? get isSystemDarkMode {
    final _Symbols? symbols = _symbols;
    return symbols == null ? null : symbols.isDarkMode() != 0;
  }

  /// The user's chosen system accent colour as a 32-bit ARGB value.
  ///
  /// Flutter exposes no equivalent. On macOS this is the "Accent colour"
  /// General setting; on iOS it is the key window's tint.
  static int? get accentColorValue {
    final _Symbols? symbols = _symbols;
    return symbols == null ? null : symbols.accentColor();
  }

  /// The system's preferred text scale.
  ///
  /// On iOS this reflects Dynamic Type. macOS has no Dynamic Type equivalent,
  /// so the native side reports `1.0` there.
  static double? get textScaleFactor {
    final _Symbols? symbols = _symbols;
    return symbols == null ? null : symbols.textScaleFactor();
  }

  /// Whether "Reduce Motion" is on.
  static bool? get isReduceMotionEnabled {
    final _Symbols? symbols = _symbols;
    return symbols == null ? null : symbols.isReduceMotionEnabled() != 0;
  }

  /// Whether "Reduce Transparency" is on.
  static bool? get isReduceTransparencyEnabled {
    final _Symbols? symbols = _symbols;
    return symbols == null ? null : symbols.isReduceTransparencyEnabled() != 0;
  }

  /// Whether "Increase Contrast" is on.
  ///
  /// This is what [CupertinoDynamicColor]'s high-contrast variants key off, and
  /// Flutter has no API that reports it.
  static bool? get isIncreaseContrastEnabled {
    final _Symbols? symbols = _symbols;
    return symbols == null ? null : symbols.isIncreaseContrastEnabled() != 0;
  }

  /// The height the system gives one of its standard bars, in points.
  ///
  /// `bar` is a `CupertinoSystemBar` index. Null when the bridge is
  /// unavailable, and null on a platform that has no such bar — AppKit has no
  /// counterpart to any of them, so macOS reports none.
  ///
  /// Asked of the bar rather than hardcoded because these are not constants:
  /// UIKit took the standard toolbar from 44 points to 48, and the navigation
  /// bar from 44 to 54, in iOS 26. A package that pins a system metric to the
  /// number it had when the package was written paints a box of the wrong size
  /// around a real control, which is what #78 was.
  static double? systemBarHeight(int bar) {
    final _Symbols? symbols = _symbols;
    if (symbols == null) {
      return null;
    }
    final double height = symbols.systemBarHeight(bar);
    // 0 is how the native side says "this platform has no such bar"; a
    // negative or absurd reading means something is wrong and the caller is
    // better off with its own Cupertino metric.
    return height > 0.0 && height < 1000.0 ? height : null;
  }

  /// The box a real `UITabBar` occupies when the bar sits in a bottom
  /// safe-area inset of [bottomInset], in points.
  ///
  /// Null when the bridge is unavailable, null on macOS, which has no bottom
  /// tab bar, and null before there is a window to measure in.
  ///
  /// Separate from [systemBarHeight] because a detached bar cannot answer it:
  /// whether the inset is added to the bar's own height depends on the iOS
  /// version and the device idiom, and the table is in the native bridge. The
  /// native side measures a real `UITabBarController` in the app's own key
  /// window instead of this package reproducing those rules. See #82.
  static double? tabBarHeight(double bottomInset) {
    final _Symbols? symbols = _symbols;
    if (symbols == null || bottomInset < 0.0 || !bottomInset.isFinite) {
      return null;
    }
    final double height = symbols.tabBarHeight(bottomInset);
    // Read the same way as [systemBarHeight]: 0 means "nothing to measure
    // here", and an absurd number means the caller is better off with its own
    // metric than with whatever this was.
    return height > 0.0 && height < 1000.0 ? height : null;
  }

  /// One edge of the content inset an `NSBox` gives what it contains, in
  /// points, or null when there is nothing to ask.
  ///
  /// `boxType` is a `NativeBoxType` index, `titlePosition` an
  /// `NSBox.TitlePosition` index, and `edge` is 0 left, 1 top, 2 right,
  /// 3 bottom — Flutter's order, not AppKit's geometry.
  ///
  /// Null on iOS, which has no `NSBox`, null for a separator, which holds
  /// nothing, and null when the bridge is unavailable. Measured, this is nine
  /// different answers across type and title position, which is why
  /// `CupertinoBox` asks instead of carrying a table. See #91.
  static double? boxContentInset({
    required int boxType,
    required int titlePosition,
    required int edge,
  }) {
    final _Symbols? symbols = _symbols;
    if (symbols == null) {
      return null;
    }
    final double inset = symbols.boxContentInset(boxType, titlePosition, edge);
    // 0 is "nothing to measure here" and is indistinguishable from a genuine
    // zero inset — which no measured box has, the smallest being 5. A
    // negative or absurd reading means something is wrong and the caller is
    // better off with its own layout.
    return inset > 0.0 && inset < 1000.0 ? inset : null;
  }

  /// Plays a haptic, synchronously.
  ///
  /// Does nothing when the bridge is unavailable, and nothing on macOS, which
  /// has no Taptic Engine outside the trackpad.
  static void triggerHaptic(int style) => _symbols?.triggerHaptic(style);

  /// Draws an SF Symbol and returns its pixels, or null if this OS has no
  /// symbol by that name.
  ///
  /// The bytes are premultiplied RGBA8888, top row first, [SymbolRaster.width]
  /// by [SymbolRaster.height] pixels — [ui.PixelFormat.rgba8888], ready for
  /// `ui.decodeImageFromPixels`. Only the alpha channel is meaningful: the
  /// caller tints with [BlendMode.srcIn], which is what `UIImageView` did with
  /// `.alwaysTemplate`.
  ///
  /// Synchronous and not cheap — this rasterises — so callers cache. The
  /// native buffer is copied into Dart's heap and released here, so the
  /// returned list outlives nothing.
  static SymbolRaster? rasterizeSymbol({
    required String symbol,
    required double pointSize,
    required int weight,
    required int scale,
    required double pixelRatio,
    required bool rightToLeft,
  }) {
    final _Symbols? symbols = _symbols;
    if (symbols == null) {
      return null;
    }
    final Pointer<Utf8> name = symbol.toNativeUtf8();
    final Pointer<Int32> outWidth = calloc<Int32>();
    final Pointer<Int32> outHeight = calloc<Int32>();
    try {
      final Pointer<Uint8> pixels = symbols.rasterizeSymbol(
        name,
        pointSize,
        weight,
        scale,
        pixelRatio,
        rightToLeft ? 1 : 0,
        outWidth,
        outHeight,
      );
      if (pixels == nullptr) {
        return null;
      }
      final int width = outWidth.value;
      final int height = outHeight.value;
      if (width <= 0 || height <= 0) {
        symbols.freeSymbol(pixels);
        return null;
      }
      try {
        // Copied rather than viewed: `asTypedList` is a window onto memory
        // this function is about to free, and `ui.decodeImageFromPixels` reads
        // it on another thread.
        final Uint8List bytes = Uint8List.fromList(
          pixels.asTypedList(width * height * 4),
        );
        return SymbolRaster(bytes: bytes, width: width, height: height);
      } finally {
        symbols.freeSymbol(pixels);
      }
    } finally {
      calloc.free(name);
      calloc.free(outWidth);
      calloc.free(outHeight);
    }
  }
}

/// The pixels of one rasterised SF Symbol. See [NativeBindings.rasterizeSymbol].
@immutable
class SymbolRaster {
  /// Wraps the bytes the native side drew.
  const SymbolRaster({
    required this.bytes,
    required this.width,
    required this.height,
  });

  /// Premultiplied RGBA8888, top row first.
  final Uint8List bytes;

  /// The raster's width in pixels, which is [width] / the device pixel ratio
  /// in logical pixels.
  final int width;

  /// The raster's height in pixels.
  final int height;
}

class _Symbols {
  _Symbols({
    required this.osVersion,
    required this.isDarkMode,
    required this.accentColor,
    required this.textScaleFactor,
    required this.isReduceMotionEnabled,
    required this.isReduceTransparencyEnabled,
    required this.isIncreaseContrastEnabled,
    required this.systemBarHeight,
    required this.tabBarHeight,
    required this.boxContentInset,
    required this.triggerHaptic,
    required this.rasterizeSymbol,
    required this.freeSymbol,
  });

  final _IntQuery osVersion;
  final _BoolQuery isDarkMode;
  final _ColorQuery accentColor;
  final _DoubleQuery textScaleFactor;
  final _BoolQuery isReduceMotionEnabled;
  final _BoolQuery isReduceTransparencyEnabled;
  final _BoolQuery isIncreaseContrastEnabled;
  final _DoubleQueryOf systemBarHeight;
  final _DoubleQueryOfDouble tabBarHeight;
  final _DoubleQueryOf3 boxContentInset;
  final _HapticCall triggerHaptic;
  final _Rasterize rasterizeSymbol;
  final _FreeSymbol freeSymbol;
}
