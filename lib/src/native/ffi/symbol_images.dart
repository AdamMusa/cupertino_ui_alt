// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_icon.dart';
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../sf_symbol_composites.dart';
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
///
/// Ten glyphs are drawn from two symbols rather than one -- see
/// [CupertinoSymbolComposite]. Those are composed here, after both halves have
/// come back from the system, and the result is cached exactly like a plain
/// raster: the composing happens once per configuration, not per frame.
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
  ///
  /// [composite] replaces [symbol] in the key when there is one, and carries
  /// every number the recipe is made of, so tuning a recipe cannot hand back
  /// a raster composed from the old one.
  static String keyFor({
    required String symbol,
    required double pointSize,
    required int weight,
    required int scale,
    required double pixelRatio,
    required bool rightToLeft,
    CupertinoSymbolComposite? composite,
  }) {
    final String direction = rightToLeft ? 'rtl' : 'ltr';
    final String what = composite?.cacheKey ?? symbol;
    return '$what|$pointSize|$weight|$scale|$pixelRatio|$direction';
  }

  /// The raster for [key] if it has already been made, and null otherwise.
  ///
  /// Synchronous, so a cached icon costs a map lookup in `build` and draws in
  /// the same frame it is asked for.
  static ui.Image? lookup(String key) => _images[key];

  /// Whether this OS has already said it has no symbol by this name, or -- for
  /// a composite -- is missing one of the two halves it is built from.
  static bool isUnavailable(String symbol, {CupertinoSymbolComposite? composite}) =>
      _unavailable.contains(composite?.cacheKey ?? symbol);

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
    CupertinoSymbolComposite? composite,
  }) {
    if (_images.containsKey(key)) {
      return Future<bool>.value(true);
    }
    if (_unavailable.contains(composite?.cacheKey ?? symbol)) {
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
      composite: composite,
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
    CupertinoSymbolComposite? composite,
  }) async {
    try {
      SymbolRaster? ask(String name) {
        return (debugRasterize ?? NativeBindings.rasterizeSymbol)(
          symbol: name,
          pointSize: pointSize,
          weight: weight,
          scale: scale,
          pixelRatio: pixelRatio,
          rightToLeft: rightToLeft,
        );
      }

      final SymbolRaster? raster = ask(composite?.outer ?? symbol);
      // A composite needs both halves, and an OS that has one but not the
      // other can draw neither picture -- so the recipe, not the half, is what
      // goes on the unavailable list.
      final SymbolRaster? innerRaster = composite == null ? null : ask(composite.inner);
      if (raster == null || (composite != null && innerRaster == null)) {
        // Null is the one failure the Dart side cannot predict: the name table
        // is built from the catalogue on the machine that built the package,
        // and the device can be older than the symbol.
        _unavailable.add(composite?.cacheKey ?? symbol);
        return false;
      }
      final ui.Image image = composite == null
          ? await _decode(raster)
          : await _compose(raster, innerRaster!, composite);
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

  /// Draws [inner] into the middle of [outer] by [recipe].
  ///
  /// The two halves arrive as separate rasters because that is what the system
  /// draws; putting them together is arithmetic on their pixel sizes, and the
  /// arithmetic is here rather than in Swift so it runs under `flutter test`
  /// like the rest of this class.
  static Future<ui.Image> _compose(
    SymbolRaster outer,
    SymbolRaster inner,
    CupertinoSymbolComposite recipe,
  ) async {
    final ui.Image outerImage = await _decode(outer);
    final ui.Image innerImage = await _decode(inner);
    final double width = outer.width.toDouble();
    final double height = outer.height.toDouble();
    // The inner symbol fits a centred box of the shorter side, keeping its own
    // aspect: `checkmark` is much wider than it is tall, and a box that
    // stretched it to square would not be the system's artwork any more.
    final double box = (width < height ? width : height) * recipe.innerFraction;
    final double aspect = inner.width / inner.height;
    final double innerWidth = aspect >= 1.0 ? box : box * aspect;
    final double innerHeight = aspect >= 1.0 ? box / aspect : box;
    final ui.Rect destination = ui.Rect.fromLTWH(
      (width - innerWidth) / 2 + recipe.innerDx * width,
      (height - innerHeight) / 2 + recipe.innerDy * height,
      innerWidth,
      innerHeight,
    );
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final ui.Canvas canvas = ui.Canvas(recorder);
    // The layer is what `dstOut` punches through. Without it the knockout
    // would reach whatever is behind the icon rather than only the outer
    // symbol, which on a dark background is a hole rather than a glyph.
    canvas.saveLayer(ui.Rect.fromLTWH(0.0, 0.0, width, height), ui.Paint());
    canvas.drawImage(outerImage, ui.Offset.zero, ui.Paint());
    canvas.drawImageRect(
      innerImage,
      ui.Rect.fromLTWH(0.0, 0.0, inner.width.toDouble(), inner.height.toDouble()),
      destination,
      ui.Paint()
        ..blendMode = recipe.knockout ? ui.BlendMode.dstOut : ui.BlendMode.srcOver
        ..filterQuality = ui.FilterQuality.high,
    );
    canvas.restore();
    final ui.Picture picture = recorder.endRecording();
    final ui.Image composed = await picture.toImage(outer.width, outer.height);
    picture.dispose();
    outerImage.dispose();
    innerImage.dispose();
    return composed;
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
