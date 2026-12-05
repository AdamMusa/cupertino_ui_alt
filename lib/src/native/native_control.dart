// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// The Cupertino controls that have a real UIKit/AppKit backend in this
/// package.
///
/// Every value here names a widget whose visuals Flutter paints itself in
/// `package:cupertino_ui`, and which this package instead renders as the
/// corresponding system control. Routes, transitions, list sections, form
/// rows, scaffolds and the text-selection toolbars are composed from Flutter
/// primitives both upstream and here, so they are not controls and are not
/// listed.
///
/// Four widgets *are* controls, are painted, and still have no entry. Each is
/// a structural limit rather than work not yet done, and each is worth stating
/// plainly:
///
///  * [CupertinoContextMenu]. Its defining feature is the caller's own widget
///    zoomed and blurred into a preview. A `UIContextMenuInteraction` takes
///    its preview from a `UIView` or a `UIViewController`, and a Flutter
///    widget is neither — it is painted into Flutter's own layer, which UIKit
///    cannot snapshot through a platform view. Pushing a bitmap of the child
///    down on every frame so UIKit had something to show would be slower than
///    upstream's path and a frame behind it, so the painted menu stays.
///  * [CupertinoScrollbar] and [CupertinoSliverRefreshControl]. A scroll
///    indicator belongs to a `UIScrollView` and a refresh control is attached
///    to one; here the thing being scrolled is a Flutter [Scrollable], and
///    there is no `UIScrollView` anywhere to decorate. The native control is
///    not missing — it has nothing to attach to.
///  * [CupertinoSheetRoute]. `UISheetPresentationController` presents a native
///    view controller, and the sheet's content is a Flutter subtree. Hosting
///    it would need a second `FlutterViewController` inside the sheet, which
///    is a different architecture, not a backend. There is also nothing to
///    gain: the route paints no blur of its own, only a dimming overlay and
///    the system background, so there is no material here to replace the way
///    there is behind a navigation bar.
///
/// [CupertinoMenuAnchor] has a native menu too, but not through this enum: a
/// menu is popped up at a point rather than embedded, so it goes through
/// `CupertinoNativeMenuChannel`. Alerts are the same, through
/// `CupertinoNativeAlertChannel`.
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
  /// The control maps exactly; its size is taken from upstream's own render
  /// object, laid out and not painted, so the native control occupies the box
  /// the widest segment produced. See `NativeMeasuredView`.
  slidingSegmentedControl('cupertino_ui_alt/sliding_segmented_control'),

  /// [CupertinoSegmentedControl] -> `UISegmentedControl` /
  /// `NSSegmentedControl` in its bordered style.
  ///
  /// AppKit still draws the bordered look this widget was named for, so macOS
  /// gets it from `NSSegmentedControl.roundRect`. UIKit does not: iOS 13
  /// replaced the bordered style outright and left `UISegmentedControl` no way
  /// back to it, so on iOS this renders as the current system segmented
  /// control. That is what iOS shows any app that asks for one, which is the
  /// answer this package gives everywhere else too.
  segmentedControl('cupertino_ui_alt/segmented_control'),

  /// [CupertinoButton] -> `UIButton` / `NSButton`.
  button('cupertino_ui_alt/button'),

  /// [CupertinoTextField] -> `UITextField` / `NSTextField`.
  ///
  /// The system field owns the editing — the caret, the selection, the
  /// keyboard, the edit menu, dictation, the magnifier, handwriting and the
  /// password manager's AutoFill sheet — while the [TextEditingController] and
  /// the [FocusNode] stay exactly what they are upstream. The one thing that
  /// cannot cross is a `TextInputFormatter`: `UITextField` decides whether to
  /// accept an edit synchronously and nothing can run Dart there, so a field
  /// with formatters keeps upstream's [EditableText]. See
  /// `NativeCupertinoTextField`.
  textField('cupertino_ui_alt/text_field'),

  /// [CupertinoSearchTextField] -> `UISearchTextField` / `NSSearchField`.
  ///
  /// Same editing contract as [textField], wearing the system's search
  /// chrome: the magnifier glyph, the rounded fill and the clear button come
  /// with the class rather than from this package.
  searchTextField('cupertino_ui_alt/search_text_field'),

  /// [CupertinoDatePicker] -> `UIDatePicker` / `NSDatePicker`.
  datePicker('cupertino_ui_alt/date_picker'),

  /// [CupertinoTimerPicker] -> `UIDatePicker` in countdown mode. macOS has no
  /// countdown-timer control, so this falls back to Dart there.
  timerPicker('cupertino_ui_alt/timer_picker'),

  /// [CupertinoPicker] -> `UIPickerView`. iOS only: AppKit has no wheel
  /// picker.
  ///
  /// A `UIPickerView` holds strings, so a picker whose rows are arbitrary
  /// widgets keeps the painter. The `FixedExtentScrollController` a caller may
  /// hold keeps working either way: upstream's wheel stays in the tree, laid
  /// out and unpainted, with the controller still attached to it, and the
  /// native wheel drives it. See `NativeCupertinoPicker`.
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
