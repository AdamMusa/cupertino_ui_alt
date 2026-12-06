// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:cupertino_ui_alt/src/native/sf_symbol_names.g.dart';
import 'package:flutter_test/flutter_test.dart';


void main() {
  // The glyphs the system cannot draw at all, by code point, with the
  // `CupertinoIcons` names that reach them.
  //
  // Checked against the whole catalogue on a Mac -- 9524 symbols in
  // CoreGlyphs.bundle -- not against a guess, and twice: once for a symbol
  // that draws the whole glyph, and once for symbols that draw its halves,
  // which is how the ten in `kSfSymbolComposites` were found. For each of
  // these the search was for the thing it draws, not for its name:
  //
  //  * `bluetooth`: no symbol anywhere contains "bluetooth". Apple ships none.
  //  * `placemark_fill` / `location_solid`: a filled teardrop map pin. SF
  //    Symbols has no teardrop pin at all -- `mappin` is a needle pin with a
  //    round head, a different picture, and it is already what 0xf455 maps to.
  //  * `floppy_disk`: no symbol contains "floppy". `externaldrive` is a hard
  //    disk and `square.and.arrow.down` is a download arrow.
  //  * `rocket` and `rocket_fill`: no symbol contains "rocket". `paperplane`
  //    and `airplane` are other pictures.
  //
  // A near-enough substitute is exactly the imitation this package refuses, so
  // these keep the bundled font glyph and [CupertinoIcon] says so.
  const Map<int, List<String>> unmappable = <int, List<String>>{
    0xf116: <String>['bluetooth'],
    0xf456: <String>['location_solid', 'placemark_fill'],
    0xf8dd: <String>['floppy_disk'],
    0xf903: <String>['rocket'],
    0xf904: <String>['rocket_fill'],
  };

  // The glyphs Apple draws both halves of but never drew together, with the
  // recipe each is composed from. Every fraction here was rendered beside the
  // `cupertino_icons` glyph it stands for and tuned until the two read as the
  // same picture; none of it is a default. See #129.
  const Map<int, String> composed = <int, String>{
    0xf8b8: 'circle+chart.bar@0.5,0.0,0.0,over',
    0xf8b9: 'circle.fill+chart.bar@0.5,0.0,0.0,out',
    0xf8ba: 'square+chart.bar@0.54,0.0,0.0,over',
    0xf8bb: 'square.fill+chart.bar@0.54,0.0,0.0,out',
    0xf8d2: 'doc+checkmark@0.46,0.0,0.12,over',
    0xf8d3: 'doc.fill+checkmark@0.46,0.0,0.12,out',
    0xf8d4: 'doc+person.fill@0.42,0.0,0.1,over',
    0xf8d5: 'doc.fill+person.fill@0.42,0.0,0.1,out',
    0xf8e1: 'square+chart.line.uptrend.xyaxis@0.54,0.0,0.0,over',
    0xf8e2: 'square.fill+chart.line.uptrend.xyaxis@0.54,0.0,0.0,out',
  };

  test('every CupertinoIcons glyph but the listed 5 is drawn by the system', () {
    // `kSfSymbolNames` is keyed by code point, which is what a glyph is: two
    // `CupertinoIcons` names that share one are one picture and get one
    // answer.
    for (final int codePoint in unmappable.keys) {
      expect(
        kSfSymbolNames.containsKey(codePoint) ||
            kSfSymbolComposites.containsKey(codePoint),
        isFalse,
        reason:
            '0x${codePoint.toRadixString(16)} '
            '(${unmappable[codePoint]!.join(', ')}) is listed as having no '
            'symbol, but the table now draws it. If SF Symbols gained one, '
            'take it off this list -- that is coverage going up.',
      );
    }
  });

  test('every composed glyph is composed from exactly the measured recipe', () {
    // The recipe is the artwork. A fraction nudged by a tenth is a different
    // icon, and nothing else in the package would notice, so the numbers are
    // spelled out here rather than read back off the table they are testing.
    expect(
      kSfSymbolComposites.keys.toSet(),
      composed.keys.toSet(),
      reason: 'the set of composed glyphs changed',
    );
    for (final MapEntry<int, String> entry in composed.entries) {
      expect(
        kSfSymbolComposites[entry.key]!.cacheKey,
        entry.value,
        reason:
            '0x${entry.key.toRadixString(16)} is composed differently than it '
            'was measured. If the recipe was retuned against the font glyph, '
            'update this line with what it now is.',
      );
    }
  });

  test('a composed glyph has no single symbol, and the reverse', () {
    // The two tables are alternatives, not layers: `CupertinoIcon` reads the
    // composite only when there is no name, so a glyph in both would have its
    // recipe silently ignored.
    for (final int codePoint in kSfSymbolComposites.keys) {
      expect(
        kSfSymbolNames.containsKey(codePoint),
        isFalse,
        reason:
            '0x${codePoint.toRadixString(16)} is both named and composed; the '
            'composite would never be drawn.',
      );
    }
  });

  test('both halves of every composite are shaped like symbol names', () {
    final RegExp shape = RegExp(r'^[a-z0-9]+(\.[a-z0-9]+)*$');
    for (final CupertinoSymbolComposite recipe in kSfSymbolComposites.values) {
      expect(shape.hasMatch(recipe.outer), isTrue, reason: recipe.outer);
      expect(shape.hasMatch(recipe.inner), isTrue, reason: recipe.inner);
      // A fraction outside this range is a glyph that overflows what contains
      // it, or one too small to read.
      expect(recipe.innerFraction, inInclusiveRange(0.3, 0.7));
      expect(recipe.innerDy.abs(), lessThan(0.25));
      expect(recipe.innerDx.abs(), lessThan(0.25));
    }
  });

  test('the table has not lost any glyph it used to draw', () {
    // The count is the point: this fails if a regeneration or an edit drops a
    // mapping, which would silently send icons back to the bundled font.
    expect(kSfSymbolNames.length, 1219);
    expect(kSfSymbolComposites.length, 10);
    expect(CupertinoSfSymbols.drawableCount, 1229);
  });

  test('every mapped name is a plausible SF Symbol name', () {
    // Lowercase, dot-separated, no spaces. A name that cannot be a symbol is a
    // name `UIImage(systemName:)` will refuse at runtime, where the only
    // symptom is a silent fallback.
    final RegExp shape = RegExp(r'^[a-z0-9]+(\.[a-z0-9]+)*$');
    for (final MapEntry<int, String> entry in kSfSymbolNames.entries) {
      expect(
        shape.hasMatch(entry.value),
        isTrue,
        reason:
            '0x${entry.key.toRadixString(16)} maps to "${entry.value}", which '
            'is not shaped like an SF Symbol name.',
      );
    }
  });

  test('CupertinoSfSymbols.nameFor agrees with the table', () {
    expect(CupertinoSfSymbols.nameFor(CupertinoIcons.share), 'square.and.arrow.up');
    expect(CupertinoSfSymbols.nameFor(CupertinoIcons.heart_fill), 'heart.fill');
    // And refuses the ones with no symbol, rather than guessing.
    expect(CupertinoSfSymbols.nameFor(CupertinoIcons.bluetooth), isNull);
    expect(CupertinoSfSymbols.nameFor(CupertinoIcons.rocket), isNull);
    expect(CupertinoSfSymbols.nameFor(CupertinoIcons.floppy_disk), isNull);
  });

  test('CupertinoSfSymbols.compositeFor draws the glyphs nameFor cannot', () {
    // `chart_bar_square` has no symbol of its own and is not left to the font.
    expect(CupertinoSfSymbols.nameFor(CupertinoIcons.chart_bar_square), isNull);
    final CupertinoSymbolComposite? recipe =
        CupertinoSfSymbols.compositeFor(CupertinoIcons.chart_bar_square);
    expect(recipe, isNotNull);
    expect(recipe!.outer, 'square');
    expect(recipe.inner, 'chart.bar');
    expect(recipe.knockout, isFalse);
    expect(CupertinoSfSymbols.has(CupertinoIcons.chart_bar_square), isTrue);

    // The filled twin knocks the chart out of the solid square, which is how
    // Apple's own filled enclosed symbols are drawn.
    expect(
      CupertinoSfSymbols.compositeFor(CupertinoIcons.chart_bar_square_fill)!.knockout,
      isTrue,
    );

    // A glyph with a symbol of its own is never composed.
    expect(CupertinoSfSymbols.compositeFor(CupertinoIcons.heart_fill), isNull);
    // And the five with neither stay with the font.
    expect(CupertinoSfSymbols.compositeFor(CupertinoIcons.bluetooth), isNull);
    expect(CupertinoSfSymbols.has(CupertinoIcons.bluetooth), isFalse);
  });

  test('an icon from another font is refused', () {
    // Only `CupertinoIcons` constants map: an app's own icon font has no
    // symbol to draw instead, and guessing one from a code point would be a
    // different picture.
    const IconData foreign = IconData(0xf489, fontFamily: 'SomeOtherFont');
    expect(CupertinoSfSymbols.nameFor(foreign), isNull);
    // Including one whose code point happens to be a composed glyph's.
    const IconData alien = IconData(0xf8ba, fontFamily: 'SomeOtherFont');
    expect(CupertinoSfSymbols.compositeFor(alien), isNull);
  });
}
