// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:ui' show Color;

import 'ffi/native_bindings.dart';

/// Haptic patterns the native bridge can play.
///
/// These map onto `UIImpactFeedbackGenerator` styles plus
/// `UISelectionFeedbackGenerator`, which is what iOS controls themselves use.
enum CupertinoHapticStyle {
  /// A light impact, as a switch toggling.
  light,

  /// A medium impact.
  medium,

  /// A heavy impact.
  heavy,

  /// The soft, rapid tick a picker wheel makes as it passes a value.
  selection,

  /// The success/warning/error notification pattern.
  success,

  /// The warning notification pattern.
  warning,

  /// The error notification pattern.
  error,
}

/// A standard system bar whose height can be asked of the system.
///
/// The order is the `bar` index the FFI bridge takes and must not be
/// rearranged.
enum CupertinoSystemBar {
  /// `UIToolbar` at its standard height.
  ///
  /// 44 points through iOS 18 and 48 from iOS 26, which is why
  /// [CupertinoNativeSystem.systemBarHeight] exists at all.
  toolbar,

  /// `UITabBar` at its standard height, as the bar reports it.
  ///
  /// Read this one with care, because what it includes changed. Through iOS 18
  /// it reported 49 on iPhone and 50 on iPad, and a `UITabBarController` added
  /// the bottom safe-area inset on iPhone but not on iPad. From iOS 26 it is a
  /// flat 83 on iPhone and 64 on iPad, and it does **not** track the inset:
  /// measured with the bar in a controller whose view stops short of the
  /// window bottom, so `safeAreaInsets.bottom` is 0, it still reports 83.
  ///
  /// So this is not a bar height to add an inset to on iOS 26 and later, and
  /// it is on iPhone before that. Do not try to reconstruct that rule from
  /// this number: ask [CupertinoNativeSystem.tabBarHeight] instead, which
  /// measures the installed bar and so gets the rule from UIKit. This entry
  /// stays because the detached reading is still the right answer to the
  /// question it asks — what a `UITabBar` makes of itself with nothing around
  /// it — and because removing it would break callers.
  tabBar,

  /// `UINavigationBar` at its standard height, with no large title.
  ///
  /// 44 points through iOS 18 and 54 from iOS 26, on both idioms; a large
  /// title takes the installed bar to 96 and 106 respectively. This package
  /// paints its own navigation bar rather than embedding `UINavigationBar`, so
  /// nothing here lays out against this one. It is exposed because an app that
  /// puts its own chrome beside a system bar needs the real number.
  ///
  /// One trap, if you ever measure this yourself: on iOS 26 and later a bare
  /// `UINavigationBar` reports 54 while plain and **44 once `items` is
  /// assigned**, so the legacy number can still be coaxed out of iOS 27 by
  /// configuring the bar before reading it. This asks a plain one.
  navigationBar,
}

/// Synchronous reads of system appearance and accessibility traits, straight
/// from UIKit/AppKit.
///
/// This is an addition to the upstream API surface, not a mirror of anything in
/// `package:cupertino_ui`. Everything here is either unavailable through
/// Flutter ([accentColor], [isIncreaseContrastEnabled]) or is the *system*
/// value rather than the app's overridden one.
///
/// Every member degrades to null or a no-op when the native side is not linked
/// in, so code that reads these works unchanged in tests and on other
/// platforms. Use Flutter's `MediaQuery` for ordinary theming; reach for this
/// when you specifically need what the OS thinks.
abstract final class CupertinoNativeSystem {
  /// Whether the synchronous native bridge is usable in this process.
  ///
  /// False on web, on non-Apple platforms, under `flutter test`, and if the
  /// plugin's native side was not linked into the host binary.
  static bool get isAvailable => NativeBindings.isAvailable;

  /// Whether the system — not the app's [CupertinoThemeData] — is in dark mode.
  static bool? get isSystemDarkMode => NativeBindings.isSystemDarkMode;

  /// The user's system accent colour.
  ///
  /// On macOS this is the General > "Accent colour" setting; on iOS it is the
  /// key window's tint. Flutter exposes no equivalent, so a native-looking app
  /// that wants to honour the user's accent choice has to ask the OS.
  ///
  /// Null when the bridge is unavailable.
  static Color? get accentColor {
    final int? value = NativeBindings.accentColorValue;
    return value == null ? null : Color(value);
  }

  /// The system's preferred text scale.
  ///
  /// Reflects Dynamic Type on iOS. macOS has no Dynamic Type equivalent and
  /// reports `1.0`.
  static double? get textScaleFactor => NativeBindings.textScaleFactor;

  /// Whether "Reduce Motion" is on.
  static bool? get isReduceMotionEnabled => NativeBindings.isReduceMotionEnabled;

  /// Whether "Reduce Transparency" is on.
  static bool? get isReduceTransparencyEnabled => NativeBindings.isReduceTransparencyEnabled;

  /// Whether "Increase Contrast" is on.
  ///
  /// This is the trait [CupertinoDynamicColor]'s high-contrast variants are
  /// defined against, and Flutter has no API that reports it.
  static bool? get isIncreaseContrastEnabled => NativeBindings.isIncreaseContrastEnabled;

  /// The height UIKit gives [bar], in points, read from the bar itself.
  ///
  /// Null when the bridge is unavailable, and null on macOS: AppKit's window
  /// chrome is `NSToolbar` and a titlebar accessory, neither of which has a
  /// height a view can ask for the way a `UIToolbar` does, and neither of
  /// which this package embeds.
  ///
  /// Worth asking rather than hardcoding. These numbers move: iOS 26 took the
  /// standard toolbar from 44 points to 48 and the navigation bar from 44 to
  /// 54. A package that pins one of them paints a box of the wrong size around
  /// a real system control, which is the bug this was added to fix.
  ///
  /// Cheap to call: the native side measures a bar once per Dynamic Type size
  /// and keeps the answer. None of these three was measured to move with
  /// Dynamic Type — `UIToolbar` held 48, `UITabBar` 83 and `UINavigationBar`
  /// 54 from `.small` to `.accessibilityExtraExtraExtraLarge`, across iOS 17.4
  /// to 27.0 on both idioms. `UISearchBar` does move, which is why it is not
  /// here; see the note in the bridge.
  static double? systemBarHeight(CupertinoSystemBar bar) =>
      NativeBindings.systemBarHeight(bar.index);

  /// The height a real `UITabBar` occupies when it sits in a bottom safe-area
  /// inset of [bottomInset], in points, inset included.
  ///
  /// This is the whole box, not a height to add the inset to. Null when the
  /// bridge is unavailable, null on macOS, which has no bottom tab bar, and
  /// null before the app has a window — ask again on a later frame, or fall
  /// back to [CupertinoTabBar.height] plus the inset, which is what
  /// [CupertinoTabBar] itself does.
  ///
  /// ## Why this is not [systemBarHeight] with a [CupertinoSystemBar.tabBar]
  ///
  /// Because what UIKit does with the inset is three different rules, and a
  /// detached bar reveals none of them. Measured on iOS 18.0 and 27.0 on both
  /// idioms: iPhone through iOS 18 adds the inset to a base of 49; iPhone from
  /// iOS 26 adds it to the same 49 but will not go below an inset of 34, which
  /// is where the familiar flat 83 comes from and why an inset of 44 still
  /// takes it to 93; and iPad ignores the inset altogether, at 50 before iOS
  /// 26 and 64 after.
  ///
  /// Reproducing that here would be three version checks and an idiom check
  /// that are right until the next release. So the native side measures a real
  /// `UITabBarController` in the app's own key window — where
  /// `additionalSafeAreaInsets` actually propagates, which it does not outside
  /// a window — and UIKit applies its own rule. See #82.
  ///
  /// The measurement costs 2 to 12 ms and is cached per inset, so a repeat
  /// call is free. It never shows anything on screen and leaves the app's view
  /// hierarchy as it found it.
  static double? tabBarHeight({required double bottomInset}) =>
      NativeBindings.tabBarHeight(bottomInset);

  /// Plays [style] synchronously, with no channel round trip.
  ///
  /// A no-op when the bridge is unavailable, and on macOS, which has no Taptic
  /// Engine outside the trackpad.
  static void triggerHaptic(CupertinoHapticStyle style) {
    NativeBindings.triggerHaptic(style.index);
  }
}
