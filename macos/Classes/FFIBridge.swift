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
