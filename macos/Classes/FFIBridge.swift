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

/// The content insets an `NSBox` gives whatever it contains, cached by the
/// box's type and title position.
///
/// Keyed on `type * 16 + titlePosition`, which the two indices fit in with
/// room to spare, and cached because this is read from `build()`.
private var measuredBoxInsets: [Int32: NSEdgeInsets] = [:]

/// One edge of that inset, in points, in Flutter's edge order.
///
/// ## Why this is asked rather than written down
///
/// Measured on macOS 27, for a box 200 by 120 with a 10 by 10 content view:
///
/// | type | title position | L | T | R | B |
/// |---|---|---|---|---|---|
/// | primary | noTitle | 5 | 5 | 5 | 5 |
/// | primary | aboveTop, atTop | 5 | 17 | 5 | 5 |
/// | primary | belowTop | 5 | 10 | 5 | 5 |
/// | primary | aboveBottom | 5 | 5 | 5 | 10 |
/// | primary | atBottom, belowBottom | 5 | 5 | 5 | 17 |
/// | custom | all seven | 6 | 6 | 6 | 6 |
///
/// Nine answers, and a tenth if AppKit changes one. A primary box moves its
/// top inset from 5 to 17 to make room for the title; a custom box is a flat 6
/// -- `contentViewMargins` plus its 1-point border -- and makes no room for a
/// title at all, so a titled custom box draws over its own content. That is
/// AppKit's behaviour and this function reports it rather than correcting it.
///
/// ## Why a detached box is enough here
///
/// Unlike `cupertino_ui_alt_tab_bar_height`, which has to measure inside a
/// real window because `additionalSafeAreaInsets` does not propagate outside
/// one, this reading needs no window: measured, a plain `NSBox` with
/// `layoutSubtreeIfNeeded()` reports the same insets detached as installed,
/// and the same ones at every box size from 60 by 40 to 900 by 700. It is also
/// independent of the title string -- empty, one character and 65 all give the
/// same band.
///
/// The one thing that does move it is `titleFont`: 9 points gives a top inset
/// of 14 where 11 gives 17 and 36 gives 46. `CupertinoBox` exposes neither
/// `titleFont` nor `contentViewMargins` for exactly that reason, so the
/// default font is the only one this ever has to measure.
///
/// A separator takes no content -- measured, it installs a content view and
/// then never lays it out -- so it has no inset to report and answers 0.
@_cdecl("cupertino_ui_alt_box_content_inset")
public func cupertinoUiAltBoxContentInset(
  _ boxType: Int32, _ titlePosition: Int32, _ edge: Int32
) -> Double {
  onMainThread(default: 0) {
    guard let type = BoxTypeCodec.boxType(boxType) else { return 0 }
    guard (0...6).contains(titlePosition), (0...3).contains(edge) else { return 0 }
    // A separator is a rule, not a container.
    if type == .separator { return 0 }

    let key = boxType * 16 + titlePosition
    let insets: NSEdgeInsets
    if let cached = measuredBoxInsets[key] {
      insets = cached
    } else {
      let width: CGFloat = 200
      let height: CGFloat = 120
      let box = NSBox(frame: NSRect(x: 0, y: 0, width: width, height: height))
      box.boxType = type
      // Any title does; the band does not depend on the string.
      box.title = "M"
      box.titlePosition = BoxTypeCodec.titlePosition(titlePosition)
      let content = NSView(frame: NSRect(x: 0, y: 0, width: 10, height: 10))
      box.contentView = content
      box.layoutSubtreeIfNeeded()
      let frame = content.frame
      // AppKit's origin is bottom-left, so the content's y is its bottom inset
      // and Flutter's `top` is what is left above it.
      insets = NSEdgeInsets(
        top: height - frame.origin.y - frame.height,
        left: frame.origin.x,
        bottom: frame.origin.y,
        right: width - frame.origin.x - frame.width)
      guard insets.top >= 0, insets.left >= 0, insets.bottom >= 0, insets.right >= 0 else {
        return 0
      }
      measuredBoxInsets[key] = insets
    }

    switch edge {
    case 0: return Double(insets.left)
    case 1: return Double(insets.top)
    case 2: return Double(insets.right)
    default: return Double(insets.bottom)
    }
  }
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
