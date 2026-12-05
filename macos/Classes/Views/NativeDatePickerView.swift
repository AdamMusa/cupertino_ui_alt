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
final class NativeDatePickerView: TypedNativeControlPlatformView<DatePickerProperties>,
  DatePickerApi
{
  private let picker = NSDatePicker()

  /// Reports a change to the Dart widget that owns this picker.
  private lazy var events = DatePickerEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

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

  override func register() {
    DatePickerApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    DatePickerApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: DatePickerProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: DatePickerProperties) {
    if let mode = properties.mode {
      picker.datePickerElements = Self.elements(mode)
    }
    picker.locale = properties.locale.map(Locale.init(identifier:)) ?? .current
    picker.minDate = Self.date(properties.minimumDate)
    picker.maxDate = Self.date(properties.maximumDate)
    if !hasAppliedInitialValue {
      hasAppliedInitialValue = true
      if let date = Self.date(properties.initialMilliseconds) {
        picker.dateValue = date
      }
    }
    // Only when the Dart side named a colour: NSDatePicker draws its own
    // background otherwise, and clearing it would leave the field blank.
    if let color = ColorCodec.color(properties.backgroundColor) {
      picker.backgroundColor = color
    }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      picker.userInterfaceLayoutDirection = direction
    }
  }

  /// Whether the initial value has been applied.
  ///
  /// The whole struct arrives on every push, so `initialMilliseconds` is here
  /// each time even though it never changes. This is what keeps a later push
  /// from re-setting a field the user is in the middle of editing.
  private var hasAppliedInitialValue = false

  private static func elements(_ mode: NativeDatePickerMode) -> NSDatePicker.ElementFlags {
    switch mode {
    case .time: return [.hourMinute]
    case .date: return [.yearMonthDay]
    // NSDatePicker has no countdown mode, so a CupertinoTimerPicker never
    // reaches here — its view type is not registered on macOS at all. A date
    // beside a time is the nearest thing to show if one ever did.
    case .dateAndTime, .countDownTimer: return [.yearMonthDay, .hourMinute]
    }
  }

  private static func date(_ millis: Int64?) -> Date? {
    guard let millis else { return nil }
    return Date(timeIntervalSince1970: Double(millis) / 1000.0)
  }

  @objc private func handleValueChanged() {
    events.onChanged(milliseconds: Int64(picker.dateValue.timeIntervalSince1970 * 1000.0)) {
      _ in
    }
  }
}
