// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Decodes the values `NativeCodec` on the Dart side encodes.
///
/// The Dart side resolves `CupertinoDynamicColor`s against the widget's context
/// before sending them, so what arrives here is always a concrete ARGB value
/// and never needs trait-collection resolution of its own.
enum ColorCodec {
  /// Reconstructs a `UIColor` from a 32-bit ARGB integer.
  ///
  /// Returns nil for a nil or non-numeric value, which the callers treat as
  /// "leave this property at the system default".
  static func color(_ value: Int64?) -> UIColor? {
    guard let value else { return nil }
    let bits = UInt32(truncatingIfNeeded: value)
    return UIColor(
      red: CGFloat((bits >> 16) & 0xFF) / 255.0,
      green: CGFloat((bits >> 8) & 0xFF) / 255.0,
      blue: CGFloat(bits & 0xFF) / 255.0,
      alpha: CGFloat((bits >> 24) & 0xFF) / 255.0
    )
  }

  /// Encodes a `UIColor` as a 32-bit ARGB integer, for the FFI accent-colour
  /// query.
  static func argb(_ color: UIColor) -> Int32 {
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0
    // getRed succeeds only for RGB-compatible colour spaces; convert first so
    // that catalog colours and pattern colours still produce a usable value.
    let resolved = color.resolvedColor(with: UITraitCollection.current)
    guard resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else {
      return Int32(bitPattern: 0xFF00_0000)
    }
    func channel(_ value: CGFloat) -> UInt32 {
      UInt32((value * 255.0).rounded().clamped(to: 0...255))
    }
    let bits =
      (channel(alpha) << 24) | (channel(red) << 16) | (channel(green) << 8) | channel(blue)
    return Int32(bitPattern: bits)
  }
}

extension CGFloat {
  fileprivate func clamped(to range: ClosedRange<CGFloat>) -> CGFloat {
    Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
  }
}

/// Maps the generated appearance to the trait UIKit understands.
///
/// Null means the Dart side named no brightness, which is `.unspecified`: the
/// control then follows the system, which is the point of being a system
/// control.
enum BrightnessCodec {
  static func userInterfaceStyle(_ value: NativeBrightness?) -> UIUserInterfaceStyle {
    switch value {
    case .dark: return .dark
    case .light: return .light
    case nil: return .unspecified
    }
  }
}

/// Maps the generated reading direction.
enum TextDirectionCodec {
  static func semanticContentAttribute(
    _ value: NativeTextDirection?
  ) -> UISemanticContentAttribute {
    switch value {
    case .rtl: return .forceRightToLeft
    case .ltr: return .forceLeftToRight
    case nil: return .unspecified
    }
  }
}

/// Maps the generated font weight to the UIKit one.
enum FontWeightCodec {
  static func weight(_ value: NativeFontWeight?) -> UIFont.Weight? {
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
  /// These insets as UIKit's, with an absent edge meaning no inset.
  var uiEdgeInsets: UIEdgeInsets {
    UIEdgeInsets(
      top: top ?? 0,
      left: left ?? 0,
      bottom: bottom ?? 0,
      right: right ?? 0
    )
  }

  /// These insets as the directional form `UIButton.Configuration` wants.
  ///
  /// Leading and trailing rather than left and right: the Dart side has
  /// already resolved its padding against the widget's own text direction, so
  /// mapping left to leading would mirror it a second time under RTL.
  var directionalEdgeInsets: NSDirectionalEdgeInsets {
    NSDirectionalEdgeInsets(
      top: top ?? 0,
      leading: left ?? 0,
      bottom: bottom ?? 0,
      trailing: right ?? 0
    )
  }
}
