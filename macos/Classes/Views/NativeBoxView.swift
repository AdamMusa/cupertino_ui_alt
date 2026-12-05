// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoBox` with a real `NSBox`.
///
/// AppKit only. UIKit has no grouping box, so `CupertinoBox` keeps its
/// Flutter-painted look on iOS -- the same asymmetry `CupertinoTabBar` has in
/// the other direction, and for the same reason: there is no system control
/// there to be more faithful to.
///
/// ## This one renders behind the caller's content, not around it
///
/// Every other view in this directory *is* the control. A box contains things,
/// and a platform view cannot be the parent of a Flutter subtree, so the box is
/// drawn behind and the caller's widgets sit in front of it -- the arrangement
/// `NativeCupertinoBarMaterial` already uses for a bar's backdrop.
///
/// The consequence is that the box's `contentView` is never given anything to
/// hold. It is still set, to a bare `NSView`, because a box with no content
/// view is not a configuration AppKit is asked for anywhere else and the
/// insets it reports are the ones measured with one. What the Flutter child is
/// padded by comes from `cupertino_ui_alt_box_content_inset`, measured from a
/// box configured exactly like this one.
///
/// ## Why nothing here is gated
///
/// `NSBox` is macOS 10.0 and `cornerRadius`, `fillColor`, `borderColor` and
/// `borderWidth` are all 10.5, well under the plugin's 11.0 floor.
/// `NSBoxCustom` is 10.5 as well. The two box types this package does not
/// offer, `NSBoxOldStyle` and `NSBoxSecondary`, are deprecated rather than
/// new.
final class NativeBoxView: TypedNativeControlPlatformView<BoxProperties>, BoxApi {
  private let box = NSBox()

  override func build() {
    // A bare content view, for the reason in the header: the insets the Dart
    // side pads by were measured against a box that had one, and an empty box
    // is a different measurement.
    box.contentView = NSView()
    container.install(box, fillsContainer: true)
    // The box is decoration. Every click belongs to the Flutter widgets drawn
    // in front of it, and an NSBox that swallowed them would make the content
    // untappable.
    container.isInert = true
  }

  override func register() {
    BoxApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    BoxApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: BoxProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: BoxProperties) {
    box.boxType = BoxTypeCodec.boxType(properties.type)
    box.titlePosition = BoxTypeCodec.titlePosition(properties.titlePosition)
    // Assigned unconditionally, and the empty string is the point: `NSBox.title`
    // defaults to the literal string "Title" -- measured, and documented
    // nowhere -- so a box whose caller passed no title would otherwise say
    // "Title" on screen. `titlePosition` is what hides it; this makes sure
    // there is nothing to hide.
    box.title = properties.title ?? ""

    // Only NSBoxCustom draws from these four. The other two types store them
    // and ignore them, which is AppKit's behaviour; pushing them regardless
    // keeps this method a function of the struct alone, and means a caller who
    // switches type to custom gets what they already set.
    //
    // Each is null-checked rather than passed through, because AppKit's own
    // defaults are the right answer when the caller named none: a clear fill,
    // `secondaryLabelColor`, 1.0 and 0.0, all measured from a real box. A
    // `ColorCodec.color(nil)` would be assigning nil, which for `fillColor`
    // and `borderColor` is not null_resettable the way a tint colour is.
    if let fill = ColorCodec.color(properties.fillColor) {
      box.fillColor = fill
    }
    if let border = ColorCodec.color(properties.borderColor) {
      box.borderColor = border
    }
    if let width = properties.borderWidth {
      box.borderWidth = width
    }
    if let radius = properties.cornerRadius {
      box.cornerRadius = radius
    }
    box.isTransparent = properties.transparent ?? false

    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      // A titled box puts its title on the leading side, so the direction has
      // to reach the box and not only the container.
      box.userInterfaceLayoutDirection = direction
      container.userInterfaceLayoutDirection = direction
    }
  }
}
