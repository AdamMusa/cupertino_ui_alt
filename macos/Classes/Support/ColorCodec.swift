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
  static func color(_ value: Int64?) -> NSColor? {
    guard let value else { return nil }
    let bits = UInt32(truncatingIfNeeded: value)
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

/// Maps the generated appearance to an AppKit one.
///
/// Null means the Dart side named no brightness, and nil appearance means the
/// view inherits the system's, which is the point of being a system control.
enum BrightnessCodec {
  static func appearance(_ value: NativeBrightness?) -> NSAppearance? {
    switch value {
    case .dark: return NSAppearance(named: .darkAqua)
    case .light: return NSAppearance(named: .aqua)
    case nil: return nil
    }
  }
}

/// Maps the generated reading direction.
enum TextDirectionCodec {
  static func userInterfaceLayoutDirection(
    _ value: NativeTextDirection?
  ) -> NSUserInterfaceLayoutDirection? {
    switch value {
    case .rtl: return .rightToLeft
    case .ltr: return .leftToRight
    case nil: return nil
    }
  }
}

/// Maps the generated font weight to the AppKit one.
enum FontWeightCodec {
  static func weight(_ value: NativeFontWeight?) -> NSFont.Weight? {
    switch value {
    case .w100: return .ultraLight
    case .w200: return .thin
    case .w300: return .light
    case .w400: return .regular
    case .w500: return .medium
    case .w600: return .semibold
    case .w700: return .bold
    case .w800: return .heavy
    case .w900: return .black
    case nil: return nil
    }
  }
}

extension NativeEdgeInsets {
  /// These insets as AppKit's, with an absent edge meaning no inset.
  var nsEdgeInsets: NSEdgeInsets {
    NSEdgeInsets(
      top: top ?? 0,
      left: left ?? 0,
      bottom: bottom ?? 0,
      right: right ?? 0
    )
  }
}
