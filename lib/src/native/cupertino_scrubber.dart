// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart';

import '../colors.dart';
import 'backends/native_scrubber.dart';
import 'cupertino_icon.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';

/// The height of a scrubber, and of every item in it.
///
/// Measured: `NSScrubber.intrinsicContentSize` is `(-1, 30)` — no opinion
/// about width, thirty points tall — and `NSScrubberFlowLayout.itemSize`
/// defaults to 50 by 30. The two 30s are the same number, so there is one
/// vertical measurement here and not two.
///
/// It is advice rather than a constraint: a scrubber given a 56-point box lays
/// its items out at 56, measured, which is why [CupertinoScrubber.itemHeight]
/// exists at all.
const double kCupertinoScrubberHeight = 30.0;

/// The default width of one item under [CupertinoScrubberLayout.flow].
///
/// `NSScrubberFlowLayout.itemSize.width`, measured.
const double kCupertinoScrubberItemWidth = 50.0;

/// The size of an item's text.
///
/// Measured off `NSScrubberTextItemView`'s own text field: 15 points, not the
/// 13 the rest of the Mac uses. For the composed row only — the real item view
/// brings its own.
const double _kScrubberTextSize = 15.0;

/// The radius of the painted selection fill, and the width of the painted
/// ring.
///
/// This package's own, for the composed row only. AppKit publishes neither,
/// and the real control draws its own: `NSScrubberSelectionStyle` hands back an
/// opaque `_NSScrubberRoundedBackgroundSelectionStyle` with nothing readable on
/// it, measured.
const double _kSelectionRadius = 6.0;
const double _kSelectionRingWidth = 1.0;

/// How much a disabled row is dimmed by in the composed version.
///
/// The real control is *not* dimmed, and that is deliberate rather than an
/// oversight: `NSScrubber` is not an `NSControl` and responds to neither
/// `isEnabled` nor `setEnabled:`, measured, so AppKit has no disabled scrubber
/// to copy and this package does not invent one. See
/// [CupertinoScrubber.enabled].
const double _kDisabledOpacity = 0.5;

/// One item in a [CupertinoScrubber].
///
/// Either a [title] or a [symbol], because AppKit ships exactly two item-view
/// classes and one item is one view: `NSScrubberTextItemView` holds a string
/// and `NSScrubberImageItemView` holds an image. An item carrying both sends
/// the symbol; there is no third class that holds the pair.
@immutable
class CupertinoScrubberItem {
  /// An item showing [title].
  const CupertinoScrubberItem({this.title, this.symbol});

  /// An item showing text. `NSScrubberTextItemView.title`.
  const CupertinoScrubberItem.text(String this.title) : symbol = null;

  /// An item showing an SF Symbol. `NSScrubberImageItemView.image`.
  const CupertinoScrubberItem.symbol(String this.symbol) : title = null;

  /// The item's text, if it has any.
  ///
  /// The real item view has no intrinsic width — measured — so the layout
  /// decides how wide the item is and a longer title is clipped rather than
  /// widening it. [CupertinoScrubber.itemWidth] is the knob for that.
  final String? title;

  /// The item's SF Symbol name, if it has one. Wins over [title].
  final String? symbol;

  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is CupertinoScrubberItem && other.title == title && other.symbol == symbol;
  }

  @override
  int get hashCode => Object.hash(title, symbol);
}

/// Which `NSScrubberLayout` arranges a [CupertinoScrubber]'s items.
enum CupertinoScrubberLayout {
  /// `NSScrubberFlowLayout`. Every item is [CupertinoScrubber.itemWidth] wide,
  /// laid end to end with [CupertinoScrubber.itemSpacing] between them, and the
  /// row scrolls when they overflow. AppKit's own default layout.
  flow,

  /// `NSScrubberProportionalLayout`. The row's width is divided by
  /// [CupertinoScrubber.visibleItems] and every item gets an equal share.
  /// Measured: five visible items across 380 points gave each one exactly 76.
  proportional,
}

/// Whether a [CupertinoScrubber]'s items hold still or scroll under the
/// pointer. `NSScrubber.mode`.
enum CupertinoScrubberMode {
  /// `NSScrubber.Mode.fixed`, AppKit's default. The items stay put and a click
  /// picks the one under the pointer.
  fixed,

  /// `NSScrubber.Mode.free`. The row scrolls under the pointer and the
  /// selection follows it.
  free,
}

/// What marks the selected item in a [CupertinoScrubber].
enum CupertinoScrubberSelectionStyle {
  /// Nothing marks it. `nil`, which is AppKit's own default for both
  /// `selectionBackgroundStyle` and `selectionOverlayStyle` — measured.
  hidden,

  /// `NSScrubberSelectionStyle.roundedBackground`, which fills behind the
  /// item.
  ///
  /// Touch Bar only, in practice: the view AppKit hands back for this style
  /// draws nothing at all in a window, checked on screen with the row
  /// selected, with and without `floatsSelectionViews`. It is here because it
  /// is one of AppKit's two styles and a caller putting a scrubber in a real
  /// Touch Bar wants it; it is not what [CupertinoScrubber] defaults to.
  roundedBackground,

  /// `NSScrubberSelectionStyle.outlineOverlay`, which rings it.
  outlineOverlay,
}

/// Where the selection comes to rest. `NSScrubber.itemAlignment`.
enum CupertinoScrubberItemAlignment {
  /// `NSScrubber.ItemAlignment.none`, AppKit's default.
  ///
  /// Spelled `unaligned` here because the wire enum has to be: `case .none`
  /// against an optional enum in Swift binds `Optional.none` and never the
  /// enum's own `none`, so the schema names it something else and this follows
  /// the schema.
  unaligned,

  /// `NSScrubber.ItemAlignment.leading`.
  leading,

  /// `NSScrubber.ItemAlignment.center`.
  center,

  /// `NSScrubber.ItemAlignment.trailing`.
  trailing,
}

/// A row of items you flick through: a real `NSScrubber` on macOS.
///
/// Best known from the Touch Bar, where it is the control that shows a strip of
/// emoji or a timeline, and perfectly usable in an ordinary window — which is
/// where this puts it. `NSScrubber` is macOS 10.12.2, below this package's
/// floor, so there is no version to check.
///
/// Nothing in Flutter or `package:cupertino_ui` looks like this, so
/// `CupertinoScrubber` has no upstream counterpart and is one of the widgets
/// this package adds rather than replaces.
///
/// ## Why this control is here and `NSTableView` is not
///
/// `NSScrubber` is data-source-driven: it asks a delegate for the view at an
/// index, which is the same shape that keeps `NSTableView` and `NSOutlineView`
/// out of this package. The difference is what the answer can be. A table row
/// holds any view the caller writes, and a view written in Dart does not exist
/// as far as AppKit is concerned. A scrubber item is one of exactly two AppKit
/// classes — `NSScrubberTextItemView`, whose whole content is a string, and
/// `NSScrubberImageItemView`, whose whole content is an image — both measured
/// as `NSScrubberArrangedView` subclasses carrying nothing else. So
/// [CupertinoScrubberItem]'s two fields are not a reduction of the control's
/// vocabulary; they are the whole of it, and a caller who wants an arbitrary
/// widget in an item is asking for a third class AppKit does not ship.
///
/// ## Three places this does not take AppKit's own drawing
///
/// `NSScrubber` is a Touch Bar control that AppKit also lets you put in a
/// window, and three of its defaults only make sense on the strip. All three
/// were measured, and each would ship a broken control if passed through:
///
///  * **The appearance.** A scrubber pins itself to the Touch Bar's own
///    appearance — `effectiveAppearance` is `NSAppearanceNameFunctionRow` even
///    inside an ordinary aqua window — so every system colour it resolves comes
///    out of the Touch Bar's palette. The backend pins it to the window's
///    instead.
///  * **The label colour.** `NSScrubberTextItemView`'s text field is coloured
///    `alternateSelectedControlTextColor`, which resolves to pure white under
///    Aqua, Dark Aqua and Function Row alike. That is right on a dark strip and
///    invisible in a window: the row lays out, the items are there, and nothing
///    can be read. The backend sets `labelColor`.
///  * **The selection mark.** AppKit offers two, a rounded fill behind the
///    item and a ring over it, and defaults to neither. Of the two only the
///    ring survives a window: checked on screen, a row asking for
///    `NSScrubberSelectionStyle.roundedBackground` and nothing else shows no
///    mark at all on the selected item, floating selection views or not, while
///    the same row with `outlineOverlay` rings it. So the default this widget
///    declares is the ring — see [CupertinoScrubber.selectionOverlayStyle].
///
/// A third is a correction rather than a departure:
/// `NSScrubberImageItemView`'s image view arrives at
/// `scaleProportionallyUpOrDown`, which enlarges a 16-point SF Symbol to the
/// item's full width and then clips it to the row's height. The backend asks
/// for `scaleProportionallyDown`, so a symbol draws at its own size, centred
/// and whole.
///
/// ## Everywhere else
///
/// A composed row: the items laid out the same way, the same size, scrolling
/// horizontally, with the selected one ringed or filled. It is what `flutter
/// test` sees and what iOS gets, and it is a drawing of the control rather than
/// the control — it has no arrow buttons, no content indicators, and no
/// free-scrubbing mode, because those are `NSScrubber`'s own chrome and a
/// painted imitation of them would be a different thing wearing the name.
class CupertinoScrubber extends StatelessWidget {
  /// Creates a row of [items].
  const CupertinoScrubber({
    super.key,
    required this.items,
    this.selectedIndex,
    this.onSelectedIndexChanged,
    this.layout = CupertinoScrubberLayout.flow,
    this.itemWidth = kCupertinoScrubberItemWidth,
    this.itemHeight = kCupertinoScrubberHeight,
    this.itemSpacing = 0.0,
    this.visibleItems = 5,
    this.mode = CupertinoScrubberMode.fixed,
    this.selectionBackgroundStyle = CupertinoScrubberSelectionStyle.hidden,
    this.selectionOverlayStyle = CupertinoScrubberSelectionStyle.outlineOverlay,
    this.itemAlignment = CupertinoScrubberItemAlignment.unaligned,
    this.showsArrowButtons = false,
    this.showsAdditionalContentIndicators = false,
    this.floatsSelectionViews = false,
    this.continuous = false,
    this.backgroundColor,
    this.enabled = true,
  }) : assert(itemWidth > 0.0, 'itemWidth is a width'),
       assert(itemHeight > 0.0, 'itemHeight is a height'),
       assert(itemSpacing >= 0.0, 'itemSpacing is a distance'),
       assert(visibleItems > 0, 'a proportional layout shows at least one item');

  /// The row's items, in order.
  final List<CupertinoScrubberItem> items;

  /// The selected item, or null for none.
  ///
  /// Null rather than -1 at this level: -1 is how `NSScrubber` spells it and
  /// the backend translates. An index outside [items] is treated as null,
  /// because AppKit does not clamp — writing 99 to a five-item scrubber leaves
  /// `selectedIndex` at 99, measured — and a selection that cannot be drawn is
  /// worse than none.
  final int? selectedIndex;

  /// Called with the index of the item the user picked.
  ///
  /// Null makes the row inert, the same reading of a missing callback the rest
  /// of this package uses.
  final ValueChanged<int>? onSelectedIndexChanged;

  /// Which layout arranges the items.
  final CupertinoScrubberLayout layout;

  /// How wide one item is under [CupertinoScrubberLayout.flow].
  ///
  /// Ignored by [CupertinoScrubberLayout.proportional], which computes its own
  /// widths. Both are pushed down whatever the layout, because they are the
  /// layout objects' own state and AppKit simply never reads the one that does
  /// not apply.
  final double itemWidth;

  /// How tall the row and its items are. Both, because they are one number:
  /// see [kCupertinoScrubberHeight].
  final double itemHeight;

  /// The gap between items under [CupertinoScrubberLayout.flow].
  final double itemSpacing;

  /// How many items [CupertinoScrubberLayout.proportional] fits across the row.
  final int visibleItems;

  /// Whether the items hold still or scroll under the pointer.
  final CupertinoScrubberMode mode;

  /// What fills behind the selected item.
  ///
  /// Defaults to [CupertinoScrubberSelectionStyle.hidden], which is also
  /// AppKit's own default: a fresh `NSScrubber` has nil for both selection
  /// styles, measured. The mark this widget declares is the overlay, not the
  /// fill — see [selectionOverlayStyle].
  final CupertinoScrubberSelectionStyle selectionBackgroundStyle;

  /// What is drawn over the selected item.
  ///
  /// The two styles stack, which is why AppKit has both and why this does: a
  /// scrubber can fill behind the selected item and ring it at once.
  ///
  /// Defaults to [CupertinoScrubberSelectionStyle.outlineOverlay], which is
  /// *not* AppKit's default — a fresh `NSScrubber` marks the selection in no
  /// way at all. That is a sensible default for the Touch Bar, where the
  /// owning app always sets one, and a poor one for a widget: a row that shows
  /// nothing when you pick an item reads as broken. So this widget declares a
  /// default and says so here.
  ///
  /// It is the ring and not the fill because the fill is the one of the two
  /// that does not survive a window: checked on screen, the selected item of a
  /// row with [CupertinoScrubberSelectionStyle.roundedBackground] and nothing
  /// else is marked in no way at all, while the same row with the ring draws
  /// it. [CupertinoScrubberSelectionStyle.hidden] asks for AppKit's own
  /// nothing back.
  final CupertinoScrubberSelectionStyle selectionOverlayStyle;

  /// Where the selection comes to rest.
  final CupertinoScrubberItemAlignment itemAlignment;

  /// Whether the arrow buttons at each end are shown.
  /// `NSScrubber.showsArrowButtons`, false by default, measured. The composed
  /// row has none.
  final bool showsArrowButtons;

  /// Whether the row hints that there is more beyond its edges.
  /// `NSScrubber.showsAdditionalContentIndicators`, false by default, measured.
  /// The composed row has none.
  final bool showsAdditionalContentIndicators;

  /// Whether the selection marker floats over the items rather than scrolling
  /// with them. `NSScrubber.floatsSelectionViews`, false by default, measured.
  final bool floatsSelectionViews;

  /// Whether every item the pointer crosses is reported rather than only the
  /// one it stops on. `NSScrubber.isContinuous`, false by default, measured.
  final bool continuous;

  /// The row's background, or null to keep AppKit's.
  ///
  /// `NSScrubber.backgroundColor` is non-nil out of the box — measured — so
  /// null here means "leave the control's own" and not "no background".
  final Color? backgroundColor;

  /// Whether the row responds to the pointer.
  ///
  /// False stops it responding. On macOS it changes nothing about how the row
  /// is *drawn*, because `NSScrubber` has no disabled state to draw: it is not
  /// an `NSControl` and responds to neither `isEnabled` nor `setEnabled:`,
  /// measured. The composed row dims itself, which is a liberty the painted
  /// version can take and the real control cannot.
  final bool enabled;

  /// The selection, or null when it points outside [items].
  int? get _resolvedIndex {
    final int? index = selectedIndex;
    if (index == null || index < 0 || index >= items.length) {
      return null;
    }
    return index;
  }

  @override
  Widget build(BuildContext context) {
    final Widget composed = _composed(context);
    // No fallbackReason. Every field here lands on a documented `NSScrubber`
    // property, and the one thing a caller might want that the control cannot
    // do — an arbitrary widget inside an item — is not expressible in
    // `CupertinoScrubberItem`, so there is no configuration of this widget the
    // system control would have to refuse. Anything that is not macOS gets the
    // composed row because shouldRenderNatively already answers false there.
    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.scrubber,
    )) {
      return composed;
    }
    return NativeMeasuredView(
      sizedBy: composed,
      child: NativeCupertinoScrubber(
        items: items,
        selectedIndex: _resolvedIndex,
        layout: layout,
        itemWidth: itemWidth,
        itemHeight: itemHeight,
        itemSpacing: itemSpacing,
        visibleItems: visibleItems,
        mode: mode,
        selectionBackgroundStyle: selectionBackgroundStyle,
        selectionOverlayStyle: selectionOverlayStyle,
        itemAlignment: itemAlignment,
        showsArrowButtons: showsArrowButtons,
        showsAdditionalContentIndicators: showsAdditionalContentIndicators,
        floatsSelectionViews: floatsSelectionViews,
        continuous: continuous,
        backgroundColor: backgroundColor,
        onSelectedIndexChanged: onSelectedIndexChanged,
        enabled: enabled,
      ),
    );
  }

  /// The composed row: what `flutter test` sees, what iOS gets, and the box the
  /// system control is given on macOS.
  Widget _composed(BuildContext context) {
    final bool live = enabled && onSelectedIndexChanged != null;
    final Widget row = switch (layout) {
      // Fixed widths, so the row is as wide as its items and scrolls when that
      // is more than the box.
      CupertinoScrubberLayout.flow => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int index = 0; index < items.length; index += 1) ...<Widget>[
              if (index > 0 && itemSpacing > 0.0) SizedBox(width: itemSpacing),
              SizedBox(width: itemWidth, child: _item(context, index, live: live)),
            ],
          ],
        ),
      ),
      // An equal share of the box each, which is the proportional layout's
      // whole behaviour — measured, the width divided by the count exactly.
      CupertinoScrubberLayout.proportional => LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.hasBoundedWidth
              ? constraints.maxWidth / visibleItems
              : itemWidth;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (int index = 0; index < items.length; index += 1)
                  SizedBox(width: width, child: _item(context, index, live: live)),
              ],
            ),
          );
        },
      ),
    };
    // Height only. A width of `double.infinity` here would be a trap: this
    // subtree is also what `NativeMeasuredView` lays out to size the platform
    // view, and it has to survive an unbounded-width parent -- a
    // `CupertinoListTile` trailing slot, a `Row` child, an intrinsic-width
    // pass. Left to itself the horizontal scroll view takes the whole width
    // where there is one and sizes to its items where there is not, which is
    // what `NSScrubber` does too: it reports no intrinsic width at all.
    final Widget sized = SizedBox(
      height: itemHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(color: backgroundColor),
        child: row,
      ),
    );
    // Dimmed only in the composed version; see `enabled`.
    if (enabled) {
      return sized;
    }
    return Opacity(opacity: _kDisabledOpacity, child: sized);
  }

  /// One item, with whatever marks the selection drawn around it.
  Widget _item(BuildContext context, int index, {required bool live}) {
    final CupertinoScrubberItem item = items[index];
    final bool selected = _resolvedIndex == index;
    final String? symbol = item.symbol;
    final Widget content = symbol != null
        ? Center(child: CupertinoIcon.symbol(symbol))
        : Center(
            child: Text(
              item.title ?? '',
              maxLines: 1,
              overflow: TextOverflow.clip,
              softWrap: false,
              style: TextStyle(
                // 15 points, measured off `NSScrubberTextItemView`'s own text
                // field — not the 13 the rest of the Mac uses.
                fontSize: _kScrubberTextSize,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
          );
    final Widget marked = DecoratedBox(
      decoration: BoxDecoration(
        color: selected && selectionBackgroundStyle == CupertinoScrubberSelectionStyle.roundedBackground
            ? CupertinoColors.tertiarySystemFill.resolveFrom(context)
            : null,
        border: selected && selectionOverlayStyle == CupertinoScrubberSelectionStyle.outlineOverlay
            ? Border.all(
                color: CupertinoColors.separator.resolveFrom(context),
                width: _kSelectionRingWidth,
              )
            : null,
        borderRadius: BorderRadius.circular(_kSelectionRadius),
      ),
      child: content,
    );
    if (!live) {
      return marked;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onSelectedIndexChanged?.call(index),
      child: marked,
    );
  }
}
