// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

// The @_cdecl exports declared in
// include/cupertino_ui_alt/cupertino_ui_alt.h.
//
// Every one of these is read from Dart during build(), so all of them must be
// cheap and must not block. UIKit requires main-thread access for trait and
// accessibility queries; Flutter's build runs on the platform thread, which on
// iOS is the main thread, so these are called on it already. The
// `onMainThread` helper keeps that honest rather than assuming it: a read from
// another isolate's thread would otherwise be a main-thread-checker violation.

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
    UITraitCollection.current.userInterfaceStyle == .dark ? 1 : 0
  }
}

@_cdecl("cupertino_ui_alt_accent_color")
public func cupertinoUiAltAccentColor() -> Int32 {
  onMainThread(default: Int32(bitPattern: 0xFF00_7AFF)) {
    // iOS has no user-selectable accent colour the way macOS does; the key
    // window's tint is the closest equivalent, and it is what system controls
    // in this app actually use. Falls back to systemBlue, the UIKit default.
    let window = UIApplication.shared.connectedScenes
      .compactMap { ($0 as? UIWindowScene)?.keyWindow }
      .first
    let tint = window?.tintColor ?? UIColor.systemBlue
    return ColorCodec.argb(tint)
  }
}

@_cdecl("cupertino_ui_alt_text_scale_factor")
public func cupertinoUiAltTextScaleFactor() -> Double {
  onMainThread(default: 1.0) {
    // The ratio of the user's current body text size to the default, which is
    // what Dynamic Type scaling means. 17pt is the unscaled body size.
    let body = UIFont.preferredFont(forTextStyle: .body)
    return Double(body.pointSize / 17.0)
  }
}

@_cdecl("cupertino_ui_alt_is_reduce_motion_enabled")
public func cupertinoUiAltIsReduceMotionEnabled() -> Int32 {
  onMainThread(default: 0) { UIAccessibility.isReduceMotionEnabled ? 1 : 0 }
}

@_cdecl("cupertino_ui_alt_is_reduce_transparency_enabled")
public func cupertinoUiAltIsReduceTransparencyEnabled() -> Int32 {
  onMainThread(default: 0) { UIAccessibility.isReduceTransparencyEnabled ? 1 : 0 }
}

@_cdecl("cupertino_ui_alt_is_increase_contrast_enabled")
public func cupertinoUiAltIsIncreaseContrastEnabled() -> Int32 {
  onMainThread(default: 0) { UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0 }
}

/// The bars `cupertino_ui_alt_system_bar_height` can be asked about.
///
/// The raw values are the `CupertinoSystemBar` indices in
/// `lib/src/native/native_system.dart` and must stay in step with them.
private enum SystemBar: Int32 {
  case toolbar = 0
  case tabBar = 1
  case navigationBar = 2

  func makeView() -> UIView {
    switch self {
    case .toolbar: return UIToolbar()
    case .tabBar: return UITabBar()
    case .navigationBar: return UINavigationBar()
    }
  }
}

/// Measured heights, keyed by bar and by the Dynamic Type size they were
/// measured at.
///
/// Cached rather than recomputed because this is read from `build()`:
/// allocating a `UIToolbar` to ask it its height, on every build of every
/// toolbar in an app, is not a cost worth paying for a number that changes
/// about never.
///
/// The content size category is in the key even though **none of these three
/// bars was measured to track Dynamic Type**. Swept across iOS 17.4, 18.0,
/// 18.5, 26.0, 26.2, 26.5 and 27.0, on iPhone and iPad, detached and
/// installed-and-laid-out: with `traitOverrides.preferredContentSizeCategory`
/// at `.accessibilityExtraExtraExtraLarge` against `.small`, `UIToolbar` held
/// 48, `UITabBar` held 83 and `UINavigationBar` held 54, unchanged. #80 said
/// the opposite here, and said it without measuring it.
///
/// The key stays because it costs nothing and is the right shape if one of
/// them ever starts tracking the trait. `UISearchBar` is the measured
/// exception -- 64 to 144 on iOS 26 and later -- but it is not one of these
/// bars, and it only moves once it is in a window, which is #83.
private var measuredBarHeights: [Int32: [UIContentSizeCategory: Double]] = [:]

/// The height the system gives one of its standard bars, in points.
///
/// Asked of a real instance of the bar rather than hardcoded, because these
/// numbers are not constants: iOS 26 took the standard toolbar from 44 points
/// to 48 and the navigation bar from 44 to 54. A Dart side that pinned the
/// older number painted a 44-point box around a 48-point `UIToolbar`.
///
/// `intrinsicContentSize` is the right question to ask. It is what UIKit itself
/// uses to lay a bar out when nothing else constrains it, so it is the same
/// number a bar gets as a view controller's toolbar or as an
/// `inputAccessoryView` — both of which were measured to confirm it.
///
/// ## Why the answer is not cached until there is a key window
///
/// A bar created before UIKit's appearance machinery has a window to resolve
/// against reports the *legacy* metric: measured on iOS 27, a `UIToolbar` made
/// inside `scene(_:willConnectTo:)` says 44 and only says 48 from a later
/// runloop turn. Caching that first answer would pin the stale number for the
/// life of the process — the exact bug this function exists to remove, with an
/// extra layer. So a reading taken while there is no key window is returned but
/// not kept, and the next call measures again.
@_cdecl("cupertino_ui_alt_system_bar_height")
public func cupertinoUiAltSystemBarHeight(_ bar: Int32) -> Double {
  onMainThread(default: 0) {
    guard let kind = SystemBar(rawValue: bar) else { return 0 }

    let category = UITraitCollection.current.preferredContentSizeCategory
    if let cached = measuredBarHeights[bar]?[category] {
      return cached
    }

    let height = Double(kind.makeView().intrinsicContentSize.height)
    guard height > 0 else { return 0 }

    let hasKeyWindow = UIApplication.shared.connectedScenes
      .contains { ($0 as? UIWindowScene)?.keyWindow != nil }
    if hasKeyWindow {
      measuredBarHeights[bar, default: [:]][category] = height
    }
    return height
  }
}

/// Measured tab-bar boxes, keyed by the bottom safe-area inset they were
/// measured for and by the Dynamic Type size they were measured at.
///
/// Cached for the same reason the bar heights above are, and keyed the same
/// way. A tab bar was not measured to track Dynamic Type either, but this
/// measurement is far more expensive than an `intrinsicContentSize` read --
/// 2 to 12 ms, measured on iPhone and iPad -- so it matters more here that a
/// repeat call is free.
private var measuredTabBarBoxes: [Double: [UIContentSizeCategory: Double]] = [:]

/// The box a real `UITabBar` occupies when it sits in a bottom safe-area inset
/// of `bottomInset`, in points.
///
/// ## Why this is not `cupertino_ui_alt_system_bar_height(1)`
///
/// Because a detached bar cannot answer it. What a `UITabBarController` does
/// with the inset is neither a constant nor a rule this package may hardcode;
/// measured across iOS 18.0 and 27.0 on both idioms, with the wanted inset
/// supplied through `additionalSafeAreaInsets`:
///
/// | runtime, idiom | inset 0 | 20 | 25 | 34 | 44 |
/// |---|---|---|---|---|---|
/// | 18.0 iPhone | 49 | 69 | 74 | 83 | 93 |
/// | 18.0 iPad   | 50 | 50 | 50 | 50 | 50 |
/// | 27.0 iPhone | 83 | 83 | 83 | 83 | 93 |
/// | 27.0 iPad   | 64 | 64 | 64 | 64 | 64 |
///
/// Three different rules, then: iPhone through iOS 18 adds the inset to a base
/// of 49; iPhone from iOS 26 adds it to the same 49 but with a floor of 34 on
/// the inset, which is where the familiar flat 83 comes from and why 44 still
/// moves it to 93; and iPad ignores the inset entirely, at 50 and then 64.
/// Each of those was checked against a real `UITabBarController` at the screen
/// edge on the same device, and all twelve agreed.
///
/// ## Why it needs a window
///
/// `additionalSafeAreaInsets` has **no effect** on a view controller whose view
/// is not in a window: measured, a detached controller reports its base height
/// for every inset, which is the trap this whole function exists to avoid. The
/// same is true of a real `UIWindow` left with `isHidden = true` -- it reports
/// the base, silently -- and a zero-sized window gets iPad wrong. So the
/// measurement borrows the app's own key window, which is laid out and has the
/// right traits, and takes nothing of its own.
///
/// The host view is inset from the window's bottom by more than the window's
/// own safe-area inset, so the controller inherits none of it and
/// `additionalSafeAreaInsets` is the whole of the bar's safe area. That gap is
/// the one parameter that matters: measured, a gap smaller than the window's
/// inset leaves part of it inherited and the two add up (34 wanted, 68 given,
/// 117 points of bar). The host's height does not matter -- 60 points and 500
/// agree -- and neither does the item count, their titles, or the width.
@_cdecl("cupertino_ui_alt_tab_bar_height")
public func cupertinoUiAltTabBarHeight(_ bottomInset: Double) -> Double {
  onMainThread(default: 0) {
    guard bottomInset >= 0, bottomInset.isFinite else { return 0 }

    let category = UITraitCollection.current.preferredContentSizeCategory
    if let cached = measuredTabBarBoxes[bottomInset]?[category] {
      return cached
    }

    let keyWindow = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .compactMap { $0.keyWindow }
      .first
    // No window yet: answer nothing rather than a detached read, which is
    // wrong by up to 34 points and would then be cached.
    guard let window = keyWindow, window.bounds.height > 0 else { return 0 }

    // Clear of the window's own safe area, so the only inset in play is the
    // one being asked about.
    let gap = window.safeAreaInsets.bottom + 8.0
    let host = UIView(
      frame: CGRect(
        x: 0, y: 0,
        width: window.bounds.width,
        height: max(0, window.bounds.height - gap)))
    // Never drawn and never hit: alpha 0 rather than `isHidden`, which stops
    // the safe area propagating and so stops the measurement working.
    host.alpha = 0
    host.isUserInteractionEnabled = false
    host.isAccessibilityElement = false
    host.accessibilityElementsHidden = true
    window.addSubview(host)

    // Never parented to a view controller: measured to give the same answer as
    // a properly parented child, and this way the host app's own controller
    // hierarchy is not touched at all.
    let controller = UITabBarController()
    let tab = UIViewController()
    tab.tabBarItem = UITabBarItem(
      title: "A", image: UIImage(systemName: "circle"), tag: 0)
    controller.viewControllers = [tab]
    controller.additionalSafeAreaInsets = UIEdgeInsets(
      top: 0, left: 0, bottom: CGFloat(bottomInset), right: 0)
    controller.view.frame = host.bounds
    host.addSubview(controller.view)

    window.layoutIfNeeded()
    host.layoutIfNeeded()
    controller.view.layoutIfNeeded()

    let height = Double(controller.tabBar.frame.height)
    host.removeFromSuperview()

    guard height > 0 else { return 0 }
    measuredTabBarBoxes[bottomInset, default: [:]][category] = height
    return height
  }
}

/// Always 0: UIKit has no `NSBox`.
///
/// `CupertinoBox` keeps its Flutter-painted look on iOS, and a painted box
/// takes its content inset from its own layout rather than from a system
/// control that is not there. The Dart side reads 0 as "ask the painted box".
@_cdecl("cupertino_ui_alt_box_content_inset")
public func cupertinoUiAltBoxContentInset(
  _ boxType: Int32, _ titlePosition: Int32, _ edge: Int32
) -> Double {
  return 0
}

@_cdecl("cupertino_ui_alt_trigger_haptic")
public func cupertinoUiAltTriggerHaptic(_ style: Int32) {
  // Generators must be created and fired on the main thread, and holding one
  // alive across calls is what keeps the Taptic Engine warm; recreating it per
  // call adds a noticeable delay to the first tap.
  DispatchQueue.main.async {
    HapticEngine.shared.play(style)
  }
}

private final class HapticEngine {
  static let shared = HapticEngine()

  private lazy var light = UIImpactFeedbackGenerator(style: .light)
  private lazy var medium = UIImpactFeedbackGenerator(style: .medium)
  private lazy var heavy = UIImpactFeedbackGenerator(style: .heavy)
  private lazy var selection = UISelectionFeedbackGenerator()
  private lazy var notification = UINotificationFeedbackGenerator()

  func play(_ style: Int32) {
    switch style {
    case 0: light.impactOccurred()
    case 1: medium.impactOccurred()
    case 2: heavy.impactOccurred()
    case 3: selection.selectionChanged()
    case 4: notification.notificationOccurred(.success)
    case 5: notification.notificationOccurred(.warning)
    case 6: notification.notificationOccurred(.error)
    default: break
    }
  }
}

// MARK: - Rasterising a symbol

/// Draws an SF Symbol into a buffer of premultiplied RGBA8888 pixels, top row
/// first, and hands the buffer to Dart.
///
/// This is the one thing in this bridge that is not a trait read, and the
/// header's "rendering does not go through here" stopped being true when it
/// was added. The reason is #44: every embedded view splits Flutter's layer
/// tree into another surface plus an overlay, and the iOS embedder commits all
/// of them on the platform thread each frame, so the cost scales with how many
/// platform views are on screen rather than with how hard any one of them
/// works. An icon is the worst possible shape for that -- a screen has dozens,
/// each a `UIImageView` doing nothing but holding still.
///
/// Nothing is imitated here. The pixels are the ones `UIImage(systemName:)`
/// produces, at the configuration asked for, rendered by UIKit; Flutter only
/// blits them. A traced font glyph would be an imitation, and this package
/// still refuses that -- when a symbol cannot be had, the widget falls back to
/// `Icon` and says so, exactly as it did before.
///
/// Only the alpha channel matters to the caller. The symbol is drawn in its
/// own colours and Dart tints it with `BlendMode.srcIn`, which is what
/// `UIImageView` did with `.alwaysTemplate` and a tint colour. That also means
/// one raster serves every colour the same symbol is ever drawn in, which is
/// what makes the cache worth having.
///
/// Returns nil when this OS has no symbol by that name -- the one failure the
/// Dart side cannot predict, since the name table is built from the SF Symbols
/// catalogue on the machine that built the package. The caller frees the
/// buffer with `cupertino_ui_alt_free_symbol`.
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
    // The layout direction is a trait rather than an argument to the symbol,
    // because a mirrorable symbol -- `chevron.forward`, `arrow.turn.up.left`
    // -- is a *different image* in a right-to-left context. Resolving against
    // a trait collection is how the old `UIImageView` got that for free from
    // `semanticContentAttribute`, so it has to be part of the raster, and part
    // of the key the Dart side caches under.
    let traits = UITraitCollection(layoutDirection: rightToLeft != 0 ? .rightToLeft : .leftToRight)
    guard let base = UIImage(systemName: symbol, compatibleWith: traits) else {
      return nil
    }
    let configuration = UIImage.SymbolConfiguration(
      pointSize: CGFloat(pointSize),
      weight: SymbolCodec.weight(NativeSymbolWeight(rawValue: Int(weight))),
      scale: SymbolCodec.scale(NativeSymbolScale(rawValue: Int(scale)))
    )
    guard let image = base.applyingSymbolConfiguration(configuration) else {
      return nil
    }
    return SymbolRaster.draw(image, pixelRatio: pixelRatio, width: outWidth, height: outHeight)
  }
}

@_cdecl("cupertino_ui_alt_free_symbol")
public func cupertinoUiAltFreeSymbol(_ pixels: UnsafeMutablePointer<UInt8>?) {
  free(pixels)
}

/// Turns a configured symbol image into the bytes above.
enum SymbolRaster {
  static func draw(
    _ image: UIImage,
    pixelRatio: Double,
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
        // What `ui.PixelFormat.rgba8888` means on the other side, premultiplied
        // because that is the only thing Flutter takes.
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      )
    else {
      free(buffer)
      return nil
    }

    // Core Graphics counts from the bottom left and Flutter reads rows from
    // the top, so the context is flipped once here rather than the rows being
    // reversed afterwards.
    context.translateBy(x: 0, y: CGFloat(heightPixels))
    context.scaleBy(x: CGFloat(pixelRatio), y: -CGFloat(pixelRatio))

    UIGraphicsPushContext(context)
    image.draw(in: CGRect(origin: .zero, size: size))
    UIGraphicsPopContext()

    outWidth.pointee = Int32(widthPixels)
    outHeight.pointee = Int32(heightPixels)
    return buffer
  }
}
