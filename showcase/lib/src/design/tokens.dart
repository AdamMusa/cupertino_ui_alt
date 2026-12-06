// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';

/// The showcase's design tokens.
///
/// Three rules hold this together, and they are the same three the package
/// itself follows.
///
/// *Nothing here invents a colour.* Every value below resolves out of
/// [CupertinoColors], so the whole app follows the Mac's appearance, its
/// increase-contrast setting and its accent colour without a second palette to
/// keep in step. The one exception is [ShowcaseColors.accent], which asks the
/// *operating system* what the user's accent is — see there.
///
/// *The scale is closed.* Eight spacing steps, six type styles, three radii.
/// A showcase that reached for an arbitrary 13 points somewhere would stop
/// looking designed within a dozen screens.
///
/// *The chrome is the product.* Anywhere this app could draw something itself
/// or ask the package for the real control, it asks the package. A showcase
/// whose own frame was painted Flutter would be arguing against its contents.
abstract final class ShowcaseSpacing {
  /// Hairline gaps: between a label and the thing it labels.
  static const double xs = 4.0;

  /// Inside a chip, between an icon and its text.
  static const double sm = 8.0;

  /// The default gap between two related things.
  static const double md = 12.0;

  /// A card's inner padding, and the gap between cards.
  static const double lg = 16.0;

  /// Between a heading and its content.
  static const double xl = 24.0;

  /// Between two sections of a page.
  static const double xxl = 32.0;

  /// The page's own margin, and the gap above a section heading.
  static const double page = 40.0;

  /// The vertical rhythm of the hero, which is the one place that breathes.
  static const double hero = 64.0;
}

/// Corner radii, in the three sizes this app uses.
abstract final class ShowcaseRadius {
  /// Chips, badges, code blocks.
  static const double small = 8.0;

  /// Cards.
  static const double medium = 14.0;

  /// The hero panel and anything that reads as a surface rather than an item.
  static const double large = 20.0;

  /// [small] as a [BorderRadius].
  static const BorderRadius smallAll = BorderRadius.all(Radius.circular(small));

  /// [medium] as a [BorderRadius].
  static const BorderRadius mediumAll = BorderRadius.all(Radius.circular(medium));

  /// [large] as a [BorderRadius].
  static const BorderRadius largeAll = BorderRadius.all(Radius.circular(large));
}

/// The showcase's colours, every one of them resolved from the system.
abstract final class ShowcaseColors {
  /// The page behind everything.
  static Color canvas(BuildContext context) =>
      CupertinoColors.systemGroupedBackground.resolveFrom(context);

  /// A card's fill, which sits one step in front of [canvas].
  static Color surface(BuildContext context) =>
      CupertinoColors.systemBackground.resolveFrom(context);

  /// The well a live demo sits in, one step *behind* a card so the control
  /// reads as mounted in the card rather than floating on it.
  static Color well(BuildContext context) =>
      CupertinoColors.secondarySystemGroupedBackground.resolveFrom(context);

  /// Hairlines. The system separator, which is already translucent, so it
  /// darkens rather than replacing what is under it.
  static Color hairline(BuildContext context) =>
      CupertinoColors.separator.resolveFrom(context);

  /// Body text.
  static Color label(BuildContext context) =>
      CupertinoColors.label.resolveFrom(context);

  /// Supporting text: a component's one-line description, a card's footnote.
  static Color secondaryLabel(BuildContext context) =>
      CupertinoColors.secondaryLabel.resolveFrom(context);

  /// The faintest readable text: a count, a units suffix.
  static Color tertiaryLabel(BuildContext context) =>
      CupertinoColors.tertiaryLabel.resolveFrom(context);

  /// The user's own accent colour, asked of the operating system.
  ///
  /// This is the one value here that does not come out of [CupertinoColors],
  /// and it is the point: `CupertinoNativeSystem.accentColor` reads
  /// `NSColor.controlAccentColor` through the FFI bridge, so a Mac set to
  /// graphite or to pink gets a showcase in graphite or pink, matching every
  /// real control on the page. Flutter cannot see this value at all — it is
  /// one of the handful of things this package adds rather than replaces.
  ///
  /// Falls back to the system blue where there is no backend: under
  /// `flutter test`, and on a platform that never had an accent to ask about.
  static Color accent(BuildContext context) =>
      CupertinoNativeSystem.accentColor ??
      CupertinoColors.systemBlue.resolveFrom(context);

  /// The accent at the weight a filled chip wants behind its text.
  static Color accentWash(BuildContext context) =>
      accent(context).withValues(alpha: 0.12);

  /// What marks a platform a component does *not* run natively on.
  static Color muted(BuildContext context) =>
      CupertinoColors.systemFill.resolveFrom(context);
}

/// The type scale. Six styles, and every size is a real one.
abstract final class ShowcaseText {
  /// The hero's headline. Tight tracking, because at this size the system
  /// font's default spacing reads loose.
  static TextStyle display(BuildContext context) => TextStyle(
    fontSize: 44.0,
    height: 1.1,
    letterSpacing: -1.2,
    fontWeight: FontWeight.w700,
    color: ShowcaseColors.label(context),
  );

  /// A page's title.
  static TextStyle title(BuildContext context) => TextStyle(
    fontSize: 28.0,
    height: 1.2,
    letterSpacing: -0.5,
    fontWeight: FontWeight.w700,
    color: ShowcaseColors.label(context),
  );

  /// A section heading, and a component card's name.
  static TextStyle headline(BuildContext context) => TextStyle(
    fontSize: 17.0,
    height: 1.3,
    letterSpacing: -0.2,
    fontWeight: FontWeight.w600,
    color: ShowcaseColors.label(context),
  );

  /// Running text.
  static TextStyle body(BuildContext context) => TextStyle(
    fontSize: 14.0,
    height: 1.45,
    color: ShowcaseColors.secondaryLabel(context),
  );

  /// A caption under a demo, a sidebar row, a stat's label.
  static TextStyle caption(BuildContext context) => TextStyle(
    fontSize: 12.0,
    height: 1.35,
    color: ShowcaseColors.tertiaryLabel(context),
  );

  /// Code, and the native class names, which are code.
  ///
  /// `ui-monospace` is not a family the engine resolves, so this names the
  /// Mac's own monospace face first and lets the fallback list carry iOS.
  static TextStyle mono(BuildContext context, {Color? color, double size = 12.5}) =>
      TextStyle(
        fontFamily: 'SF Mono',
        fontFamilyFallback: const <String>['Menlo', 'Courier New', 'monospace'],
        fontSize: size,
        height: 1.5,
        color: color ?? ShowcaseColors.label(context),
      );
}

/// How wide the content column is allowed to grow.
///
/// A showcase read on a 6K display with a full-width paragraph is unreadable,
/// so the column stops here and the grid inside it reflows rather than
/// stretching.
const double kShowcaseContentMaxWidth = 1040.0;

/// Below this, the window is a phone and the sidebar becomes a sheet.
///
/// 768 is not arbitrary: it is the width `UISplitViewController` itself uses
/// to decide whether a sidebar sits beside the content or over it, which is
/// the same number [CupertinoDrawerScaffold] switches on.
const double kShowcaseCompactWidth = 768.0;
