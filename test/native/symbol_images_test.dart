// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:typed_data';

import 'dart:ui' as ui;

import 'package:cupertino_ui_alt/src/native/ffi/native_bindings.dart';
import 'package:cupertino_ui_alt/src/native/ffi/symbol_images.dart';
import 'package:cupertino_ui_alt/src/native/sf_symbol_composites.dart';
import 'package:flutter_test/flutter_test.dart';

/// A 1x1 opaque pixel, which is all these tests need a raster to be.
SymbolRaster _pixel() {
  return SymbolRaster(
    bytes: Uint8List.fromList(<int>[0, 0, 0, 255]),
    width: 1,
    height: 1,
  );
}

/// A square raster, every pixel opaque white.
///
/// White rather than black because the composed image is read back through
/// its alpha channel, and `BlendMode.dstOut` takes alpha away -- so what a
/// knockout did shows up as a transparent pixel whatever the colour was.
SymbolRaster _square(int side) {
  return SymbolRaster(
    bytes: Uint8List.fromList(
      List<int>.generate(side * side * 4, (int index) => 255),
    ),
    width: side,
    height: side,
  );
}

/// The alpha of one pixel of [image], as a 0-255 byte.
Future<int> _alphaAt(ui.Image image, int x, int y) async {
  final ByteData data = (await image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  ))!;
  return data.getUint8((y * image.width + x) * 4 + 3);
}

void main() {
  tearDown(() {
    CupertinoSymbolImages.debugRasterize = null;
    CupertinoSymbolImages.clear();
  });

  String keyFor(String symbol) {
    return CupertinoSymbolImages.keyFor(
      symbol: symbol,
      pointSize: 24.0,
      weight: 3,
      scale: 1,
      pixelRatio: 3.0,
      rightToLeft: false,
    );
  }

  Future<bool> resolve(String symbol) {
    return CupertinoSymbolImages.resolve(
      key: keyFor(symbol),
      symbol: symbol,
      pointSize: 24.0,
      weight: 3,
      scale: 1,
      pixelRatio: 3.0,
      rightToLeft: false,
    );
  }

  test('twenty icons of one symbol rasterise it once, and all twenty get it', () async {
    // The bug this is here for: a screen full of one symbol asks for it many
    // times in a single frame. The second caller onwards used to be told
    // "false", the widget read that as "this OS has no such symbol", and every
    // icon of that symbol fell back to the bundled font for the rest of the
    // process. On an icon-dense screen that was all of them. See #126.
    int calls = 0;
    CupertinoSymbolImages.debugRasterize = ({
      required String symbol,
      required double pointSize,
      required int weight,
      required int scale,
      required double pixelRatio,
      required bool rightToLeft,
    }) {
      calls += 1;
      return _pixel();
    };

    final List<Future<bool>> pending = <Future<bool>>[
      for (int i = 0; i < 20; i += 1) resolve('heart.fill'),
    ];
    final List<bool> results = await Future.wait(pending);

    expect(results, everyElement(isTrue));
    expect(calls, 1);
    expect(CupertinoSymbolImages.lookup(keyFor('heart.fill')), isNotNull);
    expect(CupertinoSymbolImages.isUnavailable('heart.fill'), isFalse);
  });

  test('a symbol the system does not have is reported once and remembered', () async {
    int calls = 0;
    CupertinoSymbolImages.debugRasterize = ({
      required String symbol,
      required double pointSize,
      required int weight,
      required int scale,
      required double pixelRatio,
      required bool rightToLeft,
    }) {
      calls += 1;
      return null;
    };

    expect(await resolve('not.a.symbol'), isFalse);
    expect(CupertinoSymbolImages.isUnavailable('not.a.symbol'), isTrue);
    // Asking again does not go back to the system.
    expect(await resolve('not.a.symbol'), isFalse);
    expect(calls, 1);
  });

  test('a cached raster resolves without asking the system again', () async {
    int calls = 0;
    CupertinoSymbolImages.debugRasterize = ({
      required String symbol,
      required double pointSize,
      required int weight,
      required int scale,
      required double pixelRatio,
      required bool rightToLeft,
    }) {
      calls += 1;
      return _pixel();
    };

    expect(await resolve('gear'), isTrue);
    expect(await resolve('gear'), isTrue);
    expect(calls, 1);
  });

  test('a composite asks for both halves and caches one image', () async {
    // The ten glyphs Apple draws both halves of: two rasters come back from
    // the system and one image goes into the cache, so the composing is paid
    // for once per configuration rather than once per frame.
    const CupertinoSymbolComposite recipe = CupertinoSymbolComposite(
      outer: 'square',
      inner: 'chart.bar',
      innerFraction: 0.54,
      knockout: false,
    );
    final List<String> asked = <String>[];
    CupertinoSymbolImages.debugRasterize = ({
      required String symbol,
      required double pointSize,
      required int weight,
      required int scale,
      required double pixelRatio,
      required bool rightToLeft,
    }) {
      asked.add(symbol);
      return _square(16);
    };

    final String key = CupertinoSymbolImages.keyFor(
      symbol: '',
      composite: recipe,
      pointSize: 24.0,
      weight: 3,
      scale: 1,
      pixelRatio: 3.0,
      rightToLeft: false,
    );
    expect(
      await CupertinoSymbolImages.resolve(
        key: key,
        symbol: '',
        composite: recipe,
        pointSize: 24.0,
        weight: 3,
        scale: 1,
        pixelRatio: 3.0,
        rightToLeft: false,
      ),
      isTrue,
    );
    expect(asked, <String>['square', 'chart.bar']);
    final ui.Image? composed = CupertinoSymbolImages.lookup(key);
    expect(composed, isNotNull);
    // The composite is the size of its outer half, not of the inner one.
    expect(composed!.width, 16);
    expect(composed.height, 16);
  });

  test('a knockout takes the inner glyph out of the outer one', () async {
    // Two solid white squares. Drawn over, the result is solid; knocked out,
    // the middle is gone -- which is the whole difference between
    // `chart_bar_square` and `chart_bar_square_fill`.
    CupertinoSymbolImages.debugRasterize = ({
      required String symbol,
      required double pointSize,
      required int weight,
      required int scale,
      required double pixelRatio,
      required bool rightToLeft,
    }) => _square(16);

    Future<ui.Image> composeWith({required bool knockout}) async {
      final CupertinoSymbolComposite recipe = CupertinoSymbolComposite(
        outer: 'square',
        inner: 'square',
        innerFraction: 0.5,
        knockout: knockout,
      );
      final String key = CupertinoSymbolImages.keyFor(
        symbol: '',
        composite: recipe,
        pointSize: 24.0,
        weight: 3,
        scale: 1,
        pixelRatio: 3.0,
        rightToLeft: false,
      );
      await CupertinoSymbolImages.resolve(
        key: key,
        symbol: '',
        composite: recipe,
        pointSize: 24.0,
        weight: 3,
        scale: 1,
        pixelRatio: 3.0,
        rightToLeft: false,
      );
      return CupertinoSymbolImages.lookup(key)!;
    }

    final ui.Image over = await composeWith(knockout: false);
    final ui.Image out = await composeWith(knockout: true);

    // The corner is outside the inner box either way, so it stays opaque.
    expect(await _alphaAt(over, 1, 1), 255);
    expect(await _alphaAt(out, 1, 1), 255);
    // The middle is where they differ.
    expect(await _alphaAt(over, 8, 8), 255);
    expect(await _alphaAt(out, 8, 8), 0);
  });

  test('a composite whose half the OS lacks falls back as a whole', () async {
    // An OS with the square but not the chart can draw neither picture, so the
    // recipe goes on the unavailable list rather than one of its halves --
    // otherwise `square` itself would be condemned for every other icon.
    const CupertinoSymbolComposite recipe = CupertinoSymbolComposite(
      outer: 'square',
      inner: 'chart.bar',
      innerFraction: 0.54,
      knockout: false,
    );
    CupertinoSymbolImages.debugRasterize = ({
      required String symbol,
      required double pointSize,
      required int weight,
      required int scale,
      required double pixelRatio,
      required bool rightToLeft,
    }) => symbol == 'chart.bar' ? null : _square(16);

    final String key = CupertinoSymbolImages.keyFor(
      symbol: '',
      composite: recipe,
      pointSize: 24.0,
      weight: 3,
      scale: 1,
      pixelRatio: 3.0,
      rightToLeft: false,
    );
    expect(
      await CupertinoSymbolImages.resolve(
        key: key,
        symbol: '',
        composite: recipe,
        pointSize: 24.0,
        weight: 3,
        scale: 1,
        pixelRatio: 3.0,
        rightToLeft: false,
      ),
      isFalse,
    );
    expect(
      CupertinoSymbolImages.isUnavailable('', composite: recipe),
      isTrue,
    );
    // The half that was there is untouched: other icons still draw it.
    expect(CupertinoSymbolImages.isUnavailable('square'), isFalse);
  });

  test('the key separates everything that changes the picture', () {
    String keyWith({
      String symbol = 'gear',
      double pointSize = 24.0,
      int weight = 3,
      int scale = 1,
      double pixelRatio = 3.0,
      bool rightToLeft = false,
    }) {
      return CupertinoSymbolImages.keyFor(
        symbol: symbol,
        pointSize: pointSize,
        weight: weight,
        scale: scale,
        pixelRatio: pixelRatio,
        rightToLeft: rightToLeft,
      );
    }

    final String base = keyWith();
    expect(keyWith(symbol: 'bell'), isNot(base));
    // A composite replaces the name in the key, and carries every number the
    // recipe is made of: retuning one cannot hand back the old raster.
    const CupertinoSymbolComposite recipe = CupertinoSymbolComposite(
      outer: 'square',
      inner: 'chart.bar',
      innerFraction: 0.54,
      knockout: false,
    );
    final String composite = CupertinoSymbolImages.keyFor(
      symbol: 'gear',
      composite: recipe,
      pointSize: 24.0,
      weight: 3,
      scale: 1,
      pixelRatio: 3.0,
      rightToLeft: false,
    );
    expect(composite, isNot(base));
    expect(composite, contains('square+chart.bar'));
    expect(composite, isNot(contains('gear')));
    expect(keyWith(pointSize: 28.0), isNot(base));
    expect(keyWith(weight: 6), isNot(base));
    expect(keyWith(scale: 2), isNot(base));
    expect(keyWith(pixelRatio: 2.0), isNot(base));
    expect(keyWith(rightToLeft: true), isNot(base));
    // Colour is deliberately absent: the raster is tinted when it is drawn,
    // so one of them serves a symbol in every colour it appears in.
    expect(keyWith(), base);
  });
}
