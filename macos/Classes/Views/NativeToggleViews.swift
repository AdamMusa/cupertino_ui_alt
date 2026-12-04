// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoCheckbox` with a real `NSButton` of the `.switch` button
/// type, which is AppKit's checkbox.
final class NativeCheckboxView: NativeControlPlatformView {
  private let button = NSButton()

  override func build() {
    button.setButtonType(.switch)
    // An empty title leaves just the box; CupertinoCheckbox has no label of
    // its own, and callers put one beside it.
    button.title = ""
    button.target = self
    button.action = #selector(handleStateChanged)
    container.install(button)
  }

  override func apply(properties: [String: Any]) {
    if let tristate = properties.bool("tristate") {
      button.allowsMixedState = tristate
    }
    if let value = properties.int("value") {
      // 1 on, 0 off, -1 mixed -- the same encoding NSControl.StateValue uses,
      // which is why the Dart side sends these integers rather than a bool?.
      let state: NSControl.StateValue =
        switch value {
        case 1: .on
        case -1: .mixed
        default: .off
        }
      if button.state != state {
        button.state = state
      }
    }
    if let enabled = properties.bool("enabled") {
      button.isEnabled = enabled
    }
    if properties.keys.contains("brightness") {
      container.appearance = BrightnessCodec.appearance(properties["brightness"])
    }
    if properties.keys.contains("textDirection"),
      let direction = TextDirectionCodec.userInterfaceLayoutDirection(properties["textDirection"])
    {
      button.userInterfaceLayoutDirection = direction
    }
  }

  @objc private func handleStateChanged() {
    let value: Int =
      switch button.state {
      case .on: 1
      case .mixed: -1
      default: 0
      }
    send("onChanged", value)
  }
}

/// Draws a `CupertinoRadio` with a real `NSButton` of the `.radio` button type.
///
/// Display-only by design: see `NativeCupertinoRadio` on the Dart side. The
/// button never becomes first responder and never receives a click, because
/// `RawRadio` owns the behaviour; this view exists so that what the user sees
/// is the system radio rather than a painted copy of one.
final class NativeRadioView: NativeControlPlatformView {
  private let button = NSButton()

  override func build() {
    button.setButtonType(.radio)
    button.title = ""
    // No target/action: clicks belong to Flutter. Refusing first responder
    // keeps AppKit from drawing a focus ring that competes with Flutter's own
    // focus handling.
    button.refusesFirstResponder = true
    container.install(button)
  }

  override func apply(properties: [String: Any]) {
    if let selected = properties.bool("selected") {
      let state: NSControl.StateValue = selected ? .on : .off
      if button.state != state {
        button.state = state
      }
    }
    if let enabled = properties.bool("enabled") {
      button.isEnabled = enabled
    }
    if properties.keys.contains("brightness") {
      container.appearance = BrightnessCodec.appearance(properties["brightness"])
    }
    if properties.keys.contains("textDirection"),
      let direction = TextDirectionCodec.userInterfaceLayoutDirection(properties["textDirection"])
    {
      button.userInterfaceLayoutDirection = direction
    }
  }
}
