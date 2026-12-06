// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoHelpButton` with a real `NSButton` at
/// `NSBezelStyleHelpButton`.
///
/// The circled question mark a Mac puts in the corner of a sheet or a
/// preferences pane. It is an ordinary `NSButton` -- there is no help-button
/// class -- which is the whole reason this needs no SwiftUI host, and why #99
/// was corrected to say so.
///
/// Three things about this bezel, all measured on macOS 27 rather than read
/// off the header, because the header documents none of them:
///
/// * It ignores the title. The intrinsic content size is 24 by 24 for a title
///   of 0, 1, 8 and 40 characters alike, where `NSBezelStylePush` goes from 34
///   to 475 over the same four. So the string this sets is a label, and the
///   Dart side names it one.
/// * It is square, and it scales with `controlSize`: 16, 20, 24 and 28 for
///   mini, small, regular and large. Nothing here sets `controlSize`, so this
///   is the regular 24, which is the box the Dart side built.
/// * It draws nothing through `cacheDisplay` on an unparented button, which is
///   why its artwork was confirmed in a window instead.
///
/// `NSBezelStyleHelpButton` is macOS 10.0, well under the plugin's 11.0 floor,
/// so nothing here needs an availability gate.
final class NativeHelpButtonView: TypedNativeControlPlatformView<HelpButtonProperties>,
  HelpButtonApi
{
  private let button = NSButton()

  /// Sends this button's events to the Dart widget that owns it.
  private lazy var events = HelpButtonEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    button.bezelStyle = .helpButton
    // A help button is a push, not a toggle: it has no state to carry, and
    // `momentaryPushIn` is what the bezel is drawn for.
    button.setButtonType(.momentaryPushIn)
    button.title = ""
    button.target = self
    button.action = #selector(handlePressed)
    container.install(button)
  }

  override func register() {
    HelpButtonApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    HelpButtonApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: HelpButtonProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: HelpButtonProperties) {
    // The accessibility label, and not `title`: a bezel style is free to draw
    // its title, and `NSBezelStyleDisclosure` does (#118). The help bezel's
    // "?" artwork happens to cover it, which is luck rather than a contract.
    button.setAccessibilityLabel(properties.label)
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

  @objc private func handlePressed() {
    events.onPressed { _ in }
  }
}
