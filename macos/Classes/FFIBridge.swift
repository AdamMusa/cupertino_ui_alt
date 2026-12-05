// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

// The @_cdecl exports declared in
// ../../ios/Classes/include/cupertino_ui_alt/cupertino_ui_alt.h. The header
// lives under ios/ and is shared: the C ABI is identical on both platforms, and
// only the implementation differs.

private func onMainThread<T>(default fallback: T, _ body: () -> T) -> T {
  if Thread.isMainThread {
    return body()
  }
  var result = fallback
  DispatchQueue.main.sync { result = body() }
  return result
}

/// The running OS version, packed as `major * 10000 + minor * 100 + patch`.
///
/// `ProcessInfo` reports the version of the system the process is running on,
/// not the SDK it was built against, which is the distinction that matters:
/// a binary compiled with the iOS 26 SDK still has to decide at runtime
/// whether the device it woke up on has `UIPasteControl`.
///
/// Packed rather than returned through a struct because the whole point of
/// this bridge is that a Dart caller can read it inside `build()` without
/// allocating. 17.4.1 is 170401; the ceiling is comfortably past any version
/// Apple will ship.
@_cdecl("cupertino_ui_alt_os_version")
public func cupertinoUiAltOSVersion() -> Int32 {
  let version = ProcessInfo.processInfo.operatingSystemVersion
  let packed =
    version.majorVersion * 10000 + version.minorVersion * 100 + version.patchVersion
  return Int32(clamping: packed)
}

@_cdecl("cupertino_ui_alt_is_dark_mode")
public func cupertinoUiAltIsDarkMode() -> Int32 {
  onMainThread(default: 0) {
    let name = NSApp?.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua])
    return name == .darkAqua ? 1 : 0
  }
}

@_cdecl("cupertino_ui_alt_accent_color")
public func cupertinoUiAltAccentColor() -> Int32 {
  onMainThread(default: Int32(bitPattern: 0xFF00_7AFF)) {
    // controlAccentColor is the General > "Accent colour" setting. Flutter has
    // no API that reports it, which is the whole reason this symbol exists.
    ColorCodec.argb(NSColor.controlAccentColor)
  }
}

@_cdecl("cupertino_ui_alt_text_scale_factor")
public func cupertinoUiAltTextScaleFactor() -> Double {
  // macOS has no Dynamic Type. Display scaling is handled by the window
  // server, not by a text-size preference an app can read, so there is nothing
  // to report but 1.0.
  1.0
}

@_cdecl("cupertino_ui_alt_is_reduce_motion_enabled")
public func cupertinoUiAltIsReduceMotionEnabled() -> Int32 {
  onMainThread(default: 0) {
    NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 1 : 0
  }
}

@_cdecl("cupertino_ui_alt_is_reduce_transparency_enabled")
public func cupertinoUiAltIsReduceTransparencyEnabled() -> Int32 {
  onMainThread(default: 0) {
    NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? 1 : 0
  }
}

@_cdecl("cupertino_ui_alt_is_increase_contrast_enabled")
public func cupertinoUiAltIsIncreaseContrastEnabled() -> Int32 {
  onMainThread(default: 0) {
    NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? 1 : 0
  }
}

/// Always 0: AppKit has no counterpart to any of the bars this asks about.
///
/// A Mac's chrome is an `NSToolbar` owned by the window, whose height is the
/// window's business and not a view's to ask for, and there is no tab bar or
/// navigation bar at all. The Dart side reads 0 as "this platform has no such
/// bar" and keeps its own Cupertino metric, which is the right answer on a Mac:
/// the bars it draws there are Flutter's, with no system control behind them to
/// match.
@_cdecl("cupertino_ui_alt_system_bar_height")
public func cupertinoUiAltSystemBarHeight(_ bar: Int32) -> Double {
  return 0
}

/// Always 0, for the same reason: AppKit has no bottom tab bar.
///
/// A Mac app puts that navigation in a toolbar or a sidebar, so there is no
/// `NSTabBar` to measure and `CupertinoTabBar` keeps its Flutter-painted look
/// on macOS. The Dart side reads 0 as "ask the painted bar instead", which
/// there means upstream's `height` plus the bottom inset.
@_cdecl("cupertino_ui_alt_tab_bar_height")
public func cupertinoUiAltTabBarHeight(_ bottomInset: Double) -> Double {
  return 0
}

@_cdecl("cupertino_ui_alt_trigger_haptic")
public func cupertinoUiAltTriggerHaptic(_ style: Int32) {
  // macOS has no Taptic Engine outside Force Touch trackpads, and
  // NSHapticFeedbackManager only produces feedback during an active trackpad
  // interaction. Alignment feedback is the one pattern it offers; anything else
  // would be silently ignored, so only the impact styles map to it.
  guard style <= 2 else { return }
  DispatchQueue.main.async {
    NSHapticFeedbackManager.defaultPerformer.perform(
      .alignment,
      performanceTime: .now
    )
  }
}
