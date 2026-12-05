// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// The system background material behind a bar, a sidebar or a sheet.
///
/// Nothing here draws a material. The view asks AppKit for the one the running
/// release calls its background material: `NSGlassEffectView` from macOS 26,
/// which is Liquid Glass and is the same material the system's own title bars
/// and sidebars are made of, and `NSVisualEffectView` before that. An app
/// rebuilt against a newer SDK therefore moves with the system without this
/// package changing.
///
/// AppKit names its older materials by role rather than by thickness, which is
/// a better fit than iOS's: `.sidebar` really is the sidebar material, and a
/// Mac sidebar made of it matches every other sidebar on the system.
///
/// This is the one native view here that is not a control. It stands in for a
/// `BackdropFilter`, so it is deliberately inert: it takes no clicks, reports
/// nothing, and the Flutter subtree drawn over it is unchanged. Reporting
/// nothing is why it has a `BarMaterialApi` and no events.
final class NativeMaterialView: TypedNativeControlPlatformView<BarMaterialProperties>,
  BarMaterialApi
{
  /// Carries the tint the Flutter side asked for on the pre-glass path, where
  /// the effect view has no tint of its own. Unused under glass, which tints
  /// itself.
  private let tintView = NSView()
  private var effectView: NSVisualEffectView?
  /// The `NSGlassEffectView`, held as `NSView` because a stored property
  /// cannot be annotated with an availability newer than the deployment
  /// target.
  private var glassView: NSView?

  override func build() {
    tintView.wantsLayer = true
    tintView.translatesAutoresizingMaskIntoConstraints = false
    container.isInert = true

    if #available(macOS 26.0, *) {
      let glass = NSGlassEffectView()
      glass.cornerRadius = 0
      glass.contentView = tintView
      glassView = glass
      container.install(glass, fillsContainer: true)
      return
    }

    let effect = NSVisualEffectView()
    effect.blendingMode = .behindWindow
    effect.state = .active
    effect.addSubview(tintView)
    NSLayoutConstraint.activate([
      tintView.leadingAnchor.constraint(equalTo: effect.leadingAnchor),
      tintView.trailingAnchor.constraint(equalTo: effect.trailingAnchor),
      tintView.topAnchor.constraint(equalTo: effect.topAnchor),
      tintView.bottomAnchor.constraint(equalTo: effect.bottomAnchor),
    ])
    effectView = effect
    container.install(effect, fillsContainer: true)
  }

  override func register() {
    BarMaterialApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    BarMaterialApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: BarMaterialProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: BarMaterialProperties) {
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if #available(macOS 26.0, *), let glass = glassView as? NSGlassEffectView {
      glass.style = Self.glassStyle(properties.material)
      glass.tintColor = ColorCodec.color(properties.tintColor)
      return
    }
    effectView?.material = Self.material(properties.material)
    tintView.layer?.backgroundColor = ColorCodec.color(properties.tintColor)?.cgColor
  }

  /// `clear` is the glass that carries no colour of its own, for the places
  /// where the Flutter subtree paints its own translucent fill over the
  /// backdrop; everywhere else the standard glass is what the system's own
  /// chrome is made of.
  @available(macOS 26.0, *)
  private static func glassStyle(_ material: NativeBarMaterial?) -> NSGlassEffectView.Style {
    material == .ultraThin ? .clear : .regular
  }

  private static func material(_ material: NativeBarMaterial?) -> NSVisualEffectView.Material {
    switch material {
    case .ultraThin: return .headerView
    case .chrome: return .titlebar
    case .sidebar: return .sidebar
    case .sheet: return .sheet
    case nil: return .headerView
    }
  }
}
