// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../bottom_tab_bar.dart';
/// @docImport '../icons.dart';
/// @docImport '../nav_bar.dart';
/// @docImport 'backends/native_material.dart';
/// @docImport 'cupertino_pop_up_button.dart';
/// @docImport 'sf_symbols.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../button.dart';
import '../colors.dart';
import '../constants.dart';
import '../theme.dart';
import 'backends/native_toolbar.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';
import 'native_system.dart';

/// The height of a toolbar where the system has no height to offer.
///
/// 44 is [kMinInteractiveDimensionCupertino], the Cupertino minimum tappable
/// square, and it is the right number for a bar this package *paints*: on
/// macOS, on Android, on the web and under `flutter test` there is no
/// `UIToolbar` behind it for the height to have to match.
///
/// It is **not** a UIKit metric, which is what it was mistaken for until #78.
/// It only happened to equal one: a standard `UIToolbar` was 44 points high
/// through iOS 18, and iOS 26 made it 48. So where there is a real bar to
/// match, the height comes from [_toolbarHeight] asking it, and this is only
/// the floor to stand on when nobody answers.
const double _kToolbarHeight = kMinInteractiveDimensionCupertino;

/// The height to lay a toolbar out at, asked of UIKit where UIKit is listening.
///
/// The painted bar is this widget's measure — it lays out, it is never
/// painted, and the real `UIToolbar` fills the box it produced — so this one
/// number decides the size of the system control. Reading it from the bar is
/// the difference between a `UIToolbar` drawn at its own height and one
/// squeezed into four points less of it on every iOS 26 device.
///
/// Falls back to [_kToolbarHeight] wherever the synchronous bridge has nothing
/// to say, which is every platform without a `UIToolbar` on it.
double _toolbarHeight() =>
    CupertinoNativeSystem.systemBarHeight(CupertinoSystemBar.toolbar) ?? _kToolbarHeight;

/// How far an item's content sits from the next item, and from the bar's end.
///
/// `UIBarButtonItem` publishes no inset, so this is [CupertinoButton]'s own
/// large-size horizontal padding rounded to the 16 a bar's leading item sits
/// at on iOS. Only the horizontal half of that padding survives here: see
/// [_ComposedToolbar._slot].
const double _kItemHorizontalPadding = 16.0;

/// The weight the painted bar draws a [CupertinoToolbarItemStyle.done] label
/// in.
///
/// UIKit gives the prominent style a semibold label, which is the same w600
/// the Cupertino text theme uses for a navigation bar's middle title. This is
/// only the painted bar's business: a real `UIBarButtonItem` is told the style
/// and draws it itself.
const FontWeight _kDoneFontWeight = FontWeight.w600;

/// How a slot in a [CupertinoToolbar] is filled.
///
/// UIKit expresses the two spacers as system `UIBarButtonItem`s rather than as
/// a property of a button, so they are a kind here rather than a flag — a
/// spacer has no label, no icon and nothing to tap.
enum CupertinoToolbarItemKind {
  /// A tappable item, with a label, an icon, or both.
  button,

  /// A spacer that takes whatever room is left, shared equally with the other
  /// flexible spacers in the same bar.
  flexibleSpace,

  /// A spacer of a fixed width.
  fixedSpace,
}

/// How prominently a [CupertinoToolbarItem] is drawn.
///
/// `UIBarButtonItem.Style`.
enum CupertinoToolbarItemStyle {
  /// The ordinary item. `UIBarButtonItem.Style.plain`, and its own default.
  plain,

  /// The item that finishes the task the bar belongs to, drawn with more
  /// emphasis and not grouped with the items beside it.
  ///
  /// `UIBarButtonItem.Style.done`, which iOS 26 renamed `.prominent` without
  /// changing it.
  done,
}

/// One slot in a [CupertinoToolbar].
///
/// Either a button — the default constructor — or one of the two spacers.
/// [CupertinoToolbar.items] counts all three, so an item's position in that
/// list is its position in the bar.
@immutable
class CupertinoToolbarItem {
  /// Creates a tappable item showing [label], [icon], or both.
  ///
  /// An item with a null [onPressed] is disabled, as a null callback disables
  /// every other control in this package.
  const CupertinoToolbarItem({
    this.label,
    this.icon,
    this.style = CupertinoToolbarItemStyle.plain,
    this.onPressed,
  }) : kind = CupertinoToolbarItemKind.button,
       // `UIBarButtonItem.width` is 0 by default and means nothing to a
       // button; see the fixedSpace constructor.
       width = 0.0,
       assert(
         label != null || icon != null,
         'A toolbar button needs a label, an icon, or both: a UIBarButtonItem '
         'with neither is a blank gap that can still be tapped.',
       );

  /// Creates a spacer that takes whatever room the buttons leave.
  ///
  /// `UIBarButtonItem.SystemItem.flexibleSpace`. Several of them in one bar
  /// share the leftover room equally, which is how a toolbar is centred or
  /// pushed to one end.
  const CupertinoToolbarItem.flexibleSpace()
    : kind = CupertinoToolbarItemKind.flexibleSpace,
      label = null,
      icon = null,
      style = CupertinoToolbarItemStyle.plain,
      width = 0.0,
      onPressed = null;

  /// Creates a spacer [width] points wide.
  ///
  /// `UIBarButtonItem.SystemItem.fixedSpace`, whose width is the item's own
  /// `width` property.
  const CupertinoToolbarItem.fixedSpace(this.width)
    : kind = CupertinoToolbarItemKind.fixedSpace,
      label = null,
      icon = null,
      style = CupertinoToolbarItemStyle.plain,
      onPressed = null,
      assert(width >= 0.0, 'A fixed space cannot be narrower than nothing.');

  /// Which of the three kinds of slot this is.
  final CupertinoToolbarItemKind kind;

  /// The item's label. `UIBarItem.title`.
  final String? label;

  /// The item's icon, resolved to an SF Symbol.
  ///
  /// Only [CupertinoIcons] glyphs that map to a symbol reach the system
  /// control; see [CupertinoSfSymbols.nameFor] and the note on
  /// [CupertinoToolbar] about the ones that do not.
  final IconData? icon;

  /// How prominently the item is drawn. Defaults to
  /// [CupertinoToolbarItemStyle.plain], which is `UIBarButtonItem.Style`'s own
  /// default.
  final CupertinoToolbarItemStyle style;

  /// How wide a [CupertinoToolbarItemKind.fixedSpace] is. Zero, and ignored,
  /// for every other kind.
  final double width;

  /// Called when the item is tapped. Null disables the item.
  final VoidCallback? onPressed;
}

/// A bar of actions that belongs to the screen it sits on, normally along the
/// bottom.
///
/// On iOS this is a real `UIToolbar` holding real `UIBarButtonItem`s, so the
/// item spacing, the highlight under a press, the way a label shrinks to fit,
/// the shared background iOS 26 draws behind a run of items and the
/// accessibility tree are all UIKit's rather than this package's.
///
/// There is no `CupertinoToolbar` in `package:cupertino_ui` — iOS has the
/// control and upstream has no widget for it — so this API is this package's
/// own, named for the Flutter caller rather than for UIKit.
///
/// ```dart
/// CupertinoToolbar(
///   items: <CupertinoToolbarItem>[
///     CupertinoToolbarItem(icon: CupertinoIcons.share, onPressed: _share),
///     const CupertinoToolbarItem.flexibleSpace(),
///     CupertinoToolbarItem(
///       label: 'Done',
///       style: CupertinoToolbarItemStyle.done,
///       onPressed: _done,
///     ),
///   ],
/// )
/// ```
///
/// The bar has no enabled state of its own: `UIToolbar` has none either, and
/// carries it on each `UIBarButtonItem` instead, which is where
/// [CupertinoToolbarItem.onPressed] lands. A bar whose every item is disabled
/// is the nearest thing to a disabled toolbar, and it is what UIKit would show
/// too.
///
/// ## Where there is no system toolbar
///
/// On every non-Apple platform, on macOS — `NSToolbar` belongs to a *window*
/// and cannot be embedded in a view, so it is not this control's Mac half —
/// and under `flutter test`, the bar is composed here: a row of
/// [CupertinoButton]s on a bar-coloured surface, with both spacers honoured.
/// It is the same 44 points tall either way, so swapping backends never moves
/// anything around it.
///
/// Two things the composed bar does not have:
///
///  * [translucent]. A translucent bar's background is a system material —
///    a `UIVisualEffectView` — and this package does not imitate those. The
///    property reaches `UIToolbar` and is otherwise inert; where a blur is
///    wanted deliberately, [CupertinoNativeMaterial] is the real thing.
///  * UIKit's own metrics inside the bar. The composed row uses
///    [CupertinoButton]'s padding, not `UIBarButtonItem`'s, because this
///    package has no published figure for the latter. The bar's own box is
///    identical; what differs is where the labels sit inside it.
///
/// ## Icons that have no SF Symbol
///
/// 15 of the glyphs [CupertinoIcons] names have no symbol that draws the same
/// thing. An item that asks for one *and* carries a label renders natively and
/// shows the label alone. An item that asks for one and has no label would
/// reach `UIBarButtonItem` as a blank, tappable gap, so the whole bar keeps the
/// composed form instead, which draws the glyph from the icon font. See
/// [NativeCupertinoToolbar.fallbackReason].
///
/// Before iOS 16 a `UIBarButtonItem` cannot hold a title and an image at once —
/// `UIBarButtonItem(title:image:target:action:menu:)` is the initializer that
/// takes both, and it is iOS 16 — so on iOS 15 an item given both shows the
/// icon, with the label still carried as its accessibility label.
///
/// ## What this control is not
///
/// A `UIBarButtonItem` can also hold a `UIMenu`, be a `customView`, or be
/// grouped for customisation. None of that is in this widget: the schema this
/// control is built against describes a bar of plain actions and two spacers,
/// and a menu on a bar item is out of its scope. [CupertinoPopUpButton] is the
/// way to a real `UIMenu` today.
///
/// See also:
///
///  * [CupertinoNativeControl.toolbar], which records that this is iOS-only
///    and why.
///  * [CupertinoTabBar], for the other bottom bar — tabs, not actions.
///  * <https://developer.apple.com/design/human-interface-guidelines/toolbars/>
class CupertinoToolbar extends StatelessWidget {
  /// Creates a toolbar of [items].
  const CupertinoToolbar({
    super.key,
    required this.items,
    this.itemColor,
    this.backgroundColor,
    this.translucent = true,
  });

  /// The slots, in order, spacers included.
  ///
  /// `UIToolbar.items`. The list is the bar: UIKit lays the items out in the
  /// order given and the spacers decide where they land.
  final List<CupertinoToolbarItem> items;

  /// The colour of the items' labels and icons.
  ///
  /// `UIToolbar.tintColor`. Null leaves the system default, which is the
  /// app's own accent colour.
  final Color? itemColor;

  /// The bar's own background colour.
  ///
  /// `UIToolbar.barTintColor`, whose default is nil — the system's bar
  /// background. The composed bar uses [CupertinoThemeData.barBackgroundColor]
  /// when this is null, which is what [CupertinoTabBar] and
  /// [CupertinoNavigationBar] do.
  final Color? backgroundColor;

  /// Whether the bar's background is the system's translucent material rather
  /// than an opaque fill.
  ///
  /// Defaults to true, which is `UIToolbar.isTranslucent`'s own default on
  /// iOS 7 and later. Inert in the composed bar; see the class doc.
  final bool translucent;

  @override
  Widget build(BuildContext context) {
    _ComposedToolbar composed({required bool measuring}) {
      return _ComposedToolbar(
        items: items,
        itemColor: itemColor,
        backgroundColor: backgroundColor,
        measuring: measuring,
      );
    }

    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.toolbar,
      fallback: NativeCupertinoToolbar.fallbackReason(items: items),
    )) {
      return composed(measuring: false);
    }
    // The composed bar is also the measure: it lays out, it is never painted,
    // and the `UIToolbar` fills the box it produced. See _toolbarHeight for
    // where that box's height comes from, and why it is not a constant.
    return NativeMeasuredView(
      sizedBy: composed(measuring: true),
      child: NativeCupertinoToolbar(
        items: items,
        itemColor: itemColor,
        backgroundColor: backgroundColor,
        translucent: translucent,
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IntProperty('items', items.length));
    properties.add(ColorProperty('itemColor', itemColor, defaultValue: null));
    properties.add(ColorProperty('backgroundColor', backgroundColor, defaultValue: null));
    properties.add(
      FlagProperty('translucent', value: translucent, ifFalse: 'opaque'),
    );
  }
}

/// The bar, composed by this package where there is no `UIToolbar`.
///
/// This is the whole control and not a sketch of one: the buttons fire, the
/// disabled ones do not, and both spacers do what they do natively — a
/// flexible space takes an equal share of the room left over, a fixed space
/// takes the width it was given. It runs under `flutter test` and on every
/// platform UIKit is not, so it has to work.
class _ComposedToolbar extends StatelessWidget {
  const _ComposedToolbar({
    required this.items,
    required this.itemColor,
    required this.backgroundColor,
    required this.measuring,
  });

  final List<CupertinoToolbarItem> items;
  final Color? itemColor;
  final Color? backgroundColor;

  /// Whether this tree exists only to be laid out.
  ///
  /// The measuring copy is never painted or hit-tested, so its buttons are
  /// built without their callbacks. The geometry is identical either way: a
  /// [CupertinoButton]'s box does not depend on whether it is enabled.
  final bool measuring;

  Widget _slot(CupertinoToolbarItem item) {
    switch (item.kind) {
      case CupertinoToolbarItemKind.flexibleSpace:
        // Flex 1 each, so several of them divide the leftover room equally,
        // which is what UIKit does with several flexible spaces.
        return const Spacer();
      case CupertinoToolbarItemKind.fixedSpace:
        return SizedBox(width: item.width);
      case CupertinoToolbarItemKind.button:
        return CupertinoButton(
          foregroundColor: itemColor,
          // Bar-item metrics, not button metrics. A `CupertinoButton` left to
          // its defaults is 16 points of padding above and below its label
          // plus a 44-point minimum box, so its own height lands at about 58 --
          // taller than the 44-point bar it sits in, which left a label item
          // sliced in half across the glyphs. A `UIBarButtonItem` has no
          // vertical padding of its own: the bar's height is the item's
          // height, and the horizontal inset is all that is left.
          padding: const EdgeInsets.symmetric(horizontal: _kItemHorizontalPadding),
          minimumSize: Size.zero,
          onPressed: measuring ? null : item.onPressed,
          // A Row even for a label-only item, which is also what keeps these
          // buttons painted: CupertinoButton reaches a real UIButton only for
          // a Text or a symbol child, and a bar of platform views inside the
          // measuring copy of a bar that is itself a platform view would be
          // paid for and never shown.
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (item.icon != null) Icon(item.icon),
              if (item.icon != null && item.label != null) const SizedBox(width: 6),
              if (item.label != null)
                Text(
                  item.label!,
                  // Merged into the style CupertinoButton put in scope, so
                  // only the weight moves.
                  style: item.style == CupertinoToolbarItemStyle.done
                      ? const TextStyle(fontWeight: _kDoneFontWeight)
                      : null,
                ),
            ],
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color surface = CupertinoDynamicColor.resolve(
      backgroundColor ?? CupertinoTheme.of(context).barBackgroundColor,
      context,
    );
    return SizedBox(
      height: _toolbarHeight(),
      child: ColoredBox(
        color: surface,
        // A Row, so the leading item leads in LTR and trails in RTL, which is
        // how UIKit mirrors a toolbar's items.
        child: Row(
          children: <Widget>[
            for (final CupertinoToolbarItem item in items) _slot(item),
          ],
        ),
      ),
    );
  }
}
