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

  /// [CupertinoSlidingSegmentedControl] -> `UISegmentedControl` /
  /// `NSSegmentedControl`.
  ///
  /// Declared but not yet backed, and absent from
  /// [CupertinoNativeBackend.supportedControls]. The control itself maps
  /// exactly, but its size does not: upstream measures every segment, takes
  /// the widest, and lays all of them out to that width in a custom render
  /// object. A platform view has no intrinsic size, so embedding one would
  /// make the control fill its parent instead -- a layout change, which this
  /// package does not make.
  ///
  /// There is no entry for [CupertinoSegmentedControl] at all. iOS 13
  /// redesigned `UISegmentedControl` into the sliding style, so the bordered
  /// look that widget draws is not something any current system control can
  /// produce; a `UISegmentedControl` put in its place would be a different
  /// widget wearing its name.
  slidingSegmentedControl('cupertino_ui_alt/sliding_segmented_control'),

  /// [CupertinoButton] -> `UIButton` / `NSButton`.
  button('cupertino_ui_alt/button'),

  /// [CupertinoTextField] -> `UITextField` / `NSTextField`.
  ///
  /// Declared but not yet backed, and absent from
  /// [CupertinoNativeBackend.supportedControls]. A text field is the one
  /// control where the Flutter widget is not just a painter: it owns an
  /// editing value, a selection, a composing range, formatters and an
  /// autofill contract, all of which a native field would have to agree with
  /// on every keystroke. Shipping half of that is worse than shipping none.
  textField('cupertino_ui_alt/text_field'),

  /// [CupertinoSearchTextField] -> `UISearchTextField` / `NSSearchField`.
  ///
  /// Declared but not yet backed, for the same reason as [textField], which
  /// it is built on.
  searchTextField('cupertino_ui_alt/search_text_field'),

  /// [CupertinoDatePicker] -> `UIDatePicker` / `NSDatePicker`.
  datePicker('cupertino_ui_alt/date_picker'),

  /// [CupertinoTimerPicker] -> `UIDatePicker` in countdown mode. macOS has no
  /// countdown-timer control, so this falls back to Dart there.
  timerPicker('cupertino_ui_alt/timer_picker'),

  /// [CupertinoPicker] -> `UIPickerView`.
  ///
  /// Declared but not yet backed, and absent from
  /// [CupertinoNativeBackend.supportedControls]. Two things stand in the way,
  /// and neither is a matter of effort: a [CupertinoPicker] shows arbitrary
  /// widgets from a `ListWheelChildDelegate`, where a `UIPickerView` shows
  /// strings; and it is driven and observed through a
  /// `FixedExtentScrollController`, which nothing native can be attached to.
  ///
  /// [CupertinoDatePicker] and [CupertinoTimerPicker], which are the pickers
  /// an app usually reaches for, do have backends -- see [datePicker] and
  /// [timerPicker].
  picker('cupertino_ui_alt/picker'),

  /// [CupertinoIcon] -> an SF Symbol in a `UIImageView` / `NSImageView`.
  icon('cupertino_ui_alt/icon'),

  /// [CupertinoTabBar] -> `UITabBar`.
  ///
  /// iOS only. A Mac app has no bottom tab bar: the same navigation lives in a
  /// toolbar or a sidebar, so AppKit has no control to embed.
  tabBar('cupertino_ui_alt/tab_bar'),

  /// The blur behind a bar, a sidebar or a sheet ->
  /// `UIVisualEffectView` / `NSVisualEffectView`.
  ///
  /// Not a control: this replaces the [BackdropFilter] upstream runs under a
  /// translucent bar, leaving the Flutter subtree above it untouched.
  barMaterial('cupertino_ui_alt/bar_material');

  const CupertinoNativeControl(this.viewType);

  /// The platform-view type name this control is registered under on both the
  /// iOS and macOS side of the plugin.
  final String viewType;
}
