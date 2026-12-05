// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// The Cupertino controls that have a real UIKit/AppKit backend in this
/// package.
///
/// Every value here names a widget whose visuals Flutter paints itself in
/// `package:cupertino_ui`, and which this package can instead render as the
/// corresponding system control. Widgets absent from this list have no single
/// native counterpart to embed — routes, transitions, sheets, list sections and
/// the text-selection toolbars are composed from Flutter primitives both
/// upstream and here.
enum CupertinoNativeControl {
  /// [CupertinoSwitch] -> `UISwitch` / `NSSwitch`.
  switchControl('cupertino_ui_alt/switch'),

  /// [CupertinoCheckbox] -> `NSButton` with `.switch` button type.
  ///
  /// macOS only. UIKit has no checkbox control: iOS expresses the same idea as
  /// a checkmark accessory in a list row, so there is nothing to embed. A
  /// `UIButton` dressed up with a checkmark image would be a Flutter-painted
  /// checkbox wearing a native class name, which is worse than the real
  /// Flutter one.
  checkbox('cupertino_ui_alt/checkbox'),

  /// [CupertinoRadio] -> `NSButton` with `.radio` button type.
  ///
  /// macOS only, for the same reason as [checkbox]: iOS has no radio control.
  radio('cupertino_ui_alt/radio'),

  /// [CupertinoSlider] -> `UISlider` / `NSSlider`.
  slider('cupertino_ui_alt/slider'),

  /// [CupertinoActivityIndicator] -> `UIActivityIndicatorView` /
  /// `NSProgressIndicator` in spinning style.
  activityIndicator('cupertino_ui_alt/activity_indicator'),

  /// [CupertinoLinearActivityIndicator] -> `UIProgressView` /
  /// `NSProgressIndicator` in bar style.
  linearActivityIndicator('cupertino_ui_alt/linear_activity_indicator'),

  /// [CupertinoSegmentedControl] -> `UISegmentedControl` /
  /// `NSSegmentedControl`.
  segmentedControl('cupertino_ui_alt/segmented_control'),

  /// [CupertinoSlidingSegmentedControl] -> `UISegmentedControl` /
  /// `NSSegmentedControl`.
  slidingSegmentedControl('cupertino_ui_alt/sliding_segmented_control'),

  /// [CupertinoButton] -> `UIButton` / `NSButton`.
  button('cupertino_ui_alt/button'),

  /// [CupertinoTextField] -> `UITextField` / `NSTextField`.
  textField('cupertino_ui_alt/text_field'),

  /// [CupertinoSearchTextField] -> `UISearchTextField` / `NSSearchField`.
  searchTextField('cupertino_ui_alt/search_text_field'),

  /// [CupertinoDatePicker] -> `UIDatePicker` / `NSDatePicker`.
  datePicker('cupertino_ui_alt/date_picker'),

  /// [CupertinoTimerPicker] -> `UIDatePicker` in countdown mode. macOS has no
  /// countdown-timer control, so this falls back to Dart there.
  timerPicker('cupertino_ui_alt/timer_picker'),

  /// [CupertinoPicker] -> `UIPickerView`. AppKit has no wheel picker, so this
  /// falls back to Dart on macOS.
  picker('cupertino_ui_alt/picker');

  const CupertinoNativeControl(this.viewType);

  /// The platform-view type name this control is registered under on both the
  /// iOS and macOS side of the plugin.
  final String viewType;
}
