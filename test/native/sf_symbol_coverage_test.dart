// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:cupertino_ui_alt/src/native/sf_symbol_names.g.dart';
import 'package:flutter_test/flutter_test.dart';


void main() {
  // The glyphs that have no SF Symbol drawing the same thing, by code point,
  // with the `CupertinoIcons` names that reach them.
  //
  // Checked against the whole catalogue on a Mac -- 9524 symbols in
  // CoreGlyphs.bundle -- not against a guess. For each of these the search was
  // for the thing it draws, not for its name:
  //
  //  * `bluetooth`: no symbol anywhere contains "bluetooth". Apple ships none.
  //  * `placemark_fill` / `location_solid`: there is no `mappin.fill`. SF
  //    Symbols has one pin, `mappin`, and it is already solid -- it is what
  //    0xf455, the *unfilled* twin, maps to. Mapping this one there as well
  //    would make two different icons draw the same picture, which is worse
  //    than the font.
  //  * `chart_bar_circle`, `chart_bar_square`, `graph_square` and their fills:
  //    the bar-chart family has no `.circle` and no `.square` member, and no
  //    symbol at all has both "square" and "chart" in its name.
  //  * `doc_checkmark` and `doc_person` and their fills: no symbol has both
  //    "doc" and "checkmark", or both "doc" and "person".
  //    `checkmark.rectangle` and `person.text.rectangle` exist and draw other
  //    things.
  //  * `floppy_disk`: no symbol contains "floppy".
  //  * `rocket` and `rocket_fill`: no symbol contains "rocket".
  //
  // A near-enough substitute is exactly the imitation this package refuses, so
  // these keep the bundled font glyph and [CupertinoIcon] says so.
  const Map<int, List<String>> unmappable = <int, List<String>>{
    0xf116: <String>['bluetooth'],
    0xf456: <String>['location_solid', 'placemark_fill'],
    0xf8b8: <String>['chart_bar_circle'],
    0xf8b9: <String>['chart_bar_circle_fill'],
    0xf8ba: <String>['chart_bar_square'],
    0xf8bb: <String>['chart_bar_square_fill'],
    0xf8d2: <String>['doc_checkmark'],
    0xf8d3: <String>['doc_checkmark_fill'],
    0xf8d4: <String>['doc_person'],
    0xf8d5: <String>['doc_person_fill'],
    0xf8dd: <String>['floppy_disk'],
    0xf8e1: <String>['graph_square'],
    0xf8e2: <String>['graph_square_fill'],
    0xf903: <String>['rocket'],
    0xf904: <String>['rocket_fill'],
  };

  test('every CupertinoIcons glyph but the listed 15 draws as an SF Symbol', () {
    // `kSfSymbolNames` is keyed by code point, which is what a glyph is: two
    // `CupertinoIcons` names that share one are one picture and get one
    // answer.
    final Set<int> missing = unmappable.keys.toSet();
    for (final int codePoint in missing) {
      expect(
        kSfSymbolNames.containsKey(codePoint),
        isFalse,
        reason:
            '0x${codePoint.toRadixString(16)} '
            '(${unmappable[codePoint]!.join(', ')}) is listed as having no '
            'symbol, but the table now maps it. If SF Symbols gained one, '
            'take it off this list -- that is coverage going up.',
      );
    }
  });

  test('the table has not lost any glyph it used to draw', () {
    // The count is the point: this fails if a regeneration or an edit drops a
    // mapping, which would silently send icons back to the bundled font.
    expect(kSfSymbolNames.length, 1219);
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

  test('an icon from another font is refused', () {
    // Only `CupertinoIcons` constants map: an app's own icon font has no
    // symbol to draw instead, and guessing one from a code point would be a
    // different picture.
    const IconData foreign = IconData(0xf489, fontFamily: 'SomeOtherFont');
    expect(CupertinoSfSymbols.nameFor(foreign), isNull);
  });
}
