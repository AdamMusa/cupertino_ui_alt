// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoSwitch` with a real `NSSwitch`.
///
/// `NSSwitch` exposes no colour customisation at all: it always uses the user's
/// system accent colour, which is the correct macOS behaviour and the reason a
/// native switch is worth having here.
///
/// So this view reads none of the three colours the struct carries, and that is
/// now safe to say plainly: `NativeCupertinoSwitch.fallbackReason` refuses a
/// switch that asked for any of them when `isAppKit`, so a colour never reaches
/// a Mac in the first place and the Flutter-painted switch draws it instead.
/// They stay on the wire because one struct serves both platforms and UIKit
/// honours all three.
///
/// An earlier version of this comment claimed `activeTrackColor` was "applied
/// as a layer tint" here. It never was, by any version of this file; the claim
/// survived four tranches of review and the colours were being dropped in
/// silence the whole time. See #62.
final class NativeSwitchView: TypedNativeControlPlatformView<SwitchProperties>, SwitchApi {
  private let switchControl = NSSwitch()

  /// Sends this switch's events to the Dart widget that owns it.
  private lazy var events = SwitchEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    switchControl.target = self
    switchControl.action = #selector(handleValueChanged)
    container.install(switchControl)
  }

  override func register() {
    SwitchApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    SwitchApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: SwitchProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: SwitchProperties) {
    if let value = properties.value {
      let desired: NSControl.StateValue = value ? .on : .off
      if switchControl.state != desired {
        switchControl.state = desired
      }
    }
    if let enabled = properties.enabled {
      switchControl.isEnabled = enabled
    }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      switchControl.userInterfaceLayoutDirection = direction
    }
  }

  @objc private func handleValueChanged() {
    events.onChanged(value: switchControl.state == .on) { _ in }
  }
}
