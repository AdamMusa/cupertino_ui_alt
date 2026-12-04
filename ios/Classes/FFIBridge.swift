import UIKit

// Implements the C ABI declared in
// Classes/include/cupertino_ui_alt/cupertino_ui_alt.h for dart:ffi.

@_cdecl("cupertino_ui_alt_is_dark_mode")
public func cupertino_ui_alt_is_dark_mode() -> Int32 {
  return UIScreen.main.traitCollection.userInterfaceStyle == .dark ? 1 : 0
}

@_cdecl("cupertino_ui_alt_system_tint_color")
public func cupertino_ui_alt_system_tint_color() -> UInt32 {
  let color = UIColor.systemBlue.resolvedColor(with: UIScreen.main.traitCollection)
  var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
  color.getRed(&r, green: &g, blue: &b, alpha: &a)
  let ri = UInt32(r * 255) & 0xFF
  let gi = UInt32(g * 255) & 0xFF
  let bi = UInt32(b * 255) & 0xFF
  let ai = UInt32(a * 255) & 0xFF
  return (ai << 24) | (ri << 16) | (gi << 8) | bi
}

@_cdecl("cupertino_ui_alt_text_scale_factor")
public func cupertino_ui_alt_text_scale_factor() -> Double {
  let font = UIFont.preferredFont(forTextStyle: .body)
  return Double(font.pointSize / 17.0)
}

@_cdecl("cupertino_ui_alt_trigger_haptic")
public func cupertino_ui_alt_trigger_haptic(_ style: Int32) {
  switch style {
  case 0:
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
  case 1:
    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
  case 2:
    UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
  case 3:
    UISelectionFeedbackGenerator().selectionChanged()
  default:
    break
  }
}
