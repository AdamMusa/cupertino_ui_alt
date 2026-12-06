// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoDisclosureButton` with a real `NSButton` at one of the two
/// disclosure bezels.
///
/// The chevron that opens a section -- what SwiftUI draws inside a
/// `DisclosureGroup`, and what a Mac puts beside "Advanced". Like the help
/// button it is a plain `NSButton` with a bezel style, so it needs no SwiftUI
/// host either.
///
/// Measured on macOS 27:
///
/// * `.disclosure` is a flat 13 by 13 at every `controlSize`, where
///   `.pushDisclosure` runs the usual 16/20/24/28 ladder. So the first is the
///   bare chevron and the second is a push button with one in it.
/// * Both ignore the title *for size*, reporting the same 13 or 24 for 0, 1, 8
///   and 40 characters. They do not ignore it for drawing: `.disclosure`
///   draws the title where the chevron goes, so the label reaches the control
///   through `setAccessibilityLabel` and the title stays empty (#118).
/// * The state is the control's meaning and it really is drawn: `.off` and
///   `.on` produce different bitmaps. Which way it points is not the same
///   answer for the two styles, read pixel by pixel from a button in a real
///   window: `.disclosure` points right when off and down when on, the way a
///   sidebar's triangle turns, while `.pushDisclosure` -- the "show more /
///   show less" button -- points down when off and up when on. The painted
///   fallback follows each.
///
/// * A bezeled style draws nothing through `cacheDisplay`, in a window or out
///   of one, so `.pushDisclosure`'s artwork was read off the running app
///   instead. `.disclosure` draws either way, which is how the two were
///   compared at all.
///
/// The button type is `pushOnPushOff`, so AppKit flips the state on a click and
/// the chevron turns under the user's finger rather than a frame later when
/// Dart pushes the new value back. What Dart pushes then matches what the
/// control already shows, and `apply` leaves it alone.
///
/// Both bezel styles are macOS 10.0, under the plugin's 11.0 floor.
final class NativeDisclosureButtonView: TypedNativeControlPlatformView<
  DisclosureButtonProperties
>, DisclosureButtonApi {
  private let button = NSButton()

  /// Sends this button's events to the Dart widget that owns it.
  private lazy var events = DisclosureButtonEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    button.bezelStyle = .disclosure
    button.setButtonType(.pushOnPushOff)
    button.title = ""
    button.target = self
    button.action = #selector(handleStateChanged)
    container.install(button)
  }

  override func register() {
    DisclosureButtonApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    DisclosureButtonApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: DisclosureButtonProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: DisclosureButtonProperties) {
    applyStyle(properties.style)
    // The accessibility label, and not `title`. `NSBezelStyleDisclosure`
    // *draws* its title in place of the chevron -- measured on screen in the
    // showcase, where the glyph a 13 by 13 control shows is the first letter
    // of whatever string this is given: "Show more" draws S, "Zebra" draws Z,
    // "Code" draws C. `intrinsicContentSize` ignoring the title is a separate
    // fact from the bezel not drawing it, and only the first was checked.
    button.setAccessibilityLabel(properties.label)
    if let expanded = properties.expanded {
      let state: NSControl.StateValue = expanded ? .on : .off
      // Writing `state` sends no action, so the value Dart echoes back after
      // our own event cannot come round again. The comparison only keeps the
      // control untouched when nothing moved.
      if button.state != state {
        button.state = state
      }
    }
    if let enabled = properties.enabled {
      button.isEnabled = enabled
    }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      button.userInterfaceLayoutDirection = direction
      container.userInterfaceLayoutDirection = direction
    }
  }

  /// Puts the pushed bezel on the button.
  ///
  /// Guarded, because this is the property that changes the control's size --
  /// 13 by 13 against 24 by 24 -- and assigning it invalidates the intrinsic
  /// size, which is not worth doing on a push that only moved the state.
  ///
  /// The `nil` arm is spelled `case nil` rather than `case .none`, which on an
  /// optional enum would bind `Optional.none` and never the enum's own case.
  private func applyStyle(_ style: NativeDisclosureStyle?) {
    let resolved: NSButton.BezelStyle?
    switch style {
    case .plain:
      resolved = .disclosure
    case .bezeled:
      resolved = .pushDisclosure
    case nil:
      resolved = nil
    }
    guard let resolved, button.bezelStyle != resolved else { return }
    button.bezelStyle = resolved
  }

  @objc private func handleStateChanged() {
    events.onChanged(expanded: button.state == .on) { _ in }
  }
}
