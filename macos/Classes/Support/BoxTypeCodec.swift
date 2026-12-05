// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Turns the wire indices for a box's type and title position into AppKit's
/// own enums.
///
/// Both of this package's `NativeBoxType` and AppKit's `NSBoxType` describe the
/// same three looks, but **not with the same numbers**. AppKit's raw values are
/// primary 0, separator 2 and custom 4, with the deprecated `NSBoxOldStyle` (1)
/// and `NSBoxSecondary` (3) in the gaps; Pigeon sends the Dart enum's *index*,
/// so separator arrives as 1 and custom as 2. Mapping by name here is the whole
/// reason this file exists -- `NSBox.BoxType(rawValue:)` on the wire value would
/// silently give a deprecated style for two of the three cases.
///
/// `NSBox.TitlePosition` does line up index for index, 0 `noTitle` through 6
/// `belowBottom`, but it is switched over rather than constructed from the raw
/// value so that a value AppKit does not know cannot get through.
///
/// Used from two places that cannot share a type: `NativeBoxView`, which gets
/// the generated `NativeBoxType` over the typed channel, and
/// `cupertino_ui_alt_box_content_inset`, which gets a bare `Int32` across the C
/// ABI. Hence the `Int32` entry points.
enum BoxTypeCodec {
  /// AppKit's box type for a `NativeBoxType` index, or nil if there is none.
  static func boxType(_ index: Int32) -> NSBox.BoxType? {
    switch index {
    case 0: return .primary
    case 1: return .separator
    case 2: return .custom
    default: return nil
    }
  }

  /// The same, for the value the typed channel delivers.
  static func boxType(_ type: NativeBoxType?) -> NSBox.BoxType {
    switch type {
    case .separator: return .separator
    case .custom: return .custom
    // NSBox's own default, measured, and the one the Dart side defaults to.
    case .primary, .none: return .primary
    }
  }

  /// AppKit's title position for a `NativeBoxTitlePosition` index.
  ///
  /// Falls back to `.noTitle` rather than to AppKit's own default of `.atTop`:
  /// an unknown position means this package and the Swift side disagree, and a
  /// box that shows no title is a better failure than one that shows a title
  /// band the Dart side did not pad for.
  static func titlePosition(_ index: Int32) -> NSBox.TitlePosition {
    switch index {
    case 1: return .aboveTop
    case 2: return .atTop
    case 3: return .belowTop
    case 4: return .aboveBottom
    case 5: return .atBottom
    case 6: return .belowBottom
    default: return .noTitle
    }
  }

  /// The same, for the value the typed channel delivers.
  static func titlePosition(_ position: NativeBoxTitlePosition?) -> NSBox.TitlePosition {
    switch position {
    case .aboveTop: return .aboveTop
    case .atTop: return .atTop
    case .belowTop: return .belowTop
    case .aboveBottom: return .aboveBottom
    case .atBottom: return .atBottom
    case .belowBottom: return .belowBottom
    case .noTitle, .none: return .noTitle
    }
  }
}
