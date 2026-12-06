// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';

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
/// An Apple OS version, as reported by the system the app is running on.
///
/// Used to say which system version a control's backend needs. A control is
/// compiled against the newest SDK and gated with `@available` on the native
/// side; this is the matching question on the Dart side, asked before the
/// widget decides between the system control and the Flutter painter.
@immutable
final class CupertinoOSVersion implements Comparable<CupertinoOSVersion> {
  /// Creates a version. [minor] and [patch] default to zero, so
  /// `CupertinoOSVersion(17)` means "iOS 17 or later".
  const CupertinoOSVersion(this.major, [this.minor = 0, this.patch = 0]);

  /// The major version. 17 in 17.4.1.
  final int major;

  /// The minor version. 4 in 17.4.1.
  final int minor;

  /// The patch version. 1 in 17.4.1.
  final int patch;

  @override
  int compareTo(CupertinoOSVersion other) {
    if (major != other.major) {
      return major.compareTo(other.major);
    }
    if (minor != other.minor) {
      return minor.compareTo(other.minor);
    }
    return patch.compareTo(other.patch);
  }

  /// Whether this version is the same as or newer than [other].
  bool operator >=(CupertinoOSVersion other) => compareTo(other) >= 0;

  /// Whether this version is older than [other].
  bool operator <(CupertinoOSVersion other) => compareTo(other) < 0;

  @override
  bool operator ==(Object other) {
    return other is CupertinoOSVersion &&
        other.major == major &&
        other.minor == minor &&
        other.patch == patch;
  }

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}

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

  /// [CupertinoStepper] -> `UIStepper` / `NSStepper`.
  stepper('cupertino_ui_alt/stepper'),

  /// [CupertinoPageControl] -> `UIPageControl`.
  ///
  /// iOS only. AppKit has no page control: a Mac does not page through
  /// content with dots, so there is nothing to embed, and the widget keeps
  /// its Flutter-painted dots there.
  pageControl('cupertino_ui_alt/page_control'),

  /// [CupertinoColorWell] -> `UIColorWell` / `NSColorWell`.
  ///
  /// The well is the control; the picker it opens is the system's own
  /// (`UIColorPickerViewController`, `NSColorPanel`) and this package never
  /// draws it.
  colorWell('cupertino_ui_alt/color_well'),

  /// [CupertinoPopUpButton] -> `NSPopUpButton`, and on iOS a `UIButton`
  /// carrying a real `UIMenu`.
  ///
  /// This is the one place UIKit will give this package a system menu. #21
  /// established that UIKit cannot pop a menu up at a *rectangle*, which is
  /// why [CupertinoMenuAnchor] keeps its painted menu on iOS — but a menu
  /// belongs to a *control*, and `showsMenuAsPrimaryAction` on a `UIButton`
  /// presents a genuine `UIMenu`.
  popUpButton('cupertino_ui_alt/pop_up_button'),

  /// [CupertinoComboButton] -> `NSComboButton`.
  ///
  /// macOS 13 and later, and macOS only. A split button is a primary action
  /// *and* a menu; UIKit has no such control. `UIButton` can hold a `UIMenu`,
  /// but `showsMenuAsPrimaryAction` is all-or-nothing — setting it means the
  /// primary action never fires, which is the unified style and nothing else.
  /// On iOS, and on macOS before 13, [CupertinoComboButton] composes the two
  /// halves itself and says so.
  comboButton(
    'cupertino_ui_alt/combo_button',
    minimumMacOS: CupertinoOSVersion(13),
  ),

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

  /// [CupertinoToolbar] -> `UIToolbar`.
  ///
  /// iOS only. A Mac's toolbar is `NSToolbar`, which belongs to a window
  /// rather than to a view and cannot be embedded in one, so it is a project
  /// of its own (#28) rather than this control's macOS half.
  toolbar('cupertino_ui_alt/toolbar'),

  /// [CupertinoSearchBar] -> `UISearchBar`.
  ///
  /// iOS only, and not the same thing as [searchTextField]: a `UISearchBar` is
  /// the whole bar — the field, the cancel button and the scope bar — where
  /// `UISearchTextField` is the field alone. AppKit has no equivalent of the
  /// bar; a Mac puts an `NSSearchField` in a toolbar, which is
  /// [searchTextField] and `NSToolbar`.
  searchBar('cupertino_ui_alt/search_bar'),

  /// [CupertinoPasteButton] -> `UIPasteControl`.
  ///
  /// iOS 16 and later, and iOS only. The control is the whole point: tapping a
  /// `UIPasteControl` is itself the user's consent, so the paste arrives
  /// without the system's "Allow Paste?" banner. Nothing this package could
  /// draw would have that property, which is why there is no painted
  /// equivalent worth the name — the fallback is an ordinary button that
  /// reads the pasteboard and takes the banner.
  pasteControl(
    'cupertino_ui_alt/paste_control',
    minimumIOS: CupertinoOSVersion(16),
  ),

  /// [CupertinoContentUnavailableView] -> `UIContentUnavailableView`.
  ///
  /// iOS 17 and later, and iOS only. The system's own empty, loading and
  /// no-results presentations, with the wording, metrics and symbol UIKit
  /// gives them rather than this package's guess at them. AppKit has no
  /// counterpart.
  contentUnavailableView(
    'cupertino_ui_alt/content_unavailable_view',
    minimumIOS: CupertinoOSVersion(17),
  ),

  /// [CupertinoComboBox] -> `NSComboBox`.
  ///
  /// macOS only. A text field that is also a list, and the user may type a
  /// value the list does not hold. UIKit has no combo box at all: an iOS field
  /// with suggestions is a search field over a table, which is a screen rather
  /// than a control, so iOS composes one.
  comboBox('cupertino_ui_alt/combo_box'),

  /// [CupertinoTokenField] -> `NSTokenField`.
  ///
  /// macOS only. Typed text becomes discrete tokens on a delimiter, each one a
  /// deletable object rather than a run of characters.
  tokenField('cupertino_ui_alt/token_field'),

  /// [CupertinoPathControl] -> `NSPathControl`.
  ///
  /// macOS only. A file-system path drawn as clickable components, with the
  /// Finder's own icons and the system's truncation.
  pathControl('cupertino_ui_alt/path_control'),

  /// [CupertinoLevelIndicator] -> `NSLevelIndicator`.
  ///
  /// macOS only. Rating, capacity and relevancy in one control, with the
  /// warning and critical thresholds AppKit colours for itself.
  levelIndicator('cupertino_ui_alt/level_indicator'),

  /// [CupertinoBox] -> `NSBox`.
  ///
  /// macOS only, and the one entry here that renders *behind* the caller's
  /// content rather than being the content: a grouping box contains things, and
  /// a platform view cannot be the parent of a Flutter subtree. UIKit has no
  /// grouping box at all, so iOS keeps the painted look.
  box('cupertino_ui_alt/box'),

  /// [CupertinoHelpButton] -> `NSButton` at `NSBezelStyleHelpButton`.
  ///
  /// macOS only. The circled question mark a Mac puts in the corner of a sheet.
  /// There is no help-button class: it is a bezel style, which is why this
  /// needs no SwiftUI host. UIKit has no counterpart, so iOS draws the circle
  /// itself.
  helpButton('cupertino_ui_alt/help_button'),

  /// [CupertinoDisclosureButton] -> `NSButton` at `NSBezelStyleDisclosure` or
  /// `NSBezelStylePushDisclosure`.
  ///
  /// macOS only. The chevron that opens a section, which AppKit turns under
  /// the user's finger rather than a frame later. Another bezel style, and
  /// again no counterpart in UIKit.
  disclosureButton('cupertino_ui_alt/disclosure_button'),

  /// [CupertinoScrubber] -> `NSScrubber`.
  ///
  /// macOS only, and from 10.12.2 -- below this plugin's floor, so ungated.
  /// The row of items you flick through, best known from the Touch Bar and
  /// perfectly usable in a window. The only data-source-driven control in this
  /// package, and it is here rather than with `NSTableView` because a
  /// scrubber's item is one of exactly two AppKit classes carrying a string or
  /// an image, where a table's row is any view the caller writes. UIKit has no
  /// counterpart, so iOS gets the composed row.
  scrubber('cupertino_ui_alt/scrubber'),

  /// [CupertinoGlassContainer] -> `UIGlassContainerEffect` /
  /// `NSGlassEffectContainerView`.
  ///
  /// On both platforms, from iOS 26 and macOS 26. One platform view holds the
  /// container and every glass panel in it, because the system only merges
  /// glass views that share a native view tree and each platform view is its
  /// own surface: a container spanning Flutter siblings cannot be built. So
  /// this is a second entry that renders *behind* the caller's content, like
  /// [box], and the panels' rects are measured in Flutter and pushed down.
  glassContainer(
    'cupertino_ui_alt/glass_container',
    minimumIOS: CupertinoOSVersion(26),
    minimumMacOS: CupertinoOSVersion(26),
  ),

  /// A web page -> `WKWebView`.
  ///
  /// On both platforms, and the one control here with no composed form at all:
  /// a web view is a rendering engine, not a drawing. Where there is no native
  /// backend the widget says so rather than showing an empty box. Its API is
  /// deliberately small; see [CupertinoWebView] for what is out of scope and
  /// which plugin to reach for instead.
  webView('cupertino_ui_alt/web_view'),

  /// A map -> `MKMapView`.
  ///
  /// On both platforms, and like [webView] it has no composed form: a map is
  /// Apple's tile data and a package cannot draw it.
  mapView('cupertino_ui_alt/map_view'),

  /// A multiline text field -> `UITextView` / `NSTextView`.
  ///
  /// Behind [CupertinoTextField] when its `maxLines` is not 1, rather than a
  /// widget of its own: a text field and a text view are two system controls
  /// serving one upstream API, and which one is used is a detail of how many
  /// lines the caller asked for. See [textField] for the single-line case.
  textView('cupertino_ui_alt/text_view'),

  /// A month of days -> `UICalendarView` / `NSDatePicker` in its calendar
  /// style.
  ///
  /// iOS 16 for `UICalendarView`; on macOS `NSDatePicker.clockAndCalendar`
  /// draws a month grid at every supported version, so there is no floor
  /// there. A counterpart rather than an equivalent -- see
  /// [CupertinoCalendarView] for what AppKit's does not do.
  calendarView(
    'cupertino_ui_alt/calendar_view',
    minimumIOS: CupertinoOSVersion(16),
  ),

  /// The blur behind a bar, a sidebar or a sheet ->
  /// `UIVisualEffectView` / `NSVisualEffectView`.
  ///
  /// Not a control: this replaces the [BackdropFilter] upstream runs under a
  /// translucent bar, leaving the Flutter subtree above it untouched.
  barMaterial('cupertino_ui_alt/bar_material');

  const CupertinoNativeControl(this.viewType, {this.minimumIOS, this.minimumMacOS});

  /// The platform-view type name this control is registered under on both the
  /// iOS and macOS side of the plugin.
  final String viewType;

  /// The macOS version this control's backend needs, or null when the
  /// plugin's own deployment floor is enough.
  ///
  /// A control whose AppKit class arrived after the floor in
  /// `macos/cupertino_ui_alt.podspec` can be compiled against the newest SDK
  /// and still land on a Mac too old to run it. When that happens the control
  /// is absent from [CupertinoNativeBackend.supportedControls] and the widget
  /// falls back, which is the same answer every other unsupported
  /// configuration gets.
  ///
  /// Its iOS counterpart, [minimumIOS], says the same thing about UIKit.
  final CupertinoOSVersion? minimumMacOS;

  /// The iOS version this control's backend needs, or null when the plugin's
  /// own deployment floor is enough.
  ///
  /// The same bargain [minimumMacOS] describes, in the other direction. Most
  /// of the UIKit classes this package embeds predate the iOS 15 floor and
  /// need nothing here; `UIPasteControl` (16) and `UIContentUnavailableView`
  /// (17) are the two that do.
  final CupertinoOSVersion? minimumIOS;
}
