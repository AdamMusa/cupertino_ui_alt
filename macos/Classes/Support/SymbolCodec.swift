// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Maps the generated symbol-configuration enums onto AppKit's.
///
/// Both are closed sets generated from `pigeons/cupertino_native.dart`, so
/// these switches are exhaustive and a case added on the Dart side stops this
/// file compiling until it is handled here. That is the whole reason the
/// schema spells the weights out instead of sending an index.
enum SymbolCodec {
  /// `NSImage.SymbolConfiguration(pointSize:weight:scale:)` takes an
  /// `NSFont.Weight`; AppKit has no `NSImage.SymbolWeight`, which is the type
  /// UIKit uses for the same thing.
  static func weight(_ value: NativeSymbolWeight?) -> NSFont.Weight {
    switch value {
    case .ultraLight: return .ultraLight
    case .thin: return .thin
    case .light: return .light
    case .regular: return .regular
    case .medium: return .medium
    case .semibold: return .semibold
    case .bold: return .bold
    case .heavy: return .heavy
    case .black: return .black
    case nil: return .regular
    }
  }

  static func scale(_ value: NativeSymbolScale?) -> NSImage.SymbolScale {
    switch value {
    case .small: return .small
    case .medium: return .medium
    case .large: return .large
    case nil: return .medium
    }
  }

  /// The `NSFont.Weight` for a native control's own label, which the schema
  /// carries as a `NativeFontWeight` rather than a symbol weight.
  ///
  /// Falls back to `.regular` only when the Dart side named no weight; see
  /// `FontWeightCodec.weight`, which returns nil in that case.
  static func fontWeight(_ value: NativeFontWeight?) -> NSFont.Weight {
    FontWeightCodec.weight(value) ?? .regular
  }
}
