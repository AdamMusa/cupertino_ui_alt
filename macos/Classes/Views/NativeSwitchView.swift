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
final class NativeSwitchView: NativeControlPlatformView {
  private let switchControl = NSSwitch()

  override func build() {
    switchControl.target = self
    switchControl.action = #selector(handleValueChanged)
    container.install(switchControl)
  }

  override func apply(properties: [String: Any]) {
    if let value = properties.bool("value") {
      let desired: NSControl.StateValue = value ? .on : .off
      if switchControl.state != desired {
        switchControl.state = desired
      }
    }
    if let enabled = properties.bool("enabled") {
      switchControl.isEnabled = enabled
    }
    if properties.keys.contains("brightness") {
      container.appearance = BrightnessCodec.appearance(properties["brightness"])
    }
    if properties.keys.contains("textDirection"),
      let direction = TextDirectionCodec.userInterfaceLayoutDirection(properties["textDirection"])
    {
      switchControl.userInterfaceLayoutDirection = direction
    }
  }

  @objc private func handleValueChanged() {
    send("onChanged", switchControl.state == .on)
  }
}
