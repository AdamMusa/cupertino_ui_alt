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

// MARK: - Rasterising a symbol

/// Draws an SF Symbol into a buffer of premultiplied RGBA8888 pixels, top row
/// first, and hands the buffer to Dart. The iOS file carries the reasoning;
/// this is the AppKit half of the same call.
///
/// One difference, and it is a real one: AppKit has no
/// `NSImage(systemSymbolName:compatibleWith:)`. A mirrorable symbol is flipped
/// by the *view* drawing it -- `NSImageView.userInterfaceLayoutDirection` --
/// not by the image, so there is no trait collection to resolve against here.
/// `rightToLeft` is therefore taken by flipping the whole raster horizontally,
/// which is what AppKit does to the symbols that mirror; a symbol that does
/// not mirror would be flipped wrongly, so it is only applied to the ones
/// whose name says they point somewhere.
@_cdecl("cupertino_ui_alt_rasterize_symbol")
public func cupertinoUiAltRasterizeSymbol(
  _ name: UnsafePointer<CChar>,
  _ pointSize: Double,
  _ weight: Int32,
  _ scale: Int32,
  _ pixelRatio: Double,
  _ rightToLeft: Int32,
  _ outWidth: UnsafeMutablePointer<Int32>,
  _ outHeight: UnsafeMutablePointer<Int32>
) -> UnsafeMutablePointer<UInt8>? {
  let symbol = String(cString: name)
  return onMainThread(default: nil) {
    guard let base = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) else {
      return nil
    }
    let configuration = NSImage.SymbolConfiguration(
      pointSize: CGFloat(pointSize),
      weight: SymbolCodec.weight(NativeSymbolWeight(rawValue: Int(weight))),
      scale: SymbolCodec.scale(NativeSymbolScale(rawValue: Int(scale)))
    )
    guard let image = base.withSymbolConfiguration(configuration) else { return nil }
    image.isTemplate = true
    return SymbolRaster.draw(
      image,
      pixelRatio: pixelRatio,
      mirrored: rightToLeft != 0 && SymbolRaster.mirrors(symbol),
      width: outWidth,
      height: outHeight)
  }
}

@_cdecl("cupertino_ui_alt_free_symbol")
public func cupertinoUiAltFreeSymbol(_ pixels: UnsafeMutablePointer<UInt8>?) {
  free(pixels)
}

/// Turns a configured symbol image into the bytes above.
enum SymbolRaster {
  /// Whether a symbol is one of the directional ones AppKit mirrors.
  ///
  /// A list rather than an API call because AppKit exposes none: the flipping
  /// happens inside `NSImageView`'s drawing, keyed off a flag on the symbol
  /// that is not published. These are the name stems Apple documents as
  /// mirroring, which is every symbol whose meaning is "that way".
  static func mirrors(_ symbol: String) -> Bool {
    let directional = [
      "chevron.forward", "chevron.backward", "chevron.left", "chevron.right",
      "arrow.left", "arrow.right", "arrow.forward", "arrow.backward",
      "arrow.turn", "arrow.uturn.left", "arrow.uturn.right",
      "arrowtriangle.left", "arrowtriangle.right",
      "text.alignleft", "text.alignright", "increase.indent", "decrease.indent",
      "arrowshape.turn.up.left", "arrowshape.turn.up.right",
      "arrowshape.left", "arrowshape.right",
    ]
    return directional.contains { symbol.hasPrefix($0) }
  }

  static func draw(
    _ image: NSImage,
    pixelRatio: Double,
    mirrored: Bool,
    width outWidth: UnsafeMutablePointer<Int32>,
    height outHeight: UnsafeMutablePointer<Int32>
  ) -> UnsafeMutablePointer<UInt8>? {
    let size = image.size
    guard size.width > 0, size.height > 0, pixelRatio > 0 else { return nil }
    let widthPixels = Int((size.width * CGFloat(pixelRatio)).rounded(.up))
    let heightPixels = Int((size.height * CGFloat(pixelRatio)).rounded(.up))
    guard widthPixels > 0, heightPixels > 0 else { return nil }

    let bytesPerRow = widthPixels * 4
    guard let raw = calloc(heightPixels, bytesPerRow) else { return nil }
    let buffer = raw.bindMemory(to: UInt8.self, capacity: bytesPerRow * heightPixels)
    guard
      let context = CGContext(
        data: buffer,
        width: widthPixels,
        height: heightPixels,
        bitsPerComponent: 8,
        bytesPerRow: bytesPerRow,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      )
    else {
      free(buffer)
      return nil
    }

    // Core Graphics counts from the bottom left and Flutter reads rows from
    // the top, so the context is flipped once here rather than the rows being
    // reversed afterwards. The horizontal flip, when there is one, is folded
    // into the same transform.
    context.translateBy(x: mirrored ? CGFloat(widthPixels) : 0, y: CGFloat(heightPixels))
    context.scaleBy(
      x: (mirrored ? -1 : 1) * CGFloat(pixelRatio),
      y: -CGFloat(pixelRatio))

    let graphics = NSGraphicsContext(cgContext: context, flipped: true)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = graphics
    image.draw(
      in: CGRect(origin: .zero, size: size),
      from: .zero,
      operation: .sourceOver,
      fraction: 1.0,
      respectFlipped: true,
      hints: nil)
    NSGraphicsContext.restoreGraphicsState()

    outWidth.pointee = Int32(widthPixels)
    outHeight.pointee = Int32(heightPixels)
    return buffer
  }
}
