// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Decodes the values `NativeCodec` on the Dart side encodes.
///
/// The Dart side resolves `CupertinoDynamicColor`s against the widget's context
/// before sending them, so what arrives here is always a concrete ARGB value.
enum ColorCodec {
  /// Reconstructs an `NSColor` from a 32-bit ARGB integer.
  static func color(_ value: Any?) -> NSColor? {
    guard let argb = value as? NSNumber else { return nil }
    let bits = argb.uint32Value
    return NSColor(
      srgbRed: CGFloat((bits >> 16) & 0xFF) / 255.0,
      green: CGFloat((bits >> 8) & 0xFF) / 255.0,
      blue: CGFloat(bits & 0xFF) / 255.0,
      alpha: CGFloat((bits >> 24) & 0xFF) / 255.0
    )
  }

  /// Encodes an `NSColor` as a 32-bit ARGB integer, for the FFI accent-colour
  /// query.
  static func argb(_ color: NSColor) -> Int32 {
    // Catalog colours (controlAccentColor among them) have no RGB components
    // until converted, and the conversion can fail, so fall back to a
    // recognisable blue rather than trapping.
    guard let rgb = color.usingColorSpace(.sRGB) else {
      return Int32(bitPattern: 0xFF00_7AFF)
    }
    func channel(_ value: CGFloat) -> UInt32 {
      UInt32((value * 255.0).rounded().clamped(to: 0...255))
    }
    let bits =
      (channel(rgb.alphaComponent) << 24) | (channel(rgb.redComponent) << 16)
      | (channel(rgb.greenComponent) << 8) | channel(rgb.blueComponent)
    return Int32(bitPattern: bits)
  }
}

extension CGFloat {
  fileprivate func clamped(to range: ClosedRange<CGFloat>) -> CGFloat {
    Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
  }
}

/// Decodes the `brightness` property into the AppKit appearance.
enum BrightnessCodec {
  static func appearance(_ value: Any?) -> NSAppearance? {
    switch value as? String {
    case "dark": return NSAppearance(named: .darkAqua)
    case "light": return NSAppearance(named: .aqua)
    default: return nil
    }
  }
}

/// Decodes the `textDirection` property.
enum TextDirectionCodec {
  static func userInterfaceLayoutDirection(_ value: Any?) -> NSUserInterfaceLayoutDirection? {
    switch value as? String {
    case "rtl": return .rightToLeft
    case "ltr": return .leftToRight
    default: return nil
    }
  }
}
