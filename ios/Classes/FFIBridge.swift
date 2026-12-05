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

/// The bars `cupertino_ui_alt_system_bar_height` can be asked about.
///
/// The raw values are the `CupertinoSystemBar` indices in
/// `lib/src/native/native_system.dart` and must stay in step with them.
private enum SystemBar: Int32 {
  case toolbar = 0
  case tabBar = 1
  case navigationBar = 2

  func makeView() -> UIView {
    switch self {
    case .toolbar: return UIToolbar()
    case .tabBar: return UITabBar()
    case .navigationBar: return UINavigationBar()
    }
  }
}

/// Measured heights, keyed by bar and by the Dynamic Type size they were
/// measured at.
///
/// Cached rather than recomputed because this is read from `build()`:
/// allocating a `UIToolbar` to ask it its height, on every build of every
/// toolbar in an app, is not a cost worth paying for a number that changes
/// about never.
///
/// The content size category is in the key even though **none of these three
/// bars was measured to track Dynamic Type**. Swept across iOS 17.4, 18.0,
/// 18.5, 26.0, 26.2, 26.5 and 27.0, on iPhone and iPad, detached and
/// installed-and-laid-out: with `traitOverrides.preferredContentSizeCategory`
/// at `.accessibilityExtraExtraExtraLarge` against `.small`, `UIToolbar` held
/// 48, `UITabBar` held 83 and `UINavigationBar` held 54, unchanged. #80 said
/// the opposite here, and said it without measuring it.
///
/// The key stays because it costs nothing and is the right shape if one of
/// them ever starts tracking the trait. `UISearchBar` is the measured
/// exception -- 64 to 144 on iOS 26 and later -- but it is not one of these
/// bars, and it only moves once it is in a window, which is #83.
private var measuredBarHeights: [Int32: [UIContentSizeCategory: Double]] = [:]

/// The height the system gives one of its standard bars, in points.
///
/// Asked of a real instance of the bar rather than hardcoded, because these
/// numbers are not constants: iOS 26 took the standard toolbar from 44 points
/// to 48 and the navigation bar from 44 to 54. A Dart side that pinned the
/// older number painted a 44-point box around a 48-point `UIToolbar`.
///
/// `intrinsicContentSize` is the right question to ask. It is what UIKit itself
/// uses to lay a bar out when nothing else constrains it, so it is the same
/// number a bar gets as a view controller's toolbar or as an
/// `inputAccessoryView` — both of which were measured to confirm it.
///
/// ## Why the answer is not cached until there is a key window
///
/// A bar created before UIKit's appearance machinery has a window to resolve
/// against reports the *legacy* metric: measured on iOS 27, a `UIToolbar` made
/// inside `scene(_:willConnectTo:)` says 44 and only says 48 from a later
/// runloop turn. Caching that first answer would pin the stale number for the
/// life of the process — the exact bug this function exists to remove, with an
/// extra layer. So a reading taken while there is no key window is returned but
/// not kept, and the next call measures again.
@_cdecl("cupertino_ui_alt_system_bar_height")
public func cupertinoUiAltSystemBarHeight(_ bar: Int32) -> Double {
  onMainThread(default: 0) {
    guard let kind = SystemBar(rawValue: bar) else { return 0 }

    let category = UITraitCollection.current.preferredContentSizeCategory
    if let cached = measuredBarHeights[bar]?[category] {
      return cached
    }

    let height = Double(kind.makeView().intrinsicContentSize.height)
    guard height > 0 else { return 0 }

    let hasKeyWindow = UIApplication.shared.connectedScenes
      .contains { ($0 as? UIWindowScene)?.keyWindow != nil }
    if hasKeyWindow {
      measuredBarHeights[bar, default: [:]][category] = height
    }
    return height
  }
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
