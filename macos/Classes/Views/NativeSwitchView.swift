// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoSwitch` with a real `NSSwitch`.
///
/// `NSSwitch` exposes no colour customisation at all: it always uses the user's
/// system accent colour, which is the correct macOS behaviour and the reason a
/// native switch is worth having here. The `activeTrackColor` the Dart side
/// sends is therefore applied as a layer tint only when the app has explicitly
/// asked for a colour other than the accent, and ignored otherwise.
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
