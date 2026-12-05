// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoGlassContainer` with a real `NSGlassEffectContainerView`.
///
/// ## Why the whole cluster is one platform view
///
/// A container merges "descendant glass effect views" of its own
/// `contentView`, which means the glass views have to share a native view
/// tree. Every glass view this package can make otherwise lives in its own
/// platform view, in its own surface, and a platform view cannot parent
/// another one -- so a container spanning Flutter siblings is not buildable at
/// all. This view is the inverse: one platform view owns the container and
/// every panel in it, Flutter says where the panels go, and the Flutter
/// widgets are composited over the top.
///
/// That arrangement is the one Apple describes. The AppKit header says a
/// container "elevates the z-order of descendants of `contentView` to position
/// them above the `contentView`", and the UIKit header says the container
/// "will render all glass elements in one combined view, behind the visual
/// effect view's `contentView`". Glass behind, content in front, which is also
/// how `NativeMaterialView` and `NativeBoxView` work here.
///
/// ## Why the class is annotated rather than the statements in it
///
/// `NSGlassEffectContainerView` is macOS 26 and there is no older class that
/// merges glass, so there is nothing to degrade to inside the view: below 26
/// the factory is never registered, `CupertinoNativeBackend.supportedControls`
/// has already dropped the control, and the Dart side paints its own
/// translucent panels. The annotation is also what lets `group` and `panels`
/// be stored properties of the gated types instead of `NSView`s cast back
/// inside every `#available`.
///
/// ## What is deliberately left off
///
/// `NSGlassEffectView.effectIsInteractive` (macOS 27) makes glass respond to
/// being pressed, and the header recommends it for glass used as the
/// background of interactive controls -- which this is. It stays off anyway:
/// the controls are Flutter widgets above the platform view, their presses
/// never reach these views, and glass that was told to react but cannot would
/// be worse than glass that was never asked to.
@available(macOS 26.0, *)
final class NativeGlassContainerView: TypedNativeControlPlatformView<GlassContainerProperties>,
  GlassContainerApi
{
  /// The panels are placed by frame from Flutter's rects, which are top-left
  /// origin. AppKit's default is bottom-left, and a view's own `isFlipped` is
  /// what decides its children's coordinates -- the flipped container this
  /// sits in does not reach down here -- so the holder has to flip too or
  /// every panel lands mirrored vertically.
  private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
  }

  private let group = NSGlassEffectContainerView()
  private let holder = FlippedView()
  private var panels: [NSGlassEffectView] = []

  override func build() {
    // Set, not constrained: the container places its own content view, with
    // `translatesAutoresizingMaskIntoConstraints` false and eight constraints
    // of its own. Adding more here would fight it.
    group.contentView = holder
    container.install(group, fillsContainer: true)
    // Chrome. Every click belongs to the Flutter widgets in front.
    container.isInert = true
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
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    // Zero is the system's own default and is not "off": AppKit documents it
    // as still batching the panels into one pass while declining to distort
    // them toward each other.
    group.spacing = properties.spacing ?? 0
    let wanted: [GlassPanelGeometry] = properties.panels?.compactMap { $0 } ?? []

    // Panels are reused across pushes rather than rebuilt. A glass view that
    // was torn down and made again every time the cluster moved would restart
    // whatever animation the system runs when shapes merge.
    while panels.count > wanted.count {
      panels.removeLast().removeFromSuperview()
    }
    while panels.count < wanted.count {
      let glass = NSGlassEffectView()
      holder.addSubview(glass)
      panels.append(glass)
    }

    let style: NSGlassEffectView.Style = properties.style == .clear ? .clear : .regular
    let tint = ColorCodec.color(properties.tintColor)
    for (glass, geometry) in zip(panels, wanted) {
      glass.frame = NSRect(
        x: geometry.x ?? 0, y: geometry.y ?? 0,
        width: geometry.width ?? 0, height: geometry.height ?? 0)
      // `cornerRadius` defaults to 8 rather than 0, so it is always written:
      // a panel that left it alone would be rounded by 8 whatever the caller
      // asked for.
      glass.cornerRadius = geometry.cornerRadius ?? 8
      glass.style = style
      glass.tintColor = tint
    }
  }
}
