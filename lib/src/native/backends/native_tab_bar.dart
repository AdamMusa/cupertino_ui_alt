// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../bottom_tab_bar.dart';
/// @docImport '../../tab_scaffold.dart';
/// @docImport '../cupertino_icon.dart';
/// @docImport 'native_date_picker.dart';
/// @docImport 'native_label.dart';
/// @docImport 'native_segmented_control.dart';
library;

import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
// The schema's own NativeTabBarItem carries the same name as the widget-facing
// one declared below, so the wire form is reached through a prefix.
import '../generated/cupertino_native.g.dart' as wire;
import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// One tab, reduced to what a `UITabBarItem` holds.
@immutable
class NativeTabBarItem {
  /// Creates the description of one native tab.
  const NativeTabBarItem({required this.symbol, this.selectedSymbol, this.label, this.tooltip});

  /// The SF Symbol for the tab's icon.
  final String symbol;

  /// The SF Symbol for the icon shown while the tab is selected, if the item
  /// gave a different one.
  final String? selectedSymbol;

  /// The tab's title.
  final String? label;

  /// The tab's accessibility hint.
  final String? tooltip;

  /// This item as the native side reads it.
  wire.NativeTabBarItem toWire() {
    return wire.NativeTabBarItem(
      symbol: symbol,
      selectedSymbol: selectedSymbol,
      label: label,
      tooltip: tooltip,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is NativeTabBarItem &&
        other.symbol == symbol &&
        other.selectedSymbol == selectedSymbol &&
        other.label == label &&
        other.tooltip == tooltip;
  }

  @override
  int get hashCode => Object.hash(symbol, selectedSymbol, label, tooltip);
}

/// Renders a [CupertinoTabBar] as a real `UITabBar`.
///
/// iOS only. AppKit has no bottom tab bar: a Mac app puts the same navigation
/// in a toolbar or a sidebar, so there is no control to embed and
/// [CupertinoTabBar] keeps its Flutter-painted look on macOS. See
/// [CupertinoNativeBackend.supportedControls].
///
/// ## What this gets that painting cannot
///
/// `UITabBar` is the control iOS redesigns most often, and it is the one a user
/// recognises fastest. Embedding the real thing means the current selection
/// indicator, the real icon-to-label spacing, the system's own press and
/// selection animations, and — on iOS 26 — the floating bar and its glass
/// material, none of which exists as a Flutter painter.
///
/// Flutter keeps ownership of which tab is selected. The native bar reports a
/// tap and the Dart side decides, exactly as [CupertinoTabBar.onTap] promises:
/// the selection only moves once a rebuild pushes a new
/// [CupertinoTabBar.currentIndex] back down. That is what lets a
/// [CupertinoTabScaffold] keep driving the tabs.
class NativeCupertinoTabBar extends StatefulWidget {
  /// Creates the native backing for a [CupertinoTabBar].
  const NativeCupertinoTabBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    required this.height,
    required this.iconSize,
    required this.activeColor,
    required this.inactiveColor,
    required this.backgroundColor,
    required this.translucent,
  });

  /// The tabs, in order.
  final List<NativeTabBarItem> items;

  /// Which tab is selected.
  final int currentIndex;

  /// Called with the index of the tab the user tapped.
  final ValueChanged<int>? onTap;

  /// The box the bar must occupy, safe-area padding included.
  final double height;

  /// The point size to draw the tab symbols at.
  final double iconSize;

  /// The selected tab's colour. Maps to `UITabBar.tintColor`.
  final Color activeColor;

  /// The unselected tabs' colour. Maps to
  /// `UITabBar.unselectedItemTintColor`.
  final Color inactiveColor;

  /// The bar's background colour.
  final Color backgroundColor;

  /// Whether the bar should blur what is behind it.
  ///
  /// True when upstream would have run a [BackdropFilter], which is when the
  /// background colour is not fully opaque. The native bar uses the system
  /// material instead of a blur with a colour over it, which is how a UIKit app
  /// gets the bar's translucency.
  final bool translucent;

  /// What [items] reduce to for a native tab bar, or null if any of them does
  /// not reduce to a symbol.
  ///
  /// A `UITabBarItem` holds an image and a title. An item whose icon is a
  /// [CupertinoIcon], or an [Icon] whose glyph has an SF Symbol, has a native
  /// form; an icon built from anything else — a [Stack] with a badge, an
  /// [Image], a custom painter — does not, and the whole bar keeps upstream's
  /// implementation rather than losing that icon.
  ///
  /// An empty list describes as an empty list of items rather than as no
  /// native form, which is unreachable: `CupertinoTabBar` asserts
  /// `items.length > 0`. Said here because the sibling describers disagree
  /// about the empty case — [NativeMenuDescriber.describe] and
  /// [NativeCupertinoPicker.describeTitles] both refuse it — and the next
  /// reader should know this one is not an oversight that survived. See #68.
  ///
  /// ## Why this one reads through no wrappers
  ///
  /// #66 gave the five label describers one wrapper set, [NativeLabel], and
  /// its table left this function out. It is a sixth describer asking the same
  /// question, and it keeps a narrower answer — none — on purpose, which
  /// [NativeLabel] asks a narrower describer to say.
  ///
  /// The others are safe to read through because the native control re-supplies
  /// what the wrapper asked for, or because this package measures the caller's
  /// own subtree and so keeps it. Neither holds here: the native bar is given
  /// `iconSize`, resolved from the theme above and never from the icon's own
  /// box, so a `SizedBox(width: 40, height: 40, child: Icon(...))` around a tab
  /// icon is a size upstream's painter honours and `UITabBarItem` cannot be
  /// told. Reading through it would be the silent drop the fallback machinery
  /// exists to prevent, so a decorated tab icon keeps the painter instead.
  static List<NativeTabBarItem>? describe(List<BottomNavigationBarItem> items) {
    final List<NativeTabBarItem> described = <NativeTabBarItem>[];
    for (final BottomNavigationBarItem item in items) {
      final String? symbol = NativeCodec.symbolOf(item.icon);
      if (symbol == null) {
        return null;
      }
      // `identical` and not `==`, and the difference is worth knowing.
      // BottomNavigationBarItem's own default makes activeIcon *the same
      // object* as icon, which identity sees in every build mode. A caller
      // who writes the same icon out twice is a different matter: under
      // `--track-widget-creation` -- debug builds and `flutter test` -- two
      // identical `const Icon(...)` expressions are two constants and the
      // symbol is sent twice, while in release they are one constant and it
      // is sent once. Both payloads draw the same bar, so this is a
      // difference in what crosses the wire and not in what appears.
      //
      // activeIcon defaults to icon, so an unset one describes as null rather
      // than repeating the same symbol.
      final String? selected = identical(item.activeIcon, item.icon)
          ? null
          : NativeCodec.symbolOf(item.activeIcon);
      if (selected == null && !identical(item.activeIcon, item.icon)) {
        return null;
      }
      described.add(
        NativeTabBarItem(
          symbol: symbol,
          selectedSymbol: selected,
          label: item.label,
          tooltip: item.tooltip,
        ),
      );
    }
    return described;
  }

  /// Why this configuration cannot be rendered by a system tab bar, or null if
  /// it can.
  ///
  /// There used to be a `border` parameter here as well, `required` and read
  /// by nothing, so a custom border passed with `borderIsDefault: true` came
  /// back expressible and the border was then lost (#64). It is gone rather
  /// than made the decision, which is the other way round from
  /// [NativeCupertinoDatePicker.datePickerFallbackReason]'s `mode`: the value
  /// [borderIsDefault] compares against is `_kDefaultTabBarBorder`, private to
  /// `bottom_tab_bar.dart`, and a copy of it here would be a second constant
  /// to keep in step with upstream's default. So the flag stays, and it is now
  /// the only thing the caller passes about the border.
  ///
  /// The border reason below is a fixed sentence that names nothing from the
  /// caller's tree, where [NativeCupertinoSegmentedControl.fallbackReason]
  /// answers the same kind of question by naming the first offending child's
  /// `runtimeType`. Two styles, deliberately, and neither string can be
  /// treated like the other — see that function for the rest of it.
  static String? fallbackReason({
    required List<BottomNavigationBarItem> items,
    required bool borderIsDefault,
  }) {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'a tab icon is not an icon with an SF Symbol': describe(items) == null,
      // UITabBar draws its own hairline separator and offers no way to replace
      // it, so a caller who asked for a particular border gets the painter.
      'border is not the default': !borderIsDefault,
    });
  }

  @override
  State<NativeCupertinoTabBar> createState() => _NativeCupertinoTabBarState();
}

/// Holds the bar's end of the typed channels.
///
/// The generated [TabBarEvents] receiver is registered once, when the platform
/// view is created, so it has to be something that outlives a rebuild: a
/// [State] does, and reads the current [CupertinoTabBar.onTap] off `widget`
/// when a tap arrives.
class _NativeCupertinoTabBarState extends State<NativeCupertinoTabBar>
    implements TabBarEvents {
  NativePropertyPush<TabBarProperties> _bind(String suffix) {
    TabBarEvents.setUp(this, messageChannelSuffix: suffix);
    return TabBarApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    TabBarEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onTap(int index) {
    // The native bar reports the tap and leaves the selection alone;
    // CupertinoTabBar's contract is that onTap's listener decides, and the
    // rebuild pushes the authoritative index back down.
    widget.onTap?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    final TabBarProperties properties = TabBarProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      items: widget.items
          .map((NativeTabBarItem item) => item.toWire())
          .toList(growable: false),
      currentIndex: widget.currentIndex,
      iconSize: widget.iconSize,
      enabled: widget.onTap != null,
      activeColor: NativeCodec.encodeColor(widget.activeColor, context),
      inactiveColor: NativeCodec.encodeColor(widget.inactiveColor, context),
      backgroundColor: NativeCodec.encodeColor(widget.backgroundColor, context),
      translucent: widget.translucent,
    );

    return SizedBox(
      height: widget.height,
      child: NativeControlView<TabBarProperties>(
        control: CupertinoNativeControl.tabBar,
        properties: properties,
        bind: _bind,
        unbind: _unbind,
      ),
    );
  }
}
