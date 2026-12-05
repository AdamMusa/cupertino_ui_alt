// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoGlassContainer` with a real `UIGlassContainerEffect`.
///
/// ## Why the whole cluster is one platform view
///
/// A container merges glass elements nested inside its own `contentView`,
/// which means they have to share a native view tree. Every glass view this
/// package can make otherwise lives in its own platform view, in its own
/// surface, and a platform view cannot parent another one -- so a container
/// spanning Flutter siblings is not buildable at all. This view is the
/// inverse: one platform view owns the container and every panel in it,
/// Flutter says where the panels go, and the Flutter widgets are composited
/// over the top.
///
/// That is the arrangement Apple describes. From the UIKit header: the
/// container "will render all glass elements in one combined view, behind the
/// visual effect view's `contentView`". Glass behind, content in front, which
/// is also how `NativeMaterialView` works here.
///
/// ## Why the class is annotated rather than the statements in it
///
/// `UIGlassContainerEffect` is iOS 26 and there is no older effect that merges
/// glass, so there is nothing to degrade to inside the view: below 26 the
/// factory is never registered, `CupertinoNativeBackend.supportedControls` has
/// already dropped the control, and the Dart side paints its own translucent
/// panels.
///
/// ## What is deliberately left off
///
/// `UIGlassEffect.interactive` makes glass respond to being pressed. It stays
/// off: the controls here are Flutter widgets above the platform view, their
/// touches never reach these views, and glass that was told to react but
/// cannot would be worse than glass that was never asked to. The same reason
/// `NativeMaterialView` sets it false.
@available(iOS 26.0, *)
final class NativeGlassContainerView: TypedNativeControlPlatformView<GlassContainerProperties>,
  GlassContainerApi
{
  private let containerEffect = UIGlassContainerEffect()
  private lazy var group = UIVisualEffectView(effect: containerEffect)
  private var panels: [UIVisualEffectView] = []

  override func build() {
    group.isUserInteractionEnabled = false
    container.isUserInteractionEnabled = false
    container.install(group, fillsContainer: true)
  }

  override func register() {
    GlassContainerApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    GlassContainerApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: GlassContainerProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: GlassContainerProperties) {
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    // Zero is the system's own default and is not "off": it still batches the
    // panels into one pass, and only declines to distort them toward each
    // other. UIKit calls it "the distance between elements at which they begin
    // to merge".
    containerEffect.spacing = properties.spacing ?? 0
    // The effect object is the one the view was built with, so the view has to
    // be told the value moved. Assigning the same instance back is how a
    // UIVisualEffectView is made to re-read it.
    group.effect = containerEffect

    let wanted: [GlassPanelGeometry] = properties.panels?.compactMap { $0 } ?? []
    // Panels are reused across pushes rather than rebuilt, so that a cluster
    // that merely moved does not restart the system's merge animation.
    while panels.count > wanted.count {
      panels.removeLast().removeFromSuperview()
    }
    while panels.count < wanted.count {
      let panel = UIVisualEffectView(effect: nil)
      panel.isUserInteractionEnabled = false
      group.contentView.addSubview(panel)
      panels.append(panel)
    }

    let style: UIGlassEffect.Style = properties.style == .clear ? .clear : .regular
    let tint = ColorCodec.color(properties.tintColor)
    for (panel, geometry) in zip(panels, wanted) {
      panel.frame = CGRect(
        x: geometry.x ?? 0, y: geometry.y ?? 0,
        width: geometry.width ?? 0, height: geometry.height ?? 0)
      // A glass effect's shape comes from the view's corner configuration, not
      // from `layer.cornerRadius`: the effect renders its own lens and a layer
      // radius would only clip it.
      panel.cornerConfiguration = .uniformCorners(
        radius: .fixed(geometry.cornerRadius ?? 8))
      // Rebuilt rather than mutated, because a UIGlassEffect resolves its
      // colours from the trait collection when it is applied -- the same
      // reason NativeMaterialView rebuilds its effect on every push.
      let glass = UIGlassEffect(style: style)
      glass.isInteractive = false
      glass.tintColor = tint
      panel.effect = glass
    }
  }
}
