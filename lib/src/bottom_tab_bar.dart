// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'tab_scaffold.dart';
/// @docImport 'tab_view.dart';
library;

import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'colors.dart';
import 'localizations.dart';
// cupertino_ui_alt: the native backend. Upstream has no lib/src/native/.
import 'native/backends/native_material.dart';
import 'native/backends/native_tab_bar.dart';
import 'native/native_backend.dart';
import 'native/native_control.dart';
import 'theme.dart';

// Standard iOS 10 tab bar height.
//
// cupertino_ui_alt: upstream declares 50.0 here. The value now lives in
// native/backends/native_tab_bar.dart, because CupertinoTabScaffold has to
// compare a caller's `height` against it too and could not reach a constant
// private to this file. Aliased rather than moved outright so that upstream's
// constructor default still reads `_kTabBarHeight` and the public API surface
// is unchanged.
//
// It is still the height of the painted bar, and still the right answer
// wherever there is no UITabBar to embed. What a real one wants is measured at
// runtime, because it depends on the iOS version, the device idiom and the
// bottom safe-area inset in ways no constant can carry. See
// NativeCupertinoTabBar.boxHeight and #82.
const double _kTabBarHeight = kUpstreamTabBarHeight;

const Color _kDefaultTabBarInactiveColor = CupertinoColors.inactiveGray;

// cupertino_ui_alt: hoisted out of the constructor's default so the native
// path can tell whether the caller replaced it. UITabBar draws its own
// hairline and offers no way to change it, so a caller who asked for a
// particular border keeps the Flutter-painted bar.
//
// The Border itself, and the colour it used to be built from here, moved
// alongside _kTabBarHeight and for the same reason.
const Border _kDefaultTabBarBorder = kUpstreamTabBarBorder;

/// An iOS-styled bottom navigation tab bar.
///
/// Displays multiple tabs using [BottomNavigationBarItem] with one tab being
/// active, the first tab by default.
///
/// This [StatelessWidget] doesn't store the active tab itself. You must
/// listen to the [onTap] callbacks and call `setState` with a new [currentIndex]
/// for the new selection to reflect. This can also be done automatically
/// by wrapping this with a [CupertinoTabScaffold].
///
/// Tab changes typically trigger a switch between [Navigator]s, each with its
/// own navigation stack, per standard iOS design. This can be done by using
/// [CupertinoTabView]s inside each tab builder in [CupertinoTabScaffold].
///
/// If the given [backgroundColor]'s opacity is not 1.0 (which is the case by
/// default), it will produce a blurring effect to the content behind it.
///
/// When used as [CupertinoTabScaffold.tabBar], by default [CupertinoTabBar]
/// disables text scaling to match the native iOS behavior. To override
/// this behavior, wrap each of the `navigationBar`'s components inside a
/// [MediaQuery] with the desired [TextScaler].
///
/// <callout-box>
///
/// This example shows a [CupertinoTabBar] placed in a [CupertinoTabScaffold].
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro cupertino_ui.dartpad_guide}
///
/// {@example /example/lib/bottom_tab_bar/cupertino_tab_bar.0.dart#body}
///
/// </callout-box>
///
/// See also:
///
///  * [CupertinoTabScaffold], which hosts the [CupertinoTabBar] at the bottom.
///  * [BottomNavigationBarItem], an item in a [CupertinoTabBar].
///  * <https://developer.apple.com/design/human-interface-guidelines/ios/bars/tab-bars/>
class CupertinoTabBar extends StatelessWidget implements PreferredSizeWidget {
  /// Creates a tab bar in the iOS style.
  const CupertinoTabBar({
    super.key,
    required this.items,
    this.onTap,
    this.currentIndex = 0,
    this.backgroundColor,
    this.activeColor,
    this.inactiveColor = _kDefaultTabBarInactiveColor,
    this.iconSize = 30.0,
    this.height = _kTabBarHeight,
    this.border = _kDefaultTabBarBorder,
  }) : assert(items.length > 0, 'CupertinoTabBar requires at least one tab.'),
       assert(0 <= currentIndex && currentIndex < items.length),
       assert(height >= 0.0);

  /// The interactive items laid out within the bottom navigation bar.
  final List<BottomNavigationBarItem> items;

  /// The callback that is called when a item is tapped.
  ///
  /// The widget creating the bottom navigation bar needs to keep track of the
  /// current index and call `setState` to rebuild it with the newly provided
  /// index.
  final ValueChanged<int>? onTap;

  /// The index into [items] of the current active item.
  ///
  /// Must be between 0 and the number of tabs minus 1, inclusive.
  final int currentIndex;

  /// The background color of the tab bar. If it contains transparency, the
  /// tab bar will automatically produce a blurring effect to the content
  /// behind it.
  ///
  /// Defaults to [CupertinoTheme]'s `barBackgroundColor` when null.
  final Color? backgroundColor;

  /// The foreground color of the icon and title for the [BottomNavigationBarItem]
  /// of the selected tab.
  ///
  /// Defaults to [CupertinoTheme]'s `primaryColor` if null.
  final Color? activeColor;

  /// The foreground color of the icon and title for the [BottomNavigationBarItem]s
  /// in the unselected state.
  ///
  /// Defaults to a [CupertinoDynamicColor] that matches the disabled foreground
  /// color of the native `UITabBar` component.
  final Color inactiveColor;

  /// The size of all of the [BottomNavigationBarItem] icons.
  ///
  /// This value is used to configure the [IconTheme] for the navigation bar.
  /// When a [BottomNavigationBarItem.icon] widget is not an [Icon] the widget
  /// should configure itself to match the icon theme's size and color.
  final double iconSize;

  /// The height of the [CupertinoTabBar].
  ///
  /// Defaults to 50.
  final double height;

  /// The border of the [CupertinoTabBar].
  ///
  /// The default value is a one physical pixel top border with grey color.
  final Border? border;

  @override
  Size get preferredSize => Size.fromHeight(height);

  /// Indicates whether the tab bar is fully opaque or can have contents behind
  /// it show through it.
  bool opaque(BuildContext context) {
    final Color backgroundColor =
        this.backgroundColor ?? CupertinoTheme.of(context).barBackgroundColor;
    return CupertinoDynamicColor.resolve(backgroundColor, context).alpha == 0xFF;
  }

  @override
  Widget build(BuildContext context) {
    assert(debugCheckHasMediaQuery(context));
    final double bottomPadding = MediaQuery.viewPaddingOf(context).bottom;

    final Color backgroundColor = CupertinoDynamicColor.resolve(
      this.backgroundColor ?? CupertinoTheme.of(context).barBackgroundColor,
      context,
    );

    BorderSide resolveBorderSide(BorderSide side) {
      return side == BorderSide.none
          ? side
          : side.copyWith(color: CupertinoDynamicColor.resolve(side.color, context));
    }

    // Return the border as is when it's a subclass.
    final Border? resolvedBorder = border == null || border.runtimeType != Border
        ? border
        : Border(
            top: resolveBorderSide(border!.top),
            left: resolveBorderSide(border!.left),
            bottom: resolveBorderSide(border!.bottom),
            right: resolveBorderSide(border!.right),
          );

    final Color inactive = CupertinoDynamicColor.resolve(inactiveColor, context);

    // cupertino_ui_alt: render a real UITabBar when every tab's icon has an SF
    // Symbol. The height, the colours and the selected index all come from the
    // values resolved above, so the native bar occupies exactly the box the
    // Flutter-painted one would have.
    if (CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.tabBar,
      fallback: NativeCupertinoTabBar.fallbackReason(
        items: items,
        borderIsDefault: border == _kDefaultTabBarBorder,
      ),
    )) {
      return NativeCupertinoTabBar(
        items: NativeCupertinoTabBar.describe(items)!,
        currentIndex: currentIndex,
        onTap: onTap,
        // Not `height + bottomPadding`: that is the painted bar's box, and a
        // real UITabBar wants a different one. CupertinoTabScaffold asks the
        // same function so its content stops at the same line.
        height: NativeCupertinoTabBar.boxHeight(
          context: context,
          items: items,
          border: border,
          height: height,
          bottomInset: bottomPadding,
        ),
        iconSize: iconSize,
        activeColor: CupertinoDynamicColor.resolve(
          activeColor ?? CupertinoTheme.of(context).primaryColor,
          context,
        ),
        inactiveColor: inactive,
        backgroundColor: backgroundColor,
        translucent: !opaque(context),
      );
    }

    Widget result = DecoratedBox(
      decoration: BoxDecoration(border: resolvedBorder, color: backgroundColor),
      child: SizedBox(
        height: height + bottomPadding,
        child: IconTheme.merge(
          // Default with the inactive state.
          data: IconThemeData(color: inactive, size: iconSize),
          child: DefaultTextStyle(
            // Default with the inactive state.
            style: CupertinoTheme.of(context).textTheme.tabLabelTextStyle.copyWith(color: inactive),
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomPadding),
              child: Semantics(
                explicitChildNodes: true,
                child: Row(
                  // Align bottom since we want the labels to be aligned.
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: _buildTabItems(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (!opaque(context)) {
      // cupertino_ui_alt: the blur under a translucent bar comes from a real
      // UIVisualEffectView/NSVisualEffectView where there is one. Nothing above
      // it changes -- the Flutter subtree still paints its own translucent
      // colour -- so this swaps the implementation of the blur and not the
      // look of the bar. A BackdropFilter reads back the scene behind it on
      // every frame; a visual-effect view is composited by the window server.
      if (CupertinoNativeBackend.shouldRenderNatively(
        context,
        CupertinoNativeControl.barMaterial,
      )) {
        return NativeCupertinoBarMaterial(
          material: CupertinoNativeMaterial.ultraThin,
          child: result,
        );
      }
      // For non-opaque backgrounds, apply a blur effect.
      result = ClipRect(
        child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0), child: result),
      );
    }

    return result;
  }

  List<Widget> _buildTabItems(BuildContext context) {
    final result = <Widget>[];
    final CupertinoLocalizations localizations = CupertinoLocalizations.of(context);

    for (var index = 0; index < items.length; index += 1) {
      final active = index == currentIndex;
      result.add(
        _wrapActiveItem(
          context,
          Expanded(
            // Make tab items part of the EditableText tap region so that
            // switching tabs doesn't unfocus text fields.
            child: TextFieldTapRegion(
              child: Semantics(
                selected: active,
                hint: localizations.tabSemanticsLabel(tabIndex: index + 1, tabCount: items.length),
                child: MouseRegion(
                  cursor: kIsWeb ? SystemMouseCursors.click : MouseCursor.defer,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTap == null
                        ? null
                        : () {
                            onTap!(index);
                          },
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 4.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: _buildSingleTabItem(items[index], active),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          active: active,
        ),
      );
    }

    return result;
  }

  List<Widget> _buildSingleTabItem(BottomNavigationBarItem item, bool active) {
    return <Widget>[
      Expanded(child: Center(child: active ? item.activeIcon : item.icon)),
      if (item.label != null) Text(item.label!, semanticsLabel: item.semanticsLabel),
    ];
  }

  /// Change the active tab item's icon and title colors to active.
  Widget _wrapActiveItem(BuildContext context, Widget item, {required bool active}) {
    if (!active) {
      return item;
    }

    final Color activeColor = CupertinoDynamicColor.resolve(
      this.activeColor ?? CupertinoTheme.of(context).primaryColor,
      context,
    );
    return IconTheme.merge(
      data: IconThemeData(color: activeColor),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: activeColor),
        child: item,
      ),
    );
  }

  /// Create a clone of the current [CupertinoTabBar] but with provided
  /// parameters overridden.
  CupertinoTabBar copyWith({
    Key? key,
    List<BottomNavigationBarItem>? items,
    Color? backgroundColor,
    Color? activeColor,
    Color? inactiveColor,
    double? iconSize,
    double? height,
    Border? border,
    int? currentIndex,
    ValueChanged<int>? onTap,
  }) {
    return CupertinoTabBar(
      key: key ?? this.key,
      items: items ?? this.items,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      activeColor: activeColor ?? this.activeColor,
      inactiveColor: inactiveColor ?? this.inactiveColor,
      iconSize: iconSize ?? this.iconSize,
      height: height ?? this.height,
      border: border ?? this.border,
      currentIndex: currentIndex ?? this.currentIndex,
      onTap: onTap ?? this.onTap,
    );
  }
}
