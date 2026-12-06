// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:typed_data';

import 'package:cupertino_ui_alt/src/native/ffi/native_bindings.dart';
import 'package:cupertino_ui_alt/src/native/ffi/symbol_images.dart';
import 'package:flutter_test/flutter_test.dart';

/// A 1x1 opaque pixel, which is all these tests need a raster to be.
SymbolRaster _pixel() {
  return SymbolRaster(
    bytes: Uint8List.fromList(<int>[0, 0, 0, 255]),
    width: 1,
    height: 1,
  );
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
