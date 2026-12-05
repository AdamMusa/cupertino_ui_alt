// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../icons.dart';
/// @docImport 'cupertino_icon.dart';
library;

import 'package:flutter/widgets.dart';

import '../icons.dart';
import 'sf_symbol_names.g.dart';

/// The SF Symbols catalogue, as far as [CupertinoIcons] reaches into it.
///
/// `package:cupertino_ui` draws icons from a font bundled in
/// `package:cupertino_icons`, whose glyphs were traced from SF Symbols 1.0.
/// iOS and macOS can draw those symbols themselves, which is both sharper at
/// unusual sizes and correct over time: a symbol redrawn in a later OS release
/// is redrawn here too, while a bundled font keeps the 2019 artwork forever.
///
/// [CupertinoIcon] uses this to decide whether it can ask the system for a
/// symbol. It is public because an app that wants to reach a symbol the icon
/// font never had — anything added after SF Symbols 1.0 — needs the name, and
/// because knowing whether an [IconData] has a symbol is useful when building
/// an icon picker.
abstract final class CupertinoSfSymbols {
  /// The SF Symbol that draws the same thing as [icon], or null if there is
  /// none.
  ///
  /// Only [CupertinoIcons] constants resolve: the lookup is by code point
  /// within the `cupertino_icons` font, so an [IconData] from another font —
  /// Material's, or an app's own — returns null and keeps being drawn by
  /// Flutter.
  ///
  /// 1219 of the 1234 glyphs [CupertinoIcons] names resolve. The rest have no
  /// symbol that draws the same thing — `bluetooth` is a logo Apple never drew
  /// as a symbol, and a couple of glyphs are claimed by two [CupertinoIcons]
  /// names that disagree — and the generator that builds the table
  /// (`tool/gen_sf_symbols.dart`) names every one of them when it runs.
  static String? nameFor(IconData? icon) {
    if (icon == null) {
      return null;
    }
    if (icon.fontFamily != CupertinoIcons.iconFont ||
        icon.fontPackage != CupertinoIcons.iconFontPackage) {
      return null;
    }
    return kSfSymbolNames[icon.codePoint];
  }

  /// Whether [icon] has an SF Symbol that draws the same thing.
  static bool has(IconData? icon) => nameFor(icon) != null;

  /// How many glyphs have a symbol. Exposed for tests and for the readme's
  /// numbers, which should never be hand-maintained.
  static int get resolvedCount => kSfSymbolNames.length;

  /// Every symbol a [CupertinoIcons] glyph resolves to, in code-point order.
  ///
  /// This is the reach of the icon font, not of the system: the OS knows
  /// thousands more, and [CupertinoIcon.symbol] draws any of them by name.
  /// Useful for an icon picker, and for a gallery that wants to show what the
  /// system actually draws.
  static Iterable<String> get names => kSfSymbolNames.values;
}

/// Something that presents itself to a native control as a single SF Symbol.
///
/// [CupertinoIcon] implements this so a native backend can read the symbol an
/// icon would draw without importing the icon widget: a `CupertinoButton` whose
/// child is a `CupertinoIcon` becomes a `UIButton` with that symbol as its
/// image. The dependency points one way on purpose -- the backends know this
/// interface, not the widget.
abstract interface class CupertinoIconLabel {
  /// The SF Symbol this draws, or null if it has none.
  String? get symbolName;
}

/// The weight of a rendered SF Symbol.
///
/// These are `UIImage.SymbolWeight` / `NSImage.SymbolWeight`, and they line up
/// one-for-one with [FontWeight]'s nine stops, which is how
/// [CupertinoIcon.weight] is translated.
enum CupertinoSymbolWeight {
  /// `.ultraLight`, matching [FontWeight.w100].
  ultraLight,

  /// `.thin`, matching [FontWeight.w200].
  thin,

  /// `.light`, matching [FontWeight.w300].
  light,

  /// `.regular`, matching [FontWeight.w400].
  regular,

  /// `.medium`, matching [FontWeight.w500].
  medium,

  /// `.semibold`, matching [FontWeight.w600].
  semibold,

  /// `.bold`, matching [FontWeight.w700].
  bold,

  /// `.heavy`, matching [FontWeight.w800].
  heavy,

  /// `.black`, matching [FontWeight.w900].
  black;

  /// The weight matching [weight]'s position in [FontWeight.values].
  static CupertinoSymbolWeight fromFontWeight(FontWeight weight) {
    return CupertinoSymbolWeight.values[weight.index.clamp(0, 8)];
  }
}

/// How a symbol is sized relative to the point size it is drawn at.
///
/// `UIImage.SymbolScale`. [CupertinoIcon] uses [medium], which is what a
/// symbol in body text gets, because that is the closest match to how the icon
/// font draws a glyph at a given font size.
enum CupertinoSymbolScale {
  /// `.small`.
  small,

  /// `.medium`, the default.
  medium,

  /// `.large`.
  large,
}
