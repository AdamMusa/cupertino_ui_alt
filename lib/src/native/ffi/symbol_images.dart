// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_icon.dart';
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'native_bindings.dart';

/// The SF Symbols this process has already asked the system to draw.
///
/// [CupertinoIcon] used to be a platform view per icon — a `UIImageView`
/// holding one still picture. #44 measured what that costs: every embedded
/// view splits Flutter's layer tree into another surface plus an overlay, the
/// iOS embedder commits all of them on the platform thread each frame, and the
/// bill scales with how many views are on screen rather than with how hard any
/// one of them works. Icons are the worst possible shape for that, because a
/// screen has dozens and none of them ever moves on its own.
///
/// So the symbol is rasterised once, by UIKit or AppKit, and Flutter draws the
/// pixels from then on. Nothing is imitated: these are the bytes
/// `UIImage(systemName:)` produces at the configuration asked for. What is
/// given up is a live view that would re-render itself, and a symbol does not
/// need one — its shape depends on the name, the point size, the weight, the
/// scale, the pixel ratio and the layout direction, and every one of those is
/// in the key below. Colour is not, because the raster is tinted at draw time
/// with [BlendMode.srcIn]; one raster therefore serves a symbol in every
/// colour it is ever drawn in, which is most of why this cache pays.
abstract final class CupertinoSymbolImages {
  /// How many rasters to keep.
  ///
  /// A 24-point icon at a pixel ratio of 3 is about 20 KB, so this is a few
  /// megabytes at worst and far less in practice: an app draws the same dozen
  /// symbols at the same two or three sizes. The cap is here so that a screen
  /// animating an icon's size cannot grow the map without bound.
  static const int _maximumEntries = 512;

  /// Rasters by [keyFor], in insertion order — Dart's maps iterate that way,
  /// which is what makes the eviction below the oldest entry rather than an
  /// arbitrary one.
  static final Map<String, ui.Image> _images = <String, ui.Image>{};

  /// The work in progress, by key, so a symbol drawn twenty times on one
  /// screen is rasterised once and the other nineteen wait for that one.
  ///
  /// A `Set` of keys was not enough, and the difference was a bug: a second
  /// caller has to be told *what happened*, and "someone else is already
  /// doing this" is not the same answer as "this symbol does not exist".
  /// Conflating them made every icon after the first fall back to the font
  /// for good, which is the whole of #126.
  static final Map<String, Future<bool>> _inFlight = <String, Future<bool>>{};

  /// Symbols this OS turned out not to have.
  ///
  /// A property of the running system rather than of one widget: once a symbol
  /// is known to be missing, every icon asking for it should go straight to
  /// the font instead of asking again.
  static final Set<String> _unavailable = <String>{};

  /// The identity of one raster.
  static String keyFor({
    required String symbol,
    required double pointSize,
    required int weight,
    required int scale,
    required double pixelRatio,
    required bool rightToLeft,
  }) {
    final String direction = rightToLeft ? 'rtl' : 'ltr';
    return '$symbol|$pointSize|$weight|$scale|$pixelRatio|$direction';
  }

  /// The raster for [key] if it has already been made, and null otherwise.
  ///
  /// Synchronous, so a cached icon costs a map lookup in `build` and draws in
  /// the same frame it is asked for.
  static ui.Image? lookup(String key) => _images[key];

  /// Whether this OS has already said it has no symbol by this name.
  static bool isUnavailable(String symbol) => _unavailable.contains(symbol);

  /// Makes the raster for [key], unless it exists or is already being made.
  ///
  /// Completes with true when there is now an image under [key], and false
  /// when the symbol turned out to be unavailable or could not be drawn — the
  /// caller draws the bundled font glyph in that case, which is what it was
  /// already drawing while this ran.
  static Future<bool> resolve({
    required String key,
    required String symbol,
    required double pointSize,
    required int weight,
    required int scale,
    required double pixelRatio,
    required bool rightToLeft,
  }) {
    if (_images.containsKey(key)) {
      return Future<bool>.value(true);
    }
    if (_unavailable.contains(symbol)) {
      return Future<bool>.value(false);
    }
    // Every caller for a key gets the same future, so twenty icons showing one
    // symbol rasterise it once and all twenty are told the same thing.
    final Future<bool>? running = _inFlight[key];
    if (running != null) {
      return running;
    }
    final Future<bool> work = _rasterize(
      key: key,
      symbol: symbol,
      pointSize: pointSize,
      weight: weight,
      scale: scale,
      pixelRatio: pixelRatio,
      rightToLeft: rightToLeft,
    );
    _inFlight[key] = work;
    return work;
  }

  static Future<bool> _rasterize({
    required String key,
    required String symbol,
    required double pointSize,
    required int weight,
    required int scale,
    required double pixelRatio,
    required bool rightToLeft,
  }) async {
    try {
      final SymbolRaster? raster = (debugRasterize ?? NativeBindings.rasterizeSymbol)(
        symbol: symbol,
        pointSize: pointSize,
        weight: weight,
        scale: scale,
        pixelRatio: pixelRatio,
        rightToLeft: rightToLeft,
      );
      if (raster == null) {
        // Null is the one failure the Dart side cannot predict: the name table
        // is built from the catalogue on the machine that built the package,
        // and the device can be older than the symbol.
        _unavailable.add(symbol);
        return false;
      }
      final ui.Image image = await _decode(raster);
      // Another build may have resolved the same key while this awaited; keep
      // the one already in the map so that the ui.Image a widget is holding
      // does not become the one that gets disposed.
      if (_images.containsKey(key)) {
        image.dispose();
        return true;
      }
      _evictIfFull();
      _images[key] = image;
      return true;
    } finally {
      _inFlight.remove(key);
    }
  }

  static Future<ui.Image> _decode(SymbolRaster raster) {
    final Completer<ui.Image> completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      raster.bytes,
      raster.width,
      raster.height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  static void _evictIfFull() {
    while (_images.length >= _maximumEntries) {
      final String oldest = _images.keys.first;
      _images.remove(oldest)?.dispose();
    }
  }

  /// Stands in for the native rasteriser. For tests, which have no native
  /// side at all — `flutter test` links no plugin, so the real call always
  /// reports the symbol missing and nothing about the caching can be
  /// exercised through it.
  @visibleForTesting
  static SymbolRaster? Function({
    required String symbol,
    required double pointSize,
    required int weight,
    required int scale,
    required double pixelRatio,
    required bool rightToLeft,
  })?
  debugRasterize;

  /// Throws away every raster. For tests.
  @visibleForTesting
  static void clear() {
    for (final ui.Image image in _images.values) {
      image.dispose();
    }
    _images.clear();
    _inFlight.clear();
    _unavailable.clear();
  }
}
