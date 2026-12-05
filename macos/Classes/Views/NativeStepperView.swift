// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoStepper` with a real `NSStepper`.
///
/// `StepperProperties.continuous` is the one field with nothing to land on:
/// an `NSStepper` being held reports every step it passes through, and
/// neither `NSStepper` nor `NSStepperCell` nor `NSControl` documents a way to
/// stop it. So nothing here reads that field -- a stepper asked for
/// `continuous: false` never reaches this class, because the Dart side keeps
/// its painted halves instead. See `NativeCupertinoStepper.fallbackReason`.
final class NativeStepperView: TypedNativeControlPlatformView<StepperProperties>, StepperApi {
  private let stepper = NSStepper()

  /// Sends this stepper's events to the Dart widget that owns it.
  private lazy var events = StepperEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    stepper.target = self
    stepper.action = #selector(handleValueChanged)
    // An NSStepper is 20x24 and draws its cell centred in whatever frame it
    // is given, so stretching it across the Flutter box would gain nothing
    // and claim otherwise. It is centred at its own size, in the box the Dart
    // side sized from UIStepper's metric.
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
      stepper.increment = step
    }
    if let wraps = properties.wraps {
      stepper.valueWraps = wraps
    }
    if let autorepeat = properties.autorepeat {
      stepper.autorepeat = autorepeat
    }
    // Writing `doubleValue` sends no action, so the value the Dart side
    // echoes back after our own event cannot come round again. The comparison
    // is only to leave the control untouched when nothing moved.
    if let value = properties.value, stepper.doubleValue != value {
      stepper.doubleValue = value
    }
    if let enabled = properties.enabled {
      stepper.isEnabled = enabled
    }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    // The two arrows are stacked vertically and AppKit does not mirror them,
    // so this only reaches the control's accessibility and any layout it does
    // on its own behalf.
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      stepper.userInterfaceLayoutDirection = direction
    }
  }

  /// Moves the range without ever inverting it.
  ///
  /// `NSStepper` applies each end as given: raising the floor above the
  /// current ceiling leaves `minValue > maxValue`, and the stepper is dead
  /// until the ceiling catches up. Raising the ceiling first avoids that. A
  /// null end means the Dart widget has no value there, so the control keeps
  /// the one it has -- which is also how an `NSStepper`'s own defaults (a 0 to
  /// 59 range) stay out of the way: the Dart widget always sends both ends.
  private func applyRange(_ properties: StepperProperties) {
    let minimum = properties.minimumValue ?? stepper.minValue
    let maximum = properties.maximumValue ?? stepper.maxValue
    if minimum > stepper.maxValue {
      stepper.maxValue = maximum
      stepper.minValue = minimum
    } else {
      stepper.minValue = minimum
      stepper.maxValue = maximum
    }
  }

  @objc private func handleValueChanged() {
    events.onChanged(value: stepper.doubleValue) { _ in }
  }
}
