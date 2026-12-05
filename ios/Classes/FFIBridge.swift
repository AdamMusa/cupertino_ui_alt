// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

// The @_cdecl exports declared in
// include/cupertino_ui_alt/cupertino_ui_alt.h.
//
// Every one of these is read from Dart during build(), so all of them must be
// cheap and must not block. UIKit requires main-thread access for trait and
// accessibility queries; Flutter's build runs on the platform thread, which on
// iOS is the main thread, so these are called on it already. The
// `onMainThread` helper keeps that honest rather than assuming it: a read from
// another isolate's thread would otherwise be a main-thread-checker violation.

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
    UITraitCollection.current.userInterfaceStyle == .dark ? 1 : 0
  }
}

@_cdecl("cupertino_ui_alt_accent_color")
public func cupertinoUiAltAccentColor() -> Int32 {
  onMainThread(default: Int32(bitPattern: 0xFF00_7AFF)) {
    // iOS has no user-selectable accent colour the way macOS does; the key
    // window's tint is the closest equivalent, and it is what system controls
    // in this app actually use. Falls back to systemBlue, the UIKit default.
    let window = UIApplication.shared.connectedScenes
      .compactMap { ($0 as? UIWindowScene)?.keyWindow }
      .first
    let tint = window?.tintColor ?? UIColor.systemBlue
    return ColorCodec.argb(tint)
  }
}

@_cdecl("cupertino_ui_alt_text_scale_factor")
public func cupertinoUiAltTextScaleFactor() -> Double {
  onMainThread(default: 1.0) {
    // The ratio of the user's current body text size to the default, which is
    // what Dynamic Type scaling means. 17pt is the unscaled body size.
    let body = UIFont.preferredFont(forTextStyle: .body)
    return Double(body.pointSize / 17.0)
  }
}

@_cdecl("cupertino_ui_alt_is_reduce_motion_enabled")
public func cupertinoUiAltIsReduceMotionEnabled() -> Int32 {
  onMainThread(default: 0) { UIAccessibility.isReduceMotionEnabled ? 1 : 0 }
}

@_cdecl("cupertino_ui_alt_is_reduce_transparency_enabled")
public func cupertinoUiAltIsReduceTransparencyEnabled() -> Int32 {
  onMainThread(default: 0) { UIAccessibility.isReduceTransparencyEnabled ? 1 : 0 }
}

@_cdecl("cupertino_ui_alt_is_increase_contrast_enabled")
public func cupertinoUiAltIsIncreaseContrastEnabled() -> Int32 {
  onMainThread(default: 0) { UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0 }
}

@_cdecl("cupertino_ui_alt_trigger_haptic")
public func cupertinoUiAltTriggerHaptic(_ style: Int32) {
  // Generators must be created and fired on the main thread, and holding one
  // alive across calls is what keeps the Taptic Engine warm; recreating it per
  // call adds a noticeable delay to the first tap.
  DispatchQueue.main.async {
    HapticEngine.shared.play(style)
  }
}

private final class HapticEngine {
  static let shared = HapticEngine()

  private lazy var light = UIImpactFeedbackGenerator(style: .light)
  private lazy var medium = UIImpactFeedbackGenerator(style: .medium)
  private lazy var heavy = UIImpactFeedbackGenerator(style: .heavy)
  private lazy var selection = UISelectionFeedbackGenerator()
  private lazy var notification = UINotificationFeedbackGenerator()

  func play(_ style: Int32) {
    switch style {
    case 0: light.impactOccurred()
    case 1: medium.impactOccurred()
    case 2: heavy.impactOccurred()
    case 3: selection.selectionChanged()
    case 4: notification.notificationOccurred(.success)
    case 5: notification.notificationOccurred(.warning)
    case 6: notification.notificationOccurred(.error)
    default: break
    }
  }
}
