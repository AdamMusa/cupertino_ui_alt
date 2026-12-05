// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// A real `UIVisualEffectView`, used as the backdrop of a bar, a sidebar or a
/// sheet.
///
/// This is the one native view here that is not a control. It stands in for a
/// `BackdropFilter`, so it is deliberately inert: it takes no touches, reports
/// nothing, and the Flutter subtree drawn over it is unchanged.
///
/// Platform views composite by splitting Flutter's layer tree -- content
/// painted before the view lands in a surface below it, content painted after
/// in an overlay above. A bar is painted after the scrollable it covers, so
/// what this blurs is that scrollable.
final class NativeMaterialView: NativeControlPlatformView {
  private let effectView = UIVisualEffectView(effect: nil)
  private let tintView = UIView()

  override func build() {
    tintView.isUserInteractionEnabled = false
    tintView.backgroundColor = .clear
    effectView.contentView.addSubview(tintView)
    tintView.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      tintView.leadingAnchor.constraint(equalTo: effectView.contentView.leadingAnchor),
      tintView.trailingAnchor.constraint(equalTo: effectView.contentView.trailingAnchor),
      tintView.topAnchor.constraint(equalTo: effectView.contentView.topAnchor),
      tintView.bottomAnchor.constraint(equalTo: effectView.contentView.bottomAnchor),
    ])
    effectView.isUserInteractionEnabled = false
    container.isUserInteractionEnabled = false
    container.install(effectView, fillsContainer: true)
  }

  override func apply(properties: [String: Any]) {
    if properties.keys.contains("brightness") {
      // Set before the effect, because a UIBlurEffect resolves its own colours
      // from the trait collection at the moment it is applied.
      container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
        properties["brightness"])
    }
    if properties.keys.contains("material") || properties.keys.contains("brightness") {
      effectView.effect = Self.effect(properties["material"])
    }
    if properties.keys.contains("tintColor") {
      tintView.backgroundColor = properties.color("tintColor") ?? .clear
    }
  }

  /// The system material for [raw], as the running OS understands it.
  ///
  /// Nothing here chooses a look. `UIVisualEffectView` is asked for whatever
  /// the OS calls its background material, and on iOS 26 and later that is
  /// Liquid Glass -- the same effect `UINavigationBar` and `UITabBar` adopt on
  /// their own. The package gets the new material by asking for it by name, not
  /// by drawing it, so an app rebuilt against a newer SDK moves with the
  /// system. Older releases have no glass and get the blur material that was
  /// the chrome of their day.
  private static func effect(_ raw: Any?) -> UIVisualEffect {
    if #available(iOS 26.0, *) {
      // `clear` is the glass that carries no colour of its own, for the places
      // where the Flutter subtree paints its own translucent fill over the
      // backdrop; everywhere else the standard glass is what bars are made of.
      let style: UIGlassEffect.Style = (raw as? String) == "ultraThin" ? .clear : .regular
      let glass = UIGlassEffect(style: style)
      // The backdrop is inert -- it takes no touches -- so it must not react
      // to them either.
      glass.isInteractive = false
      return glass
    }
    return UIBlurEffect(style: blurStyle(raw))
  }

  private static func blurStyle(_ raw: Any?) -> UIBlurEffect.Style {
    switch raw as? String {
    // The thinnest material there is. Used where the Flutter subtree paints
    // its own translucent colour over the blur, so the tint must come from
    // Flutter and not from here.
    case "ultraThin": return .systemUltraThinMaterial
    case "chrome": return .systemChromeMaterial
    // UIKit has no sidebar style; a Mac sidebar's closest iOS relative is the
    // thick material a UISplitViewController column uses.
    case "sidebar": return .systemThickMaterial
    case "sheet": return .systemMaterial
    default: return .systemUltraThinMaterial
    }
  }
}
