// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Decodes the symbol-configuration enums the Dart side sends as strings.
///
/// The AppKit twin of the iOS `SymbolCodec`. The weight and scale enums are
/// `NSFont.Weight` and `NSImage.SymbolScale` here rather than the `UIImage`
/// nested types, but they carry the same cases in the same order.
enum SymbolCodec {
  static func weight(_ raw: Any?) -> NSFont.Weight {
    switch raw as? String {
    case "ultraLight": return .ultraLight
    case "thin": return .thin
    case "light": return .light
    case "regular": return .regular
    case "medium": return .medium
    case "semibold": return .semibold
    case "bold": return .bold
    case "heavy": return .heavy
    case "black": return .black
    default: return .regular
    }
  }

  static func scale(_ raw: Any?) -> NSImage.SymbolScale {
    switch raw as? String {
    case "small": return .small
    case "medium": return .medium
    case "large": return .large
    default: return .medium
    }
  }

  /// The `NSFont.Weight` matching a `FontWeight` index, for a native control's
  /// own label rather than for a symbol.
  static func fontWeight(_ raw: Any?) -> NSFont.Weight {
    switch (raw as? NSNumber)?.intValue {
    case 0: return .ultraLight
    case 1: return .thin
    case 2: return .light
    case 3: return .regular
    case 4: return .medium
    case 5: return .semibold
    case 6: return .bold
    case 7: return .heavy
    case 8: return .black
    default: return .regular
    }
  }
}
