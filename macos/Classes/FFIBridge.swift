import AppKit

// Implements the same C ABI as ios/Classes/FFIBridge.swift (see
// ios/Classes/include/cupertino_ui_alt/cupertino_ui_alt.h) for dart:ffi.

@_cdecl("cupertino_ui_alt_is_dark_mode")
public func cupertino_ui_alt_is_dark_mode() -> Int32 {
  let appearance = NSApp.effectiveAppearance
  return appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? 1 : 0
}

@_cdecl("cupertino_ui_alt_system_tint_color")
public func cupertino_ui_alt_system_tint_color() -> UInt32 {
  let color = NSColor.controlAccentColor.usingColorSpace(.deviceRGB) ?? NSColor.systemBlue
  let ri = UInt32(color.redComponent * 255) & 0xFF
  let gi = UInt32(color.greenComponent * 255) & 0xFF
  let bi = UInt32(color.blueComponent * 255) & 0xFF
  let ai = UInt32(color.alphaComponent * 255) & 0xFF
  return (ai << 24) | (ri << 16) | (gi << 8) | bi
}

@_cdecl("cupertino_ui_alt_text_scale_factor")
public func cupertino_ui_alt_text_scale_factor() -> Double {
  // AppKit has no Dynamic-Type equivalent to scale against; fixed at 1.0.
  return 1.0
}

@_cdecl("cupertino_ui_alt_trigger_haptic")
public func cupertino_ui_alt_trigger_haptic(_ style: Int32) {
  // Only Force Touch trackpads actually feed back; a no-op elsewhere.
  NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
}
