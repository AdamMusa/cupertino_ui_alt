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

  /// Plays [style] synchronously, with no channel round trip.
  ///
  /// A no-op when the bridge is unavailable, and on macOS, which has no Taptic
  /// Engine outside the trackpad.
  static void triggerHaptic(CupertinoHapticStyle style) {
    NativeBindings.triggerHaptic(style.index);
  }
}
