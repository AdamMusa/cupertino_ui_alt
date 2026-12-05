// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoDatePicker` with a real `NSDatePicker`.
///
/// This is the one backend that deliberately changes how the widget looks, and
/// it is the clearest case for the package existing. AppKit has no wheel
/// picker, because a Mac does not use one: a date on macOS is a stepper field,
/// or a calendar. Drawing an iPhone wheel in a Mac window is the thing a
/// faithful port gets wrong, so `.textFieldAndStepper` is used here and the
/// control sits at its own height inside whatever box Flutter gave it.
///
/// There is no countdown mode in AppKit, so `CupertinoTimerPicker` keeps its
/// Flutter-painted wheels on macOS. See
/// `CupertinoNativeBackend.supportedControls`.
final class NativeDatePickerView: NativeControlPlatformView {
  private let picker = NSDatePicker()

  override func build() {
    picker.datePickerStyle = .textFieldAndStepper
    picker.isBordered = true
    picker.drawsBackground = true
    picker.target = self
    picker.action = #selector(handleValueChanged)
    // Centred rather than stretched: an NSDatePicker has one right height, and
    // filling a 216pt box with it would look like a bug.
    container.install(picker)
  }

  override func apply(properties: [String: Any]) {
    if let mode = properties.string("mode") {
      picker.datePickerElements = Self.elements(mode)
    }
    if properties.keys.contains("locale") {
      picker.locale = properties.string("locale").map(Locale.init(identifier:)) ?? .current
    }
    if properties.keys.contains("minimumDate") {
      picker.minDate = Self.date(properties["minimumDate"])
    }
    if properties.keys.contains("maximumDate") {
      picker.maxDate = Self.date(properties["maximumDate"])
    }
    if properties.keys.contains("initialMilliseconds"), !hasAppliedInitialValue {
      hasAppliedInitialValue = true
      if let date = Self.date(properties["initialMilliseconds"]) {
        picker.dateValue = date
      }
    }
    if properties.keys.contains("backgroundColor") {
      if let color = properties.color("backgroundColor") {
        picker.backgroundColor = color
      }
    }
    if properties.keys.contains("brightness") {
      container.appearance = BrightnessCodec.appearance(properties["brightness"])
    }
    if properties.keys.contains("textDirection"),
      let direction = TextDirectionCodec.userInterfaceLayoutDirection(
        properties["textDirection"])
    {
      picker.userInterfaceLayoutDirection = direction
    }
  }

  private var hasAppliedInitialValue = false

  private static func elements(_ raw: String) -> NSDatePicker.ElementFlags {
    switch raw {
    case "time": return [.hourMinute]
    case "date": return [.yearMonthDay]
    default: return [.yearMonthDay, .hourMinute]
    }
  }

  private static func date(_ raw: Any?) -> Date? {
    guard let millis = raw as? NSNumber else { return nil }
    return Date(timeIntervalSince1970: millis.doubleValue / 1000.0)
  }

  @objc private func handleValueChanged() {
    send("onChanged", Int(picker.dateValue.timeIntervalSince1970 * 1000.0))
  }
}
