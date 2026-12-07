// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../icons.dart';
/// @docImport 'cupertino_icon.dart';
/// @docImport 'sf_symbols.dart';
library;

import 'package:flutter/foundation.dart';

/// Two SF Symbols drawn as one icon, for a glyph Apple draws both halves of
/// but never drew together.
///
/// Most [CupertinoIcons] glyphs are one symbol and [CupertinoSfSymbols.nameFor]
/// finds it. A handful are not one picture at all: `chart_bar_square` is a bar
/// chart *inside* a square, and `doc_checkmark` is a checkmark *inside* a page.
/// SF Symbols has the chart, the square, the checkmark and the page, and builds
/// exactly these families itself -- `mappin.circle`,
/// `chart.line.uptrend.xyaxis.circle` -- so what is missing is a member of a
/// family Apple already draws, not a different design language.
///
/// So these are composed: [outer] is drawn at full size, [inner] is fitted into
/// a box in the middle of it, and the result is cached like any other raster.
/// Every stroke is the running system's own artwork at the current year's
/// design; the arrangement is this package's, which is why the recipe is
/// written down here with what it was measured against rather than hidden in
/// the rasteriser.
///
/// See also:
///
///  * [kSfSymbolComposites], the ten glyphs this is used for.
@immutable
class CupertinoSymbolComposite {
  /// Creates a recipe for one glyph.
  const CupertinoSymbolComposite({
    required this.outer,
    required this.inner,
    required this.innerFraction,
    required this.knockout,
    this.innerDx = 0.0,
    this.innerDy = 0.0,
  });

  /// The symbol drawn at full size: the circle, square or page.
  final String outer;

  /// The symbol drawn inside [outer]: the chart, checkmark or person.
  final String inner;

  /// How much of [outer]'s shorter side [inner] is fitted into, as a fraction.
  ///
  /// [inner] keeps its own aspect ratio inside that box, so a wide glyph like
  /// `checkmark` is as wide as the box and shorter, rather than stretched.
  final double innerFraction;

  /// Whether [inner] is cut out of [outer] rather than drawn on top of it.
  ///
  /// True for every filled variant, because that is how Apple's own filled
  /// enclosed symbols are built: `mappin.circle.fill` is a solid circle with
  /// the pin taken *out* of it, not a pin painted over it. Drawn on top, a
  /// black chart on a black circle would be a black circle.
  final bool knockout;

  /// How far right of centre [inner] sits, as a fraction of [outer]'s width.
  final double innerDx;

  /// How far below centre [inner] sits, as a fraction of [outer]'s height.
  ///
  /// Non-zero for the page glyphs: a page's folded corner takes the top right,
  /// so what it contains sits below the middle of the box, which is where the
  /// icon font puts it too.
  final double innerDy;

  /// The identity of this recipe, for the raster cache.
  ///
  /// Every field is in it, so tuning one of them cannot hand back a raster
  /// made from the old value.
  String get cacheKey =>
      '$outer+$inner@$innerFraction,$innerDx,$innerDy,${knockout ? 'out' : 'over'}';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is CupertinoSymbolComposite &&
        other.outer == outer &&
        other.inner == inner &&
        other.innerFraction == innerFraction &&
        other.knockout == knockout &&
        other.innerDx == innerDx &&
        other.innerDy == innerDy;
  }

  @override
  int get hashCode =>
      Object.hash(outer, inner, innerFraction, knockout, innerDx, innerDy);

  @override
  String toString() => 'CupertinoSymbolComposite($cacheKey)';
}

/// The [CupertinoIcons] glyphs drawn from two symbols, by code point.
///
/// These ten are what is left of the glyphs with no symbol of their own once
/// the ones Apple draws both halves of are taken out. The fractions were not
/// guessed: each was rendered beside the `cupertino_icons` glyph it stands for
/// and tuned until the two read as the same picture. See #129.
///
/// The six glyphs still on the bundled font are the ones with no halves to
/// build from -- `bluetooth`, `rocket`, `rocket_fill`, `floppy_disk` and the
/// filled teardrop pin that `location_solid` and `placemark_fill` share. Apple
/// ships no symbol containing "bluetooth", "rocket" or "floppy", and no
/// teardrop pin at all: `mappin` is a needle pin, a different picture.
const Map<int, CupertinoSymbolComposite> kSfSymbolComposites =
    <int, CupertinoSymbolComposite>{
      // A bar chart in a circle. `chart.bar` is three bars, as the font's is.
      0xf8b8: CupertinoSymbolComposite(
        outer: 'circle',
        inner: 'chart.bar',
        innerFraction: 0.50,
        knockout: false,
      ),
      0xf8b9: CupertinoSymbolComposite(
        outer: 'circle.fill',
        inner: 'chart.bar',
        innerFraction: 0.50,
        knockout: true,
      ),
      // A bar chart in a square. Wider than the circle's, because a square's
      // corners give the chart room a circle does not.
      0xf8ba: CupertinoSymbolComposite(
        outer: 'square',
        inner: 'chart.bar',
        innerFraction: 0.54,
        knockout: false,
      ),
      0xf8bb: CupertinoSymbolComposite(
        outer: 'square.fill',
        inner: 'chart.bar',
        innerFraction: 0.54,
        knockout: true,
      ),
      // A line graph in a square. The inner symbol is the one `graph_circle`
      // (0xf8df) already maps to in whole -- `chart.line.uptrend.xyaxis.circle`
      // -- so the square member of that family is drawn from the same parts
      // Apple drew the circle member from.
      0xf8e1: CupertinoSymbolComposite(
        outer: 'square',
        inner: 'chart.line.uptrend.xyaxis',
        innerFraction: 0.54,
        knockout: false,
      ),
      0xf8e2: CupertinoSymbolComposite(
        outer: 'square.fill',
        inner: 'chart.line.uptrend.xyaxis',
        innerFraction: 0.54,
        knockout: true,
      ),
      // A checkmark on a page. Below centre and inset further than the charts:
      // the page's folded corner is in the top right, and a mark that reached
      // into it would read as part of the fold.
      0xf8d2: CupertinoSymbolComposite(
        outer: 'doc',
        inner: 'checkmark',
        innerFraction: 0.46,
        innerDy: 0.12,
        knockout: false,
      ),
      0xf8d3: CupertinoSymbolComposite(
        outer: 'doc.fill',
        inner: 'checkmark',
        innerFraction: 0.46,
        innerDy: 0.12,
        knockout: true,
      ),
      // A person on a page. `person.fill` rather than `person`, because at this
      // size an outlined person inside an outlined page is two thin rings.
      0xf8d4: CupertinoSymbolComposite(
        outer: 'doc',
        inner: 'person.fill',
        innerFraction: 0.42,
        innerDy: 0.10,
        knockout: false,
      ),
      0xf8d5: CupertinoSymbolComposite(
        outer: 'doc.fill',
        inner: 'person.fill',
        innerFraction: 0.42,
        innerDy: 0.10,
        knockout: true,
      ),
    };
