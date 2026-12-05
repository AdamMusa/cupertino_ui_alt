// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoSwitch` with a real `UISwitch`.
///
/// The Dart side only routes a switch here when the configuration is one
/// `UISwitch` can express; anything else keeps the Flutter-painted
/// implementation. See `NativeCupertinoSwitch.fallbackReason`.
final class NativeSwitchView: NativeControlPlatformView {
  private let switchControl = UISwitch()

  override func build() {
    switchControl.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
    container.install(switchControl)
  }

  override func apply(properties: [String: Any]) {
    if let value = properties.bool("value"), value != switchControl.isOn {
      // Animate only when the change did not come from this control, so a user
      // toggle is not animated twice.
      switchControl.setOn(value, animated: !isEchoingOwnChange)
    }
    if let enabled = properties.bool("enabled") {
      switchControl.isEnabled = enabled
    }
    if properties.keys.contains("activeTrackColor") {
      switchControl.onTintColor = properties.color("activeTrackColor")
    }
    if properties.keys.contains("inactiveTrackColor") {
      // UISwitch.tintColor is the off-state track border.
      switchControl.tintColor = properties.color("inactiveTrackColor")
    }
    if properties.keys.contains("thumbColor") {
      switchControl.thumbTintColor = properties.color("thumbColor")
    }
    if properties.keys.contains("brightness") {
      container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
        properties["brightness"])
    }
    if properties.keys.contains("textDirection") {
      switchControl.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
        properties["textDirection"])
    }
  }

  /// True while applying the value the Dart side echoed back after our own
  /// `onChanged`, which must not re-animate the thumb.
  private var isEchoingOwnChange = false

  @objc private func handleValueChanged() {
    isEchoingOwnChange = true
    send("onChanged", switchControl.isOn)
    // Cleared on the next turn of the run loop, by which time the Dart
    // rebuild's setProperties has been applied.
    DispatchQueue.main.async { [weak self] in
      self?.isEchoingOwnChange = false
    }
  }
}
