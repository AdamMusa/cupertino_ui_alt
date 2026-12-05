// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoStepper` with a real `UIStepper`.
///
/// Every property the Dart widget has lands on this control, so a stepper
/// only ever falls back here on platform or test mode -- never on
/// configuration. See `NativeCupertinoStepper.fallbackReason`.
final class NativeStepperView: TypedNativeControlPlatformView<StepperProperties>, StepperApi {
  private let stepper = UIStepper()

  /// Sends this stepper's events to the Dart widget that owns it.
  private lazy var events = StepperEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    stepper.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
    // 94x32 whatever it is offered and whatever the Dynamic Type size, so
    // centred at that size inside the box Flutter gave the platform view --
    // which is the box the Dart side sized from the same metric.
    container.install(stepper)
  }

  override func register() {
    StepperApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    StepperApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: StepperProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: StepperProperties) {
    applyRange(properties)
    if let step = properties.stepValue {
      stepper.stepValue = step
    }
    if let wraps = properties.wraps {
      stepper.wraps = wraps
    }
    if let autorepeat = properties.autorepeat {
      stepper.autorepeat = autorepeat
    }
    if let continuous = properties.continuous {
      stepper.isContinuous = continuous
    }
    // Writing `value` sends no .valueChanged, so the value the Dart side
    // echoes back after our own event cannot come round again. The comparison
    // is only to leave the control untouched when nothing moved.
    if let value = properties.value, stepper.value != value {
      stepper.value = value
    }
    if let enabled = properties.enabled {
      stepper.isEnabled = enabled
    }
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    // A UIStepper is a horizontal control: UIKit puts the minus half on the
    // trailing side in a right-to-left layout.
    stepper.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  /// Moves the range without ever inverting it.
  ///
  /// `UIStepper` keeps `minimumValue < maximumValue` by coercing whichever end
  /// it was not given: raising the floor above the current ceiling drags the
  /// ceiling up to meet it, which would collapse a range that is on its way
  /// up. Raising the ceiling first avoids that. A null end means the Dart
  /// widget has no value there, so the control keeps the one it has.
  private func applyRange(_ properties: StepperProperties) {
    let minimum = properties.minimumValue ?? stepper.minimumValue
    let maximum = properties.maximumValue ?? stepper.maximumValue
    if minimum > stepper.maximumValue {
      stepper.maximumValue = maximum
      stepper.minimumValue = minimum
    } else {
      stepper.minimumValue = minimum
      stepper.maximumValue = maximum
    }
  }

  @objc private func handleValueChanged() {
    events.onChanged(value: stepper.value) { _ in }
  }
}
