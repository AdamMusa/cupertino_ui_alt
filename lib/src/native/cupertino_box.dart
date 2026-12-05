// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'backends/native_material.dart';
library;

import 'package:flutter/widgets.dart';

import '../colors.dart';
import '../theme.dart';
import 'backends/native_box.dart';
import 'native_backend.dart';
import 'native_control.dart';

/// Which of `NSBox`'s three looks a [CupertinoBox] draws.
///
/// `NSBox.BoxType`, declared in `NSBox.h`. Three cases rather than AppKit's
/// five: `NSBoxOldStyle` and `NSBoxSecondary` have been deprecated since macOS
/// 10.15 and draw as [primary] anyway.
///
/// The indices here are the wire contract, not AppKit's raw values — those are
/// 0, 2 and 4, with the two deprecated types in the gaps — so the native side
/// maps them by name. See `macos/Classes/Support/BoxTypeCodec.swift`.
enum CupertinoBoxStyle {
  /// The standard grouping box: a thin rounded border around its content, and
  /// the only style that makes room for a title.
  ///
  /// `NSBoxPrimary`, and what `NSBox` itself starts as.
  primary,

  /// A one-point rule, with no content.
  ///
  /// `NSBoxSeparator`. A separator box holds nothing: measured, it accepts a
  /// content view and then never lays it out, so [CupertinoBox] asserts that it
  /// was given no child rather than silently dropping one.
  separator,

  /// A box drawn from [CupertinoBox.fillColor], [CupertinoBox.borderColor],
  /// [CupertinoBox.borderWidth] and [CupertinoBox.cornerRadius].
  ///
  /// `NSBoxCustom`. Those four are the only style that reads them, which is
  /// AppKit's rule and not this package's: the other two types store the values
  /// and ignore them.
  ///
  /// A custom box makes no room for a title at any [CupertinoBox.titlePosition]
  /// — it insets its content by a flat 6 points on every edge — so a titled
  /// custom box draws its title over its own content. Reported rather than
  /// corrected, because that is what a Mac does.
  custom,
}

/// Where a [CupertinoBox]'s title sits.
///
/// `NSBox.TitlePosition`, in AppKit's own order, so that a case's index is the
/// raw value the system expects.
enum CupertinoBoxTitlePosition {
  /// No title, and no band reserved for one. `NSNoTitle`.
  ///
  /// A [CupertinoBox] with a null [CupertinoBox.title] is in this position
  /// whatever it was asked for, because there is nothing to place.
  none,

  /// Above the box's top border, outside the frame it draws. `NSAboveTop`.
  aboveTop,

  /// On the top border, which is where a Mac's grouping box puts it.
  /// `NSAtTop`, and `NSBox`'s own default.
  atTop,

  /// Inside the box, below the top border. `NSBelowTop`.
  belowTop,

  /// Inside the box, above the bottom border. `NSAboveBottom`.
  aboveBottom,

  /// On the bottom border. `NSAtBottom`.
  atBottom,

  /// Below the box's bottom border, outside the frame it draws.
  /// `NSBelowBottom`.
  belowBottom,
}

/// A real Mac grouping box: a titled border around a group of controls.
///
/// On macOS this is an `NSBox`. It is the control a System Settings pane is
/// built out of, the thing SwiftUI calls a `GroupBox`, and there is nothing
/// like it in `package:cupertino_ui` or in UIKit — so this widget's API is this
/// package's own, shaped after `NSBox` rather than after an upstream widget.
///
/// ```dart
/// CupertinoBox(
///   title: 'Appearance',
///   child: Column(children: <Widget>[...]),
/// )
/// ```
///
/// [CupertinoBoxStyle.separator] draws a rule instead and takes no child:
///
/// ```dart
/// CupertinoBox(style: CupertinoBoxStyle.separator)
/// ```
///
/// ## The box is behind the child, not around it
///
/// A platform view cannot be the parent of a Flutter subtree, so the `NSBox`
/// cannot contain [child] the way it would contain an `NSView`. This widget
/// does what [NativeCupertinoBarMaterial] does instead: the system box fills
/// the widget and [child] is drawn in front of it, padded into the content area
/// the box would have given a real subview.
///
/// That padding is the part that has to be right, and it is read from AppKit
/// rather than written down — a primary box moves its top inset from 5 points
/// to 17 to make a title band, and a custom box is a flat 6 and makes no band
/// at all. See [NativeCupertinoBox.contentInset] for the whole measured table.
///
/// The box takes its size from [child] plus that inset, so a box holds what it
/// is given rather than imposing a size of its own.
///
/// ## Where there is no `NSBox`
///
/// On iOS, on every non-Apple platform and under `flutter test`, this package
/// paints the box itself: a one-point rounded border, the title in the band the
/// measured inset reserves, and for [CupertinoBoxStyle.custom] the fill,
/// border and radius the caller asked for. The content is padded by exactly
/// the same numbers — [NativeCupertinoBox.paintedContentInset] is the measured
/// table written down — so moving a box between platforms moves nothing in it.
///
/// **The painted box's colour and corner radius approximate AppKit's rather
/// than matching them.** A primary `NSBox` on macOS 26 and later draws as a
/// filled rounded rectangle with its title above the fill rather than as a
/// bordered one — observed from a real box, since AppKit publishes neither the
/// colour nor the radius — so the painted box fills with
/// [CupertinoColors.tertiarySystemFill] at a 6-point radius and starts the fill
/// below the title band. The box, the band and the inset are the measured ones;
/// only the colour and the radius are this package's.
///
/// ## What this does not expose
///
/// No `titleFont`, and no `contentViewMargins`. Both of them move the content
/// inset — measured, a 9-point title font gives a 14-point band, 11 gives 17,
/// and 36 gives 46 — and an inset that the caller can change is an inset this
/// widget would have to re-measure on every rebuild, for each font, to keep
/// the two paths in step. The box uses `NSBox`'s own 11-point title font,
/// which is what makes the table in [NativeCupertinoBox.contentInset] a table
/// of nine numbers rather than a function.
///
/// See also:
///
///  * [CupertinoNativeControl.box], the backend this widget renders through.
///  * <https://developer.apple.com/design/human-interface-guidelines/boxes>
class CupertinoBox extends StatelessWidget {
  /// Creates a Mac grouping box.
  const CupertinoBox({
    super.key,
    this.style = CupertinoBoxStyle.primary,
    this.title,
    this.titlePosition = CupertinoBoxTitlePosition.atTop,
    this.fillColor,
    this.borderColor,
    this.borderWidth,
    this.cornerRadius,
    this.transparent = false,
    this.child,
  }) : assert(
         style != CupertinoBoxStyle.separator || child == null,
         'A separator NSBox holds nothing: it accepts a content view and then '
         'never lays it out. Use a CupertinoBox with a style for the group and '
         'a separate separator box for the rule.',
       ),
       assert(
         style != CupertinoBoxStyle.separator || title == null,
         'A separator NSBox draws no title.',
       ),
       assert(
         borderWidth == null || borderWidth >= 0.0,
         'NSBox.borderWidth cannot be negative.',
       ),
       assert(
         cornerRadius == null || cornerRadius >= 0.0,
         'NSBox.cornerRadius cannot be negative.',
       );

  /// Which of the three looks to draw. `NSBox.boxType`.
  ///
  /// [CupertinoBoxStyle.primary] by default, as `NSBox`'s own.
  final CupertinoBoxStyle style;

  /// The box's title, or null for none. `NSBox.title`.
  ///
  /// Null is the untitled box, and it reserves no band for a title whatever
  /// [titlePosition] says. (Null rather than the empty string because
  /// `NSBox.title` defaults to the literal string "Title", measured, so a box
  /// that set nothing would announce itself.)
  final String? title;

  /// Where [title] sits. `NSBox.titlePosition`.
  ///
  /// [CupertinoBoxTitlePosition.atTop] by default, as `NSBox`'s own. Ignored
  /// when [title] is null, and ignored by [CupertinoBoxStyle.custom], which
  /// reserves no band at any position.
  final CupertinoBoxTitlePosition titlePosition;

  /// What a [CupertinoBoxStyle.custom] box fills with. `NSBox.fillColor`.
  ///
  /// Null keeps AppKit's own default, which is a clear fill. The other two
  /// styles ignore this, as `NSBox` does.
  final Color? fillColor;

  /// What a [CupertinoBoxStyle.custom] box draws its border in.
  /// `NSBox.borderColor`.
  ///
  /// Null keeps AppKit's own default, measured as `secondaryLabelColor`.
  final Color? borderColor;

  /// How wide a [CupertinoBoxStyle.custom] box's border is.
  /// `NSBox.borderWidth`.
  ///
  /// Null keeps AppKit's own default of one point.
  final double? borderWidth;

  /// How round a [CupertinoBoxStyle.custom] box's corners are.
  /// `NSBox.cornerRadius`.
  ///
  /// Null keeps AppKit's own default of zero — a custom box is square unless
  /// asked otherwise.
  final double? cornerRadius;

  /// Whether the box draws neither fill nor border. `NSBox.isTransparent`.
  ///
  /// The box still lays out exactly as it would otherwise, title band and
  /// content inset included, which is what makes this different from not using
  /// a box at all: it is how you keep a group's geometry while hiding its
  /// chrome.
  final bool transparent;

  /// What the box holds, or null for an empty box.
  ///
  /// Must be null for [CupertinoBoxStyle.separator].
  final Widget? child;

  /// Where the title really goes: nowhere, when there is no title to put.
  CupertinoBoxTitlePosition get _effectiveTitlePosition =>
      title == null ? CupertinoBoxTitlePosition.none : titlePosition;

  @override
  Widget build(BuildContext context) {
    final CupertinoBoxTitlePosition position = _effectiveTitlePosition;
    final bool native = CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.box,
    );

    if (style == CupertinoBoxStyle.separator) {
      // A rule, not a container. Both paths give it the one point AppKit
      // measured at and let the parent decide how wide it is, the same shape
      // Flutter's own Divider takes.
      return SizedBox(
        height: _kSeparatorThickness,
        child: native
            ? _nativeBox(position)
            : const ColoredBox(color: CupertinoColors.separator),
      );
    }

    // One function for both paths, so the box can never pad its child by one
    // number while the chrome around it was drawn for another.
    final EdgeInsets insets = native
        ? NativeCupertinoBox.resolveContentInset(style: style, titlePosition: position)
        : NativeCupertinoBox.paintedContentInset(style: style, titlePosition: position);

    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        // The chrome fills whatever the padded child below sizes the stack to.
        Positioned.fill(
          child: native
              ? _nativeBox(position)
              : _PaintedBox(box: this, position: position, insets: insets),
        ),
        // Only on the painted path: a real NSBox draws its own title, and a
        // second copy of it in front would be two titles.
        if (!native)
          if (title case final String text)
            _BoxTitle(text: text, position: position, insets: insets),
        Padding(padding: insets, child: child ?? const SizedBox.shrink()),
      ],
    );
  }

  NativeCupertinoBox _nativeBox(CupertinoBoxTitlePosition position) {
    return NativeCupertinoBox(
      title: title,
      titlePosition: position,
      style: style,
      fillColor: fillColor,
      borderColor: borderColor,
      borderWidth: borderWidth,
      cornerRadius: cornerRadius,
      transparent: transparent,
    );
  }
}

/// A separator `NSBox`'s thickness, measured: one point, whatever the frame it
/// is given.
const double _kSeparatorThickness = 1.0;

/// The radius the painted primary box rounds by.
///
/// This package's own: `NSBox` publishes no radius for a primary box, and a
/// custom one's is whatever [CupertinoBox.cornerRadius] says. Chosen against
/// the rendering of a real box rather than measured off an API.
const double _kPaintedPrimaryRadius = 6.0;

/// How much of the content inset sits inside the painted box's fill.
///
/// An untitled primary box insets its content by 5 on every edge and fills the
/// whole frame, so 5 points of the inset are inside the fill. A titled one
/// insets the title's edge by 17 and, on macOS 26 and later, draws the title
/// *above* the fill — so the fill starts 12 points in and the content still has
/// the same 5 inside it. That is what this constant is: the part of the inset
/// that belongs to the box rather than to the title.
const double _kPaintedFillPadding = 5.0;

/// A custom `NSBox`'s own border width, measured, used by the painted box when
/// the caller named none.
const double _kDefaultBorderWidth = 1.0;

/// How far in from the leading edge the painted title sits, and how much air
/// it leaves either side of itself where it crosses the border.
const double _kTitleLeadingInset = 6.0;
const double _kTitleHorizontalPadding = 3.0;

/// `NSBox`'s own title font size.
///
/// Inferred from the band rather than read off the class: the measured content
/// inset for a titled primary box is 17 points, and setting `titleFont` to the
/// 11-point system font gives the same 17 where 9 gives 14 and 36 gives 46.
const double _kTitleFontSize = 11.0;

/// The box's chrome, where there is no `NSBox` to draw it.
///
/// Mirrors AppKit's division of labour rather than improving on it:
/// [CupertinoBoxStyle.custom] draws from the four custom properties and
/// [CupertinoBoxStyle.primary] ignores them entirely, because that is what
/// `NSBox` does with them.
class _PaintedBox extends StatelessWidget {
  const _PaintedBox({required this.box, required this.position, required this.insets});

  final CupertinoBox box;
  final CupertinoBoxTitlePosition position;
  final EdgeInsets insets;

  /// How far down the fill starts, and how far up it stops: the title band,
  /// less the padding that belongs inside the fill.
  ///
  /// Zero on every edge that has no band, which is every edge of a custom box.
  EdgeInsets get _bandTrim {
    if (box.style != CupertinoBoxStyle.primary) {
      return EdgeInsets.zero;
    }
    double trim(double inset) => (inset - _kPaintedFillPadding).clamp(0.0, double.infinity);
    return switch (position) {
      CupertinoBoxTitlePosition.none => EdgeInsets.zero,
      CupertinoBoxTitlePosition.aboveTop ||
      CupertinoBoxTitlePosition.atTop ||
      CupertinoBoxTitlePosition.belowTop => EdgeInsets.only(top: trim(insets.top)),
      CupertinoBoxTitlePosition.aboveBottom ||
      CupertinoBoxTitlePosition.atBottom ||
      CupertinoBoxTitlePosition.belowBottom => EdgeInsets.only(bottom: trim(insets.bottom)),
    };
  }

  @override
  Widget build(BuildContext context) {
    if (box.transparent) {
      // `isTransparent` keeps the layout and drops the drawing, so there is
      // nothing to paint and still a box's worth of space.
      return const SizedBox.expand();
    }

    final bool custom = box.style == CupertinoBoxStyle.custom;
    final Color? border = custom
        ? CupertinoDynamicColor.resolve(
            box.borderColor ?? CupertinoColors.secondaryLabel,
            context,
          )
        : null;
    final Color fill = custom
        ? CupertinoDynamicColor.resolve(
            box.fillColor ?? const Color(0x00000000),
            context,
          )
        : CupertinoDynamicColor.resolve(CupertinoColors.tertiarySystemFill, context);
    final double width = custom ? (box.borderWidth ?? _kDefaultBorderWidth) : 0.0;
    final double radius = custom ? (box.cornerRadius ?? 0.0) : _kPaintedPrimaryRadius;

    return Padding(
      padding: _bandTrim,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          border: border == null || width <= 0.0 ? null : Border.all(color: border, width: width),
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

/// The painted box's title, placed in the band the content inset reserved for
/// it.
///
/// Positioned rather than laid out in a column, so that the title cannot change
/// the box's size: the band is already part of [insets], and a title longer
/// than the box is clipped exactly as `NSBox` clips one.
class _BoxTitle extends StatelessWidget {
  const _BoxTitle({required this.text, required this.position, required this.insets});

  final String text;
  final CupertinoBoxTitlePosition position;
  final EdgeInsets insets;

  bool get _atTop => switch (position) {
    CupertinoBoxTitlePosition.aboveTop ||
    CupertinoBoxTitlePosition.atTop ||
    CupertinoBoxTitlePosition.belowTop => true,
    CupertinoBoxTitlePosition.none ||
    CupertinoBoxTitlePosition.aboveBottom ||
    CupertinoBoxTitlePosition.atBottom ||
    CupertinoBoxTitlePosition.belowBottom => false,
  };

  @override
  Widget build(BuildContext context) {
    if (position == CupertinoBoxTitlePosition.none) {
      return const SizedBox.shrink();
    }
    final TextDirection direction = Directionality.of(context);
    final TextStyle style = CupertinoTheme.of(
      context,
    ).textTheme.textStyle.copyWith(fontSize: _kTitleFontSize);
    final double band = _atTop ? insets.top : insets.bottom;

    return Positioned.directional(
      textDirection: direction,
      start: _kTitleLeadingInset,
      top: _atTop ? 0.0 : null,
      bottom: _atTop ? null : 0.0,
      // The band is the height the inset reserved, which for a custom box is
      // none at all -- so the title draws over the content there, as it does
      // on a Mac. `height: 0` would collapse it, so an unreserved band gets
      // the text's own height instead.
      height: band > 0.0 ? band : null,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _kTitleHorizontalPadding),
          child: Text(text, style: style, maxLines: 1, overflow: TextOverflow.clip),
        ),
      ),
    );
  }
}
