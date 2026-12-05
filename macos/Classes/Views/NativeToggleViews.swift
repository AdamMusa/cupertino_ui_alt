// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoCheckbox` with a real `NSButton` of the `.switch` button
/// type, which is AppKit's checkbox.
final class NativeCheckboxView: TypedNativeControlPlatformView<ToggleProperties>, ToggleApi {
  private let button = NSButton()

  /// Sends this checkbox's events to the Dart widget that owns it.
  private lazy var events = ToggleEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    button.setButtonType(.switch)
    // An empty title leaves just the box; CupertinoCheckbox has no label of
    // its own, and callers put one beside it.
    button.title = ""
    button.target = self
    button.action = #selector(handleStateChanged)
    container.install(button)
  }

  override func register() {
    ToggleApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    ToggleApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: ToggleProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: ToggleProperties) {
    if let tristate = properties.tristate {
      button.allowsMixedState = tristate
    }
    // `value` is the one field in the schema where nil is a value rather than
    // an absence: it is CupertinoCheckbox's tristate state, and nil is the
    // mixed state. A checkbox always has one of the three.
    let state: NSControl.StateValue
    if let value = properties.value {
      state = value ? .on : .off
    } else {
      state = .mixed
    }
    if button.state != state {
      button.state = state
    }
    if let enabled = properties.enabled {
      button.isEnabled = enabled
    }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(properties.textDirection) {
      button.userInterfaceLayoutDirection = direction
    }
  }

  @objc private func handleStateChanged() {
    // AppKit's three states map onto the tristate `bool?` CupertinoCheckbox
    // already speaks, so the mixed state crosses as nil rather than as the -1
    // `NSControl.StateValue` uses.
    let value: Bool?
    switch button.state {
    case .on: value = true
    case .mixed: value = nil
    default: value = false
    }
    events.onChanged(value: value) { _ in }
  }
}

/// Draws a `CupertinoRadio` with a real `NSButton` of the `.radio` button type.
///
/// Display-only by design: see `NativeCupertinoRadio` on the Dart side. The
/// button never becomes first responder and never receives a click, because
/// `RawRadio` owns the behaviour; this view exists so that what the user sees
/// is the system radio rather than a painted copy of one.
///
/// Shares `ToggleProperties` and `ToggleApi` with the checkbox: AppKit backs
/// both with `NSButton`, and the view type the factory was registered under is
/// what says which of the two this is.
final class NativeRadioView: TypedNativeControlPlatformView<ToggleProperties>, ToggleApi {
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

  override func register() {
    ToggleApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    ToggleApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: ToggleProperties) throws {
    apply(properties)
  }

  // No ToggleEvents: with no target/action there is nothing to report, and the
  // Dart side does not register a receiver for one either.

  override func apply(_ properties: ToggleProperties) {
    if let selected = properties.selected {
      let state: NSControl.StateValue = selected ? .on : .off
      if button.state != state {
        button.state = state
      }
    }
    if let enabled = properties.enabled {
      button.isEnabled = enabled
    }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(properties.textDirection) {
      button.userInterfaceLayoutDirection = direction
    }
  }
}
