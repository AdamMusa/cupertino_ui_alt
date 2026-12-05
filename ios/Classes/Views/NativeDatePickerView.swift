// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoDatePicker` and `CupertinoTimerPicker` with a real
/// `UIDatePicker`.
///
/// Forced to `.wheels`, which is the style `CupertinoDatePicker` imitates. The
/// newer `.compact` and `.inline` styles would be a different widget, and a
/// caller who wanted one did not ask for this.
///
/// The picker is uncontrolled, as the Flutter widget is. Every push carries the
/// whole struct, the value the picker started at included, so that value is
/// applied once and ignored from then on. Nothing else re-sets `date`, and a
/// rebuild therefore cannot move the wheels while they are being turned.
final class NativeDatePickerView: TypedNativeControlPlatformView<DatePickerProperties>,
  DatePickerApi
{
  private let picker = UIDatePicker()

  /// Reports a turn of the wheels to the Dart widget that owns them.
  private lazy var events = DatePickerEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    picker.preferredDatePickerStyle = .wheels
    picker.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
    container.install(picker, fillsContainer: true)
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
    // The mode decides how the initial value is read, so it goes first.
    if let mode = properties.mode {
      picker.datePickerMode = Self.mode(mode)
    }
    picker.locale = properties.locale.map(Locale.init(identifier:))
    if let interval = properties.minuteInterval {
      picker.minuteInterval = Int(interval)
    }
    // Set the bounds before the value, or UIDatePicker clamps the value to the
    // old range on the way in.
    picker.minimumDate = Self.date(properties.minimumDate)
    picker.maximumDate = Self.date(properties.maximumDate)
    if !hasAppliedInitialValue {
      hasAppliedInitialValue = true
      applyInitialValue(properties)
    }
    picker.backgroundColor = ColorCodec.color(properties.backgroundColor)
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    picker.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  /// Whether the initial value has been applied.
  ///
  /// The whole struct arrives on every push, so `initialMilliseconds` is here
  /// each time even though it never changes. This is what keeps a later push
  /// from re-setting the wheels under the user's finger.
  private var hasAppliedInitialValue = false

  private func applyInitialValue(_ properties: DatePickerProperties) {
    guard let millis = properties.initialMilliseconds else { return }
    if picker.datePickerMode == .countDownTimer {
      // A countdown is a duration, not an instant, and UIDatePicker measures
      // it in seconds.
      picker.countDownDuration = TimeInterval(Double(millis) / 1000.0)
    } else {
      picker.date = Date(timeIntervalSince1970: Double(millis) / 1000.0)
    }
  }

  private static func mode(_ mode: NativeDatePickerMode) -> UIDatePicker.Mode {
    switch mode {
    case .time: return .time
    case .date: return .date
    case .dateAndTime: return .dateAndTime
    case .countDownTimer: return .countDownTimer
    }
  }

  private static func date(_ millis: Int64?) -> Date? {
    guard let millis else { return nil }
    return Date(timeIntervalSince1970: Double(millis) / 1000.0)
  }

  @objc private func handleValueChanged() {
    if picker.datePickerMode == .countDownTimer {
      events.onChanged(milliseconds: Int64(picker.countDownDuration * 1000.0)) { _ in }
    } else {
      events.onChanged(milliseconds: Int64(picker.date.timeIntervalSince1970 * 1000.0)) { _ in }
    }
  }
}
