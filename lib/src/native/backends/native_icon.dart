// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_icon.dart';
library;

import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../ffi/symbol_images.dart';
import '../sf_symbol_composites.dart';
import '../sf_symbols.dart';

/// Draws an SF Symbol the system rasterised, backing [CupertinoIcon].
///
/// This is not a public widget. It is also not a platform view, which it was
/// until #44: a `UIImageView` per icon cost about 40% of the frame rate on a
/// control-dense screen, because the embedder commits every embedded view's
/// surface and overlay on the platform thread each frame. An icon is a still
/// picture, so it does not need a live view — it needs the system's pixels,
/// which is what [CupertinoSymbolImages] gets and what this draws.
///
/// Until those pixels exist this draws [pending], the bundled font glyph the
/// widget would otherwise fall back to. That is one frame the first time a
/// given symbol, size, weight, scale, pixel ratio and layout direction are
/// asked for together, and nothing at all afterwards: the raster is cached
/// across the whole process, so the second icon with the same configuration —
/// and every icon on every later screen — draws in the frame it is built in.
///
/// Reports back when the system turns out not to have the symbol, which is the
/// one failure the Dart side cannot predict: the table of names is built from
/// the catalogue on the machine that built this package, and the device can be
/// older than the symbol. A [composite] needs both of its halves, so a missing
/// half reports the whole recipe as unavailable rather than the half.
class NativeCupertinoIcon extends StatefulWidget {
  /// Creates the native backing for a [CupertinoIcon].
  const NativeCupertinoIcon({
    super.key,
    required this.symbol,
    required this.composite,
    required this.size,
    required this.color,
    required this.weight,
    required this.scale,
    required this.pending,
    required this.onSymbolUnavailable,
    this.semanticsLabel,
  });

  /// The SF Symbol name, as `UIImage(systemName:)` takes it, or null when this
  /// icon is drawn from a [composite] instead.
  final String? symbol;

  /// The two symbols this icon is drawn from, or null when one symbol draws
  /// it. Exactly one of this and [symbol] is non-null.
  final CupertinoSymbolComposite? composite;

  /// What identifies this icon to the cache and to the unavailable list: the
  /// symbol's name, or the recipe's.
  String get identity => composite?.cacheKey ?? symbol!;

  /// The side of the square box the symbol is drawn in, which is the size an
  /// [Icon] would have occupied.
  final double size;

  /// The symbol's colour. Already resolved against the context.
  final Color color;

  /// The symbol's weight.
  final CupertinoSymbolWeight weight;

  /// The symbol's scale.
  final CupertinoSymbolScale scale;

  /// What to draw until the system's pixels are ready: the [Icon] the widget
  /// falls back to anyway, so a cold cache costs a frame rather than a hole.
  final WidgetBuilder pending;

  /// Called when the running OS has no symbol by this name, so the caller can
  /// fall back to the bundled font glyph for good.
  final VoidCallback onSymbolUnavailable;

  /// The label to publish for accessibility, if the Flutter widget had one.
  final String? semanticsLabel;

  @override
  State<NativeCupertinoIcon> createState() => _NativeCupertinoIconState();
}

class _NativeCupertinoIconState extends State<NativeCupertinoIcon> {
  /// The key the image in hand was made for, or the one being made.
  String? _key;

  /// The system's pixels, once there are any.
  ui.Image? _image;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Here rather than in `build` because the pixel ratio and the layout
    // direction are both inherited, and both are part of the raster.
    _ensureImage();
  }

  @override
  void didUpdateWidget(NativeCupertinoIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ensureImage();
  }

  /// The identity of the raster this widget wants right now.
  String _currentKey() {
    return CupertinoSymbolImages.keyFor(
      symbol: widget.symbol ?? '',
      composite: widget.composite,
      pointSize: widget.size,
      weight: widget.weight.index,
      scale: widget.scale.index,
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
      rightToLeft: Directionality.of(context) == TextDirection.rtl,
    );
  }

  void _ensureImage() {
    final String key = _currentKey();
    if (key == _key && _image != null) {
      return;
    }
    _key = key;
    final ui.Image? cached = CupertinoSymbolImages.lookup(key);
    if (cached != null) {
      _image = cached;
      return;
    }
    // Not cached: the font glyph stays on screen while this runs.
    _image = null;
    CupertinoSymbolImages.resolve(
      key: key,
      symbol: widget.symbol ?? '',
      composite: widget.composite,
      pointSize: widget.size,
      weight: widget.weight.index,
      scale: widget.scale.index,
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
      rightToLeft: Directionality.of(context) == TextDirection.rtl,
    ).then((bool drawn) {
      if (!mounted || key != _key) {
        return;
      }
      if (!drawn) {
        // Only when the system really has no such symbol. Anything else that
        // left this without an image — a raster that could not be made, a
        // widget that moved on — must not condemn the symbol for the whole
        // process, which is the mistake #126 was.
        if (CupertinoSymbolImages.isUnavailable(
          widget.symbol ?? '',
          composite: widget.composite,
        )) {
          widget.onSymbolUnavailable();
        }
        return;
      }
      setState(() => _image = CupertinoSymbolImages.lookup(key));
    });
  }

  @override
  Widget build(BuildContext context) {
    final ui.Image? image = _image;
    if (image == null) {
      return widget.pending(context);
    }
    return Semantics(
      label: widget.semanticsLabel,
      excludeSemantics: widget.semanticsLabel != null,
      child: SizedBox.square(
        dimension: widget.size,
        child: RawImage(
          image: image,
          // The box is the size an `Icon` would have taken and the symbol's
          // own aspect is whatever the glyph is, so it is fitted rather than
          // stretched — which is what `UIImageView`'s `.scaleAspectFit` did.
          fit: BoxFit.contain,
          // Only the alpha channel of the raster means anything; the colour
          // comes from here. `srcIn` is `UIImageView`'s `.alwaysTemplate` with
          // a tint colour, and it is why one raster serves every colour.
          color: widget.color,
          colorBlendMode: BlendMode.srcIn,
          // Rasterised at this screen's pixel ratio, so it is already the
          // right number of pixels and nothing has to be resampled.
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
