// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoSwitch` with a real `UISwitch`.
///
/// The Dart side only routes a switch here when the configuration is one
/// `UISwitch` can express; anything else keeps the Flutter-painted
/// implementation. See `NativeCupertinoSwitch.fallbackReason`.
final class NativeSwitchView: TypedNativeControlPlatformView<SwitchProperties>, SwitchApi {
  private let switchControl = UISwitch()

  /// Sends this switch's events to the Dart widget that owns it.
  private lazy var events = SwitchEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    switchControl.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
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
    if let value = properties.value, value != switchControl.isOn {
      // Animate only when the change did not come from this control, so a user
      // toggle is not animated twice.
      switchControl.setOn(value, animated: !isEchoingOwnChange)
    }
    if let enabled = properties.enabled {
      switchControl.isEnabled = enabled
    }
    switchControl.onTintColor = ColorCodec.color(properties.activeTrackColor)
    // UISwitch.tintColor is the off-state track border.
    switchControl.tintColor = ColorCodec.color(properties.inactiveTrackColor)
    switchControl.thumbTintColor = ColorCodec.color(properties.thumbColor)
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    switchControl.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  /// True while applying the value the Dart side echoed back after our own
  /// `onChanged`, which must not re-animate the thumb.
  private var isEchoingOwnChange = false

  @objc private func handleValueChanged() {
    isEchoingOwnChange = true
    events.onChanged(value: switchControl.isOn) { _ in }
    // Cleared on the next turn of the run loop, by which time the Dart
    // rebuild's property push has been applied.
    DispatchQueue.main.async { [weak self] in
      self?.isEchoingOwnChange = false
    }
  }
}
