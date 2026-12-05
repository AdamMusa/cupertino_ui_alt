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
/// The picker is uncontrolled, as the Flutter widget is: the initial value
/// arrives once as a creation parameter and later pushes carry only the range.
/// Nothing re-sets `date`, so a rebuild cannot move the wheels while they are
/// being turned.
final class NativeDatePickerView: NativeControlPlatformView {
  private let picker = UIDatePicker()

  override func build() {
    picker.preferredDatePickerStyle = .wheels
    picker.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
    container.install(picker, fillsContainer: true)
  }

  override func apply(properties: [String: Any]) {
    // The mode decides how the initial value is read, so it goes first.
    if let mode = properties.string("mode") {
      picker.datePickerMode = Self.mode(mode)
    }
    if properties.keys.contains("locale") {
      picker.locale = properties.string("locale").map(Locale.init(identifier:))
    }
    if let interval = properties.int("minuteInterval") {
      picker.minuteInterval = interval
    }
    // Set the bounds before the value, or UIDatePicker clamps the value to the
    // old range on the way in.
    if properties.keys.contains("minimumDate") {
      picker.minimumDate = Self.date(properties["minimumDate"])
    }
    if properties.keys.contains("maximumDate") {
      picker.maximumDate = Self.date(properties["maximumDate"])
    }
    if properties.keys.contains("initialMilliseconds"), !hasAppliedInitialValue {
      hasAppliedInitialValue = true
      applyInitialValue()
    }
    if properties.keys.contains("backgroundColor") {
      picker.backgroundColor = properties.color("backgroundColor")
    }
    if properties.keys.contains("brightness") {
      container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
        properties["brightness"])
    }
    if properties.keys.contains("textDirection") {
      picker.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
        properties["textDirection"])
    }
  }

  /// Whether the initial value has been applied.
  ///
  /// Guarded rather than trusted to the Dart diff: the Dart side already keeps
  /// the value out of later pushes, and this makes a mistake there harmless
  /// instead of a wheel that jumps.
  private var hasAppliedInitialValue = false

  private func applyInitialValue() {
    guard let millis = properties["initialMilliseconds"] as? NSNumber else { return }
    if picker.datePickerMode == .countDownTimer {
      // A countdown is a duration, not an instant, and UIDatePicker measures
      // it in seconds.
      picker.countDownDuration = TimeInterval(millis.doubleValue / 1000.0)
    } else {
      picker.date = Date(timeIntervalSince1970: millis.doubleValue / 1000.0)
    }
  }

  private static func mode(_ raw: String) -> UIDatePicker.Mode {
    switch raw {
    case "time": return .time
    case "date": return .date
    case "dateAndTime": return .dateAndTime
    case "countDownTimer": return .countDownTimer
    default: return .dateAndTime
    }
  }

  private static func date(_ raw: Any?) -> Date? {
    guard let millis = raw as? NSNumber else { return nil }
    return Date(timeIntervalSince1970: millis.doubleValue / 1000.0)
  }

  @objc private func handleValueChanged() {
    if picker.datePickerMode == .countDownTimer {
      send("onChanged", Int(picker.countDownDuration * 1000.0))
    } else {
      send("onChanged", Int(picker.date.timeIntervalSince1970 * 1000.0))
    }
  }
}
