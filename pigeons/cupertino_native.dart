// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// The typed contract between this package's Dart widgets and the UIKit and
/// AppKit controls underneath them.
///
/// Everything in this file is input to Pigeon, which generates
/// `lib/src/native/generated/cupertino_native.g.dart`,
/// `ios/Classes/Generated/CupertinoNative.g.swift` and
/// `macos/Classes/Generated/CupertinoNative.g.swift`. Nothing here is compiled
/// into the package, and nothing here should be edited to match the generated
/// output — the generated output is what follows this file. Regenerate with
/// `tool/pigeon.sh`.
///
/// ## Why this exists
///
/// Before this file the two sides spoke `Map<String, Object?>`: 79 distinct
/// string keys written from 26 Dart files and read in 32 Swift files, with
/// nothing checking that the two agreed. A key renamed on one side, a `double`
/// read as an `int`, an enum spelled `actionSheet` on one side and
/// `action_sheet` on the other — each of those compiled cleanly and failed at
/// runtime, on a device, usually as a control that silently kept its default.
/// That is the class of bug this file removes: a mismatch is now a Dart or
/// Swift compile error.
///
/// ## The shape, and why it is this shape
///
/// One `@HostApi` and one `@FlutterApi` per control, each carrying a single
/// properties struct, and each instantiated with the platform view's id as its
/// `messageChannelSuffix`. That reproduces the per-instance channel the
/// untyped layer used — `<viewType>/<viewId>` — with one difference that
/// matters: a Swift platform view registers *itself* as the implementation of
/// its own generated protocol, so the view a message reaches is the right type
/// by construction. There is no `as?` anywhere on the path, and so no runtime
/// type check to fail.
///
/// Properties structs have no required fields and every field nullable, on
/// purpose. Null means "the Dart widget has no value for this", which the
/// native side answers by leaving the system default alone. That is the same
/// meaning the untyped layer gave an absent key, so no control changed
/// behaviour when this landed.
///
/// There is exactly one exception, and it is called out where it lives:
/// [ToggleProperties.value] is a tristate, so its null is the mixed state
/// rather than an absence. Nothing else in this file overloads null.
///
/// What did change is the diffing. The untyped layer sent only the keys whose
/// values had moved and treated a missing key as "unchanged", which made the
/// wire format stateful and the two sides' idea of current state drift. A
/// typed struct is sent whole, and Pigeon generates `==` over it, so Dart
/// skips a push only when the entire struct is unchanged — one comparison
/// instead of a hand-rolled per-key one. Where re-applying an unchanged value
/// is not free (setting a `UITextField`'s text moves the caret), the Swift
/// side guards that one property, which is where the knowledge belongs.
///
/// ## Colours
///
/// Every colour crosses as a packed 32-bit ARGB `int`, already resolved
/// against the `CupertinoDynamicColor` and the `MediaQuery` of the widget's own
/// context. Resolving in Dart rather than sending a `UIColor` description is
/// deliberate: upstream's colour logic is the thing this package must not
/// reimplement, so the native side is told the answer, never asked to work it
/// out.
library;

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/native/generated/cupertino_native.g.dart',
    swiftOut: 'ios/Classes/Generated/CupertinoNative.g.swift',
    dartPackageName: 'cupertino_ui_alt',
  ),
)

// ---------------------------------------------------------------------------
// Shared vocabularies
// ---------------------------------------------------------------------------

/// Which appearance a control is pinned to.
///
/// Sent only when a `CupertinoTheme` named one explicitly. Absent is the
/// normal case: the system control then follows the system's own appearance,
/// which is the whole point of being a system control.
enum NativeBrightness { light, dark }

/// Reading direction, mapped to `semanticContentAttribute` /
/// `userInterfaceLayoutDirection`.
enum NativeTextDirection { ltr, rtl }

/// A font weight, as the nine `FontWeight` steps Flutter defines.
///
/// Spelled out rather than sent as `FontWeight.index` so that neither side can
/// be off by one, and so the Swift `switch` over it is exhaustive.
enum NativeFontWeight { w100, w200, w300, w400, w500, w600, w700, w800, w900 }

/// Where a button's content sits inside it.
enum NativeButtonAlignment {
  topLeft,
  topCenter,
  topRight,
  centerLeft,
  center,
  centerRight,
  bottomLeft,
  bottomCenter,
  bottomRight,
}

/// Insets in logical pixels.
///
/// A struct rather than the four-element `List<double>` the untyped layer
/// used, where nothing stopped a reader taking `[2]` for the bottom.
class NativeEdgeInsets {
  NativeEdgeInsets({this.left, this.top, this.right, this.bottom});
  double? left;
  double? top;
  double? right;
  double? bottom;
}

/// A rectangle in logical pixels, measured from the top-left of the Flutter
/// view.
class NativeRect {
  NativeRect({this.x, this.y, this.width, this.height});
  double? x;
  double? y;
  double? width;
  double? height;
}

/// The appearance and text scale every control is told about.
///
/// Flattened into each properties struct rather than sent beside it, so that
/// one struct is the whole state of one control and Pigeon's generated `==`
/// covers all of it.
class NativeTheme {
  NativeTheme({this.brightness, this.textScaleFactor});

  /// The pinned appearance, or null to follow the system.
  NativeBrightness? brightness;

  /// `MediaQuery.textScalerOf(context).scale(1.0)`.
  double? textScaleFactor;
}

// ---------------------------------------------------------------------------
// CupertinoSwitch — UISwitch / NSSwitch
// ---------------------------------------------------------------------------

class SwitchProperties {
  SwitchProperties({
    this.theme,
    this.textDirection,
    this.value,
    this.enabled,
    this.focused,
    this.activeTrackColor,
    this.inactiveTrackColor,
    this.thumbColor,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// Whether the switch is on.
  bool? value;
  bool? enabled;

  /// Whether Flutter's focus is on this switch.
  bool? focused;

  /// `UISwitch.onTintColor` / the `NSSwitch` accent.
  int? activeTrackColor;

  /// `UISwitch.tintColor`, which is the off-state track border.
  int? inactiveTrackColor;
  int? thumbColor;
}

@HostApi()
abstract class SwitchApi {
  void setProperties(SwitchProperties properties);
}

@FlutterApi()
abstract class SwitchEvents {
  /// The switch moved its own thumb to [value].
  ///
  /// The native control has already moved; `CupertinoSwitch`'s contract is
  /// that the parent decides whether the change sticks, and the rebuild pushes
  /// the authoritative value back down.
  void onChanged(bool value);

  // No focus event. Focus for an embedded control is Flutter's: the backend
  // widget wraps the platform view in a `Focus` and reports from there, and
  // neither `UISwitch` nor `NSSwitch` has a focus notion of its own to
  // report. The untyped layer declared one anyway and nothing ever sent it;
  // see the same note on ButtonEvents and ToggleEvents. Only the text field
  // has a real one, because first-responder status genuinely belongs to the
  // native field.
}

// ---------------------------------------------------------------------------
// CupertinoCheckbox and CupertinoRadio — NSButton, macOS only
// ---------------------------------------------------------------------------

/// A checkbox or a radio button.
///
/// One struct for both because AppKit backs both with `NSButton` and the two
/// differ only in `buttonType`, which the view type already says. UIKit has
/// neither, so these widgets keep upstream's painter on iOS; see
/// `CupertinoNativeBackend.supportedControls`.
class ToggleProperties {
  ToggleProperties({
    this.theme,
    this.textDirection,
    this.value,
    this.tristate,
    this.selected,
    this.enabled,
    this.focused,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// The checkbox's state.
  ///
  /// This is the one field in the schema where null is a value rather than an
  /// absence: it is `CupertinoCheckbox`'s mixed state, which only a [tristate]
  /// checkbox can reach, and the Dart side always sends one of the three. The
  /// native side reads it as the mixed state and not as "leave the default
  /// alone", and `NativeCheckboxView.apply` says so where it does.
  bool? value;

  /// Whether null is a state this checkbox cycles through.
  bool? tristate;

  /// A radio's selection. Unused by the checkbox.
  bool? selected;

  bool? enabled;
  bool? focused;
}

@HostApi()
abstract class ToggleApi {
  void setProperties(ToggleProperties properties);
}

@FlutterApi()
abstract class ToggleEvents {
  /// The toggle moved to [value]; null is the mixed state.
  void onChanged(bool? value);

  // No focus event; see SwitchEvents.
}

// ---------------------------------------------------------------------------
// CupertinoSlider — UISlider / NSSlider
// ---------------------------------------------------------------------------

class SliderProperties {
  SliderProperties({
    this.theme,
    this.textDirection,
    this.value,
    this.min,
    this.max,
    this.divisions,
    this.enabled,
    this.activeColor,
    this.thumbColor,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  double? value;
  double? min;
  double? max;

  /// Discrete stops, or null for a continuous slider.
  int? divisions;

  bool? enabled;
  int? activeColor;
  int? thumbColor;
}

@HostApi()
abstract class SliderApi {
  void setProperties(SliderProperties properties);
}

@FlutterApi()
abstract class SliderEvents {
  void onChanged(double value);
  void onChangeStart(double value);
  void onChangeEnd(double value);
}

// ---------------------------------------------------------------------------
// CupertinoActivityIndicator — UIActivityIndicatorView / NSProgressIndicator
// ---------------------------------------------------------------------------

class ActivityIndicatorProperties {
  ActivityIndicatorProperties({
    this.theme,
    this.animating,
    this.radius,
    this.defaultRadius,
    this.color,
  });

  NativeTheme? theme;

  /// Whether the spinner is turning. `CupertinoActivityIndicator.animating`
  /// false shows a stopped spinner, which both systems can draw.
  bool? animating;

  /// The requested radius in logical pixels.
  double? radius;

  /// Upstream's default radius, sent so the native side can tell a caller who
  /// asked for the default size from one who asked for that number, and use
  /// the system's own metrics in the first case.
  double? defaultRadius;

  int? color;
}

@HostApi()
abstract class ActivityIndicatorApi {
  void setProperties(ActivityIndicatorProperties properties);
}

// ---------------------------------------------------------------------------
// CupertinoLinearActivityIndicator — UIProgressView / NSProgressIndicator
// ---------------------------------------------------------------------------

class LinearActivityIndicatorProperties {
  LinearActivityIndicatorProperties({
    this.theme,
    this.progress,
    this.color,
    this.trackColor,
  });

  NativeTheme? theme;

  /// 0.0 to 1.0.
  double? progress;

  int? color;
  int? trackColor;
}

@HostApi()
abstract class LinearActivityIndicatorApi {
  void setProperties(LinearActivityIndicatorProperties properties);
}

// ---------------------------------------------------------------------------
// CupertinoButton — UIButton / NSButton
// ---------------------------------------------------------------------------

/// `UIButton.Configuration` styles, which `NSButton` approximates with its
/// bezel styles.
enum NativeButtonStyle { plain, tinted, filled }

class ButtonProperties {
  ButtonProperties({
    this.theme,
    this.textDirection,
    this.title,
    this.symbol,
    this.symbolLeading,
    this.symbolSpacing,
    this.style,
    this.alignment,
    this.enabled,
    this.focused,
    this.longPressable,
    this.fontSize,
    this.fontWeight,
    this.letterSpacing,
    this.foregroundColor,
    this.backgroundColor,
    this.focusColor,
    this.cornerRadius,
    this.contentInsets,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// The button's text, when its child is a `Text`.
  String? title;

  /// An SF Symbol name, when its child is a `CupertinoIcon`.
  String? symbol;

  /// Whether the symbol goes before the title rather than after it.
  bool? symbolLeading;

  /// The gap between symbol and title, in logical pixels.
  double? symbolSpacing;

  NativeButtonStyle? style;
  NativeButtonAlignment? alignment;

  bool? enabled;
  bool? focused;

  /// Whether a long press has a handler, and so whether the native control
  /// should install a long-press recognizer at all.
  bool? longPressable;

  double? fontSize;
  NativeFontWeight? fontWeight;
  double? letterSpacing;

  int? foregroundColor;
  int? backgroundColor;
  int? focusColor;

  double? cornerRadius;
  NativeEdgeInsets? contentInsets;
}

@HostApi()
abstract class ButtonApi {
  void setProperties(ButtonProperties properties);
}

@FlutterApi()
abstract class ButtonEvents {
  void onPressed();
  void onLongPress();

  // No focus event; see SwitchEvents. The focus ring a native button draws is
  // driven by the `focused` property pushed down, not by anything it reports.
}

// ---------------------------------------------------------------------------
// CupertinoComboButton -- NSComboButton, a button with a primary action and a
// menu. macOS 13 and later; see CupertinoNativeControl.minimumMacOS.
// ---------------------------------------------------------------------------

/// How a combo button's image is fitted to the content area.
///
/// AppKit's `NSImageScaling`, whose own default is `proportionallyDown`.
enum NativeImageScaling {
  proportionallyDown,
  proportionallyUpOrDown,
  axesIndependently,
  /// Not `none`: on an optional enum `.none` binds to `Optional.none` in
  /// Swift. See [NativeTextFieldChrome].
  actualSize,
}

enum NativeComboButtonStyle {
  /// The title area performs the primary action; a separate chevron segment
  /// opens the menu. AppKit's own default.
  split,

  /// The whole button opens the menu, and the primary action never fires.
  unified,
}

class ComboButtonProperties {
  ComboButtonProperties({
    this.theme,
    this.textDirection,
    this.title,
    this.symbol,
    this.imageScaling,
    this.style,
    this.enabled,
    this.items,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  String? title;

  /// An SF Symbol name for the button's image.
  String? symbol;

  NativeImageScaling? imageScaling;

  NativeComboButtonStyle? style;
  bool? enabled;

  /// The menu rows, in order. The same type the menu presenter already uses,
  /// so a combo button's menu and a CupertinoMenuAnchor's menu are the same
  /// thing described the same way.
  List<NativeMenuItem>? items;
}

@HostApi()
abstract class ComboButtonApi {
  void setProperties(ComboButtonProperties properties);
}

@FlutterApi()
abstract class ComboButtonEvents {
  /// The primary action. Never sent in the unified style, where AppKit gives
  /// the whole button to the menu.
  void onPressed();

  /// A menu row was chosen, by its index in `items`. Separators are counted,
  /// so the index addresses the list the Dart side sent.
  void onItemSelected(int index);
}

// ---------------------------------------------------------------------------
// CupertinoStepper -- UIStepper / NSStepper
// ---------------------------------------------------------------------------

class StepperProperties {
  StepperProperties({
    this.theme,
    this.textDirection,
    this.value,
    this.minimumValue,
    this.maximumValue,
    this.stepValue,
    this.wraps,
    this.autorepeat,
    this.continuous,
    this.enabled,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  double? value;
  double? minimumValue;
  double? maximumValue;

  /// How far one press moves the value. `UIStepper.stepValue`,
  /// `NSStepper.increment`.
  double? stepValue;

  /// Whether the value wraps around at the ends rather than stopping.
  bool? wraps;

  /// Whether holding a half down keeps changing the value.
  bool? autorepeat;

  /// Whether a held press reports every intermediate value, or only the one
  /// it settles on. `UIStepper.isContinuous`; AppKit has no equivalent, and
  /// an `NSStepper` is always continuous while held.
  bool? continuous;

  bool? enabled;
}

@HostApi()
abstract class StepperApi {
  void setProperties(StepperProperties properties);
}

@FlutterApi()
abstract class StepperEvents {
  void onChanged(double value);
}

// ---------------------------------------------------------------------------
// CupertinoPageControl -- UIPageControl. iOS only: AppKit has no page control.
// ---------------------------------------------------------------------------

/// `UIPageControl.BackgroundStyle`.
enum NativePageControlBackgroundStyle {
  /// The system decides, which is what an app gets by not asking.
  automatic,

  /// Always drawn on a capsule background.
  prominent,

  /// Never drawn on a background.
  minimal,
}

class PageControlProperties {
  PageControlProperties({
    this.theme,
    this.textDirection,
    this.numberOfPages,
    this.currentPage,
    this.hidesForSinglePage,
    this.allowsContinuousInteraction,
    this.backgroundStyle,
    this.pageIndicatorColor,
    this.currentPageIndicatorColor,
    this.enabled,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  int? numberOfPages;
  int? currentPage;

  /// Whether a single-page control hides itself, as UIKit's own default does.
  bool? hidesForSinglePage;

  /// Whether dragging across the dots scrubs through pages.
  bool? allowsContinuousInteraction;

  NativePageControlBackgroundStyle? backgroundStyle;

  /// The dots that are not the current page.
  int? pageIndicatorColor;

  /// The current page's dot.
  int? currentPageIndicatorColor;

  bool? enabled;
}

@HostApi()
abstract class PageControlApi {
  void setProperties(PageControlProperties properties);
}

@FlutterApi()
abstract class PageControlEvents {
  void onPageChanged(int page);
}

// ---------------------------------------------------------------------------
// CupertinoColorWell -- UIColorWell / NSColorWell
// ---------------------------------------------------------------------------

class ColorWellProperties {
  ColorWellProperties({
    this.theme,
    this.textDirection,
    this.color,
    this.supportsAlpha,
    this.title,
    this.enabled,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// The chosen colour. Null leaves the control's own default alone rather
  /// than forcing one, which is what "no value here" means everywhere in this
  /// schema.
  int? color;

  /// Whether the picker offers an opacity slider.
  bool? supportsAlpha;

  /// The title of the picker the well opens. `UIColorWell.title`; AppKit
  /// takes the same string through the shared `NSColorPanel`.
  String? title;

  bool? enabled;
}

@HostApi()
abstract class ColorWellApi {
  void setProperties(ColorWellProperties properties);
}

@FlutterApi()
abstract class ColorWellEvents {
  /// The colour the user settled on, as 32-bit ARGB.
  void onColorChanged(int color);
}

// ---------------------------------------------------------------------------
// CupertinoPopUpButton -- NSPopUpButton, and a UIButton carrying a real UIMenu
// ---------------------------------------------------------------------------

class PopUpButtonProperties {
  PopUpButtonProperties({
    this.theme,
    this.textDirection,
    this.title,
    this.symbol,
    this.items,
    this.selectedIndex,
    this.pullsDown,
    this.enabled,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// The label shown when the button pulls down rather than tracking a
  /// selection. Ignored in the pop-up presentation, where the control shows
  /// the chosen row.
  String? title;

  /// An SF Symbol for the button's image.
  String? symbol;

  /// The menu rows, in order. The same type the menu presenter uses.
  List<NativeMenuItem>? items;

  /// Which row is currently chosen, or -1 for none. Only meaningful when
  /// [pullsDown] is false.
  int? selectedIndex;

  /// Whether the button pulls a menu down under a fixed title
  /// (`NSPopUpButton.pullsDown`, and a UIKit menu with no selection state)
  /// rather than showing and tracking the chosen row.
  bool? pullsDown;

  bool? enabled;
}

@HostApi()
abstract class PopUpButtonApi {
  void setProperties(PopUpButtonProperties properties);
}

@FlutterApi()
abstract class PopUpButtonEvents {
  /// A row was chosen, by its index in `items`. Separators are counted, so
  /// the index addresses the list the Dart side sent.
  void onItemSelected(int index);
}

/// How a toolbar slot is filled.
///
/// `UIBarButtonItem` expresses the two spacers as system items rather than as
/// a property, so they are a kind here rather than a flag on a button.
enum NativeToolbarItemKind {
  /// A tappable item, with [NativeToolbarItem.title], its symbol, or both.
  button,

  /// `UIBarButtonItem.SystemItem.flexibleSpace`: takes whatever room is left,
  /// shared equally with the other flexible spaces.
  flexibleSpace,

  /// `UIBarButtonItem.SystemItem.fixedSpace`, whose width is
  /// [NativeToolbarItem.width].
  fixedSpace,
}

/// `UIBarButtonItem.Style`.
enum NativeToolbarItemStyle { plain, done }

/// One slot in a [ToolbarProperties.items] list.
class NativeToolbarItem {
  NativeToolbarItem({
    this.kind,
    this.title,
    this.symbol,
    this.style,
    this.width,
    this.enabled,
  });

  NativeToolbarItemKind? kind;

  String? title;

  /// An SF Symbol name for the item's image.
  String? symbol;

  NativeToolbarItemStyle? style;

  /// The width of a [NativeToolbarItemKind.fixedSpace], in logical pixels.
  /// Ignored by every other kind.
  double? width;

  bool? enabled;
}

class ToolbarProperties {
  ToolbarProperties({
    this.theme,
    this.textDirection,
    this.items,
    this.translucent,
    this.tintColor,
    this.barTintColor,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// The slots, in order. Spacers included, so an index here addresses the
  /// list the Dart side sent rather than the buttons alone.
  List<NativeToolbarItem>? items;

  bool? translucent;

  /// `UIToolbar.tintColor`: the colour of the items.
  int? tintColor;

  /// `UIToolbar.barTintColor`: the bar's own background.
  int? barTintColor;
}

@HostApi()
abstract class ToolbarApi {
  void setProperties(ToolbarProperties properties);
}

@FlutterApi()
abstract class ToolbarEvents {
  /// An item was tapped, by its index in `items`. Spacers are counted and
  /// never report.
  void onItemPressed(int index);
}

/// `UISearchBarStyle`. `default` is spelled [standard] because Dart reserves
/// the word.
enum NativeSearchBarStyle { standard, prominent, minimal }

class SearchBarProperties {
  SearchBarProperties({
    this.theme,
    this.textDirection,
    this.text,
    this.placeholder,
    this.prompt,
    this.style,
    this.showsCancelButton,
    this.showsScopeBar,
    this.scopeTitles,
    this.selectedScopeIndex,
    this.translucent,
    this.tintColor,
    this.barTintColor,
    this.enabled,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// The field's contents. The Dart side owns this: a change the user makes is
  /// reported through [SearchBarEvents.onChanged] and comes back down here, so
  /// a parent that ignores it holds the field where it was.
  String? text;

  String? placeholder;

  /// A line of guidance above the field. `UISearchBar.prompt`.
  String? prompt;

  NativeSearchBarStyle? style;

  bool? showsCancelButton;

  /// Whether the scope bar is shown. `UISearchBar` draws no scope bar for
  /// fewer than two [scopeTitles] whatever this says.
  bool? showsScopeBar;

  List<String>? scopeTitles;

  int? selectedScopeIndex;

  bool? translucent;

  int? tintColor;
  int? barTintColor;

  /// `UISearchBar.isEnabled`, which is iOS 16.4. Below that the native side
  /// has nothing to set and leaves the bar alone, so a disabled search bar on
  /// an older system keeps its Flutter-painted implementation.
  bool? enabled;
}

@HostApi()
abstract class SearchBarApi {
  void setProperties(SearchBarProperties properties);
}

@FlutterApi()
abstract class SearchBarEvents {
  /// The text changed. `searchBar(_:textDidChange:)`.
  void onChanged(String text);

  /// The search button on the keyboard was pressed.
  void onSubmitted(String text);

  /// The cancel button was pressed.
  ///
  /// The field has already been cleared and first responder resigned by the
  /// time this arrives — by *this package*, not by UIKit. A bare `UISearchBar`
  /// does neither: `searchBarCancelButtonClicked(_:)` is a notification, and
  /// it is `UISearchController` that clears and dismisses. Both paths here do
  /// it themselves so the two agree, and so a cancelled query is not pushed
  /// straight back down.
  void onCancel();

  /// A scope button was chosen, by its index in [SearchBarProperties.scopeTitles].
  void onScopeChanged(int index);

  /// Editing began or ended. The search bar owns its own first-responder
  /// status, as the text field does.
  void onFocusChange(bool focused);

  /// The height, in points, that the bar needs at the width it was given.
  ///
  /// This is the one control here whose box Flutter cannot work out on its
  /// own. A `UISearchBar` does not shrink to fit: given less height than its
  /// `sizeThatFits` asks for, it lays the scope bar out anyway and leaves the
  /// segmented control inside it at zero alpha, so a bar measured a few points
  /// short loses its scope bar entirely rather than drawing a smaller one.
  /// The composed bar is this package's own arithmetic over its own widgets
  /// and cannot know UIKit's, which differs by release — 64 points for a plain
  /// bar and 111 with a scope bar on iOS 26 — so the native side measures
  /// itself and says what it needs.
  void onMeasured(double height);
}

/// `NSComboBox` -- a text field whose value may also be picked from a list.
///
/// AppKit only. UIKit has no combo box: an iOS text field with suggestions is
/// a search field over a table, which is a screen rather than a control.
class ComboBoxProperties {
  ComboBoxProperties({
    this.theme,
    this.textDirection,
    this.text,
    this.placeholder,
    this.items,
    this.selectedIndex,
    this.completes,
    this.numberOfVisibleItems,
    this.buttonBordered,
    this.bordered,
    this.enabled,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// What the field holds. `NSComboBox` inherits `stringValue` from
  /// `NSTextField`, so this is the typed value, which need not be in [items].
  String? text;

  /// The grey text in the empty field. `NSTextField.placeholderString`.
  String? placeholder;

  /// The rows of the list, in order. These go in through
  /// `addItemsWithObjectValues:`, with `usesDataSource` left false -- a data
  /// source would mean AppKit calling back for every row, where the whole list
  /// already crossed the channel.
  List<String>? items;

  /// Which row is chosen, or -1 for none. `NSComboBox.indexOfSelectedItem`.
  ///
  /// A combo box whose text was typed rather than chosen has no selection, so
  /// this and [text] are both reported and neither is derived from the other.
  int? selectedIndex;

  /// Whether the field completes what is typed from [items].
  /// `NSComboBox.completes`, which is false by default.
  bool? completes;

  /// How many rows the list shows before it scrolls.
  /// `NSComboBox.numberOfVisibleItems`.
  int? numberOfVisibleItems;

  /// Whether the disclosure button has a border.
  /// `NSComboBox.isButtonBordered`, true by default.
  bool? buttonBordered;

  /// Whether the field itself is bordered. `NSTextField.isBordered`.
  bool? bordered;

  bool? enabled;
}

@HostApi()
abstract class ComboBoxApi {
  void setProperties(ComboBoxProperties properties);
}

@FlutterApi()
abstract class ComboBoxEvents {
  /// The text changed, whether typed or completed.
  /// `controlTextDidChange:`.
  void onChanged(String text);

  /// A row was chosen from the list, by its index in
  /// [ComboBoxProperties.items]. `comboBoxSelectionDidChange:`.
  ///
  /// Separate from [onChanged] because choosing a row and typing its text are
  /// different acts: only the first leaves the box with a selection.
  void onSelected(int index);

  /// Editing ended, by Return, Tab or the field losing focus.
  /// `controlTextDidEndEditing:`.
  void onSubmitted(String text);

  /// The list opened or closed. `comboBoxWillPopUp:` and
  /// `comboBoxWillDismiss:`.
  void onPopUpChange(bool open);
}

/// `NSTokenStyle`.
enum NativeTokenStyle {
  /// `NSTokenStyleDefault`, which the header says is currently equivalent to
  /// [rounded] and may change.
  automatic,
  none,
  rounded,
  squared,
  plainSquared,
}

/// `NSTokenField` -- a text field whose text becomes discrete tokens.
///
/// AppKit only. The tokens are the point: each is one deletable object rather
/// than a run of characters, which is the editing model a chip drawn in
/// Flutter cannot have.
class TokenFieldProperties {
  TokenFieldProperties({
    this.theme,
    this.textDirection,
    this.tokens,
    this.placeholder,
    this.tokenStyle,
    this.tokenizingCharacters,
    this.completions,
    this.completionDelay,
    this.bordered,
    this.enabled,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// The tokens, in order. `NSTokenField.objectValue` takes an array, and a
  /// token is its string.
  List<String>? tokens;

  /// The grey text in the empty field. `NSTextField.placeholderString`.
  String? placeholder;

  /// How a token is drawn. `NSTokenField.tokenStyle`.
  NativeTokenStyle? tokenStyle;

  /// The characters that end a token, as one string.
  ///
  /// `NSTokenField.tokenizingCharacterSet` is an `NSCharacterSet`, which has
  /// no Pigeon type; the characters of this string make the set. Null means
  /// `NSTokenField.defaultTokenizingCharacterSet` -- the class publishes the
  /// default as a property rather than naming its contents, so that property
  /// is what a null field is spelled as rather than a character picked here.
  ///
  /// An empty string is an empty set, which is not the same thing: nothing
  /// tokenizes as it is typed and only Return commits.
  String? tokenizingCharacters;

  /// The completions offered as the user types, or null for none.
  ///
  /// AppKit asks for these through
  /// `tokenField:completionsForSubstring:indexOfToken:indexOfSelectedItem:`,
  /// a synchronous delegate call that cannot await Dart. So the whole list
  /// crosses once and the native side filters it, which is why this is a list
  /// rather than a callback.
  List<String>? completions;

  /// How long AppKit waits before offering completions, in seconds.
  /// `NSTokenField.completionDelay`. Zero offers them immediately and a
  /// negative value disables completion, both of which are the header's own
  /// meanings. Null is `NSTokenField.defaultCompletionDelay`, for the reason
  /// [tokenizingCharacters] gives.
  double? completionDelay;

  /// Whether the field is bordered. `NSTextField.isBordered`.
  bool? bordered;

  bool? enabled;
}

@HostApi()
abstract class TokenFieldApi {
  void setProperties(TokenFieldProperties properties);
}

@FlutterApi()
abstract class TokenFieldEvents {
  /// The tokens changed -- one was added, edited or deleted.
  ///
  /// The whole list, not a delta: `NSTokenField` reports its `objectValue`,
  /// and a delta would have to be worked out by diffing it against what Dart
  /// last sent, which is the same answer with a chance of being wrong.
  void onChanged(List<String> tokens);

  /// Editing ended. `controlTextDidEndEditing:`.
  void onSubmitted(List<String> tokens);
}

/// `NSPathStyle`.
enum NativePathStyle { standard, popUp }

/// `NSPathControl` -- a file-system path drawn as clickable components.
///
/// AppKit only, and genuinely unavailable elsewhere: the icons are the Finder's
/// and the truncation is the system's.
class PathControlProperties {
  PathControlProperties({
    this.theme,
    this.textDirection,
    this.path,
    this.placeholder,
    this.pathStyle,
    this.backgroundColor,
    this.editable,
    this.enabled,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// The path shown, as a file-system path rather than a URL string.
  /// `NSPathControl.url`, built with `URL(fileURLWithPath:)`.
  ///
  /// Null shows [placeholder]. A path that does not exist is still drawn --
  /// AppKit asks the file system only for the icons.
  String? path;

  /// What is shown when there is no [path].
  /// `NSPathControl.placeholderString`.
  String? placeholder;

  /// Whether the whole path is drawn or only its last component.
  /// `NSPathControl.pathStyle`, which defaults to `NSPathStyleStandard`.
  NativePathStyle? pathStyle;

  /// The colour behind the components. `NSPathControl.backgroundColor`.
  ///
  /// Null is AppKit's own: a light blue under [NativePathStyle.standard] and
  /// nothing under the other.
  int? backgroundColor;

  /// Whether the user may choose another path.
  /// `NSPathControl.isEditable`.
  ///
  /// Under [NativePathStyle.popUp] this adds a "Choose..." row that opens an
  /// `NSOpenPanel`. The chosen path arrives through
  /// [PathControlEvents.onChanged] like any other.
  bool? editable;

  bool? enabled;
}

@HostApi()
abstract class PathControlApi {
  void setProperties(PathControlProperties properties);
}

@FlutterApi()
abstract class PathControlEvents {
  /// A component was clicked, by its index from the root, and the path it
  /// stands for.
  ///
  /// `NSPathControl.clickedPathItem`, read inside the control's action, which
  /// is the only moment the header says it is valid.
  void onClicked(int index, String path);

  /// The control's own path changed, which happens when [editable] let the
  /// user choose one.
  void onChanged(String path);
}

/// `NSTickMarkPosition`.
///
/// The header gives four names for two values: `Leading` is `Above` and
/// `Trailing` is `Below`. Only the two distinct ones are here, under the names
/// that say where the marks are drawn on a horizontal control.
enum NativeTickMarkPosition { below, above }

/// `NSLevelIndicatorStyle`.
enum NativeLevelIndicatorStyle {
  relevancy,
  continuousCapacity,
  discreteCapacity,
  rating,
}

/// `NSLevelIndicator` -- rating, capacity and relevancy in one control.
///
/// AppKit only. A rating indicator is the row of stars a Mac draws; a capacity
/// one is the bar that turns yellow and then red as it fills, and the two
/// thresholds are the control's own, not a colour a caller chose.
class LevelIndicatorProperties {
  LevelIndicatorProperties({
    this.theme,
    this.textDirection,
    this.value,
    this.minValue,
    this.maxValue,
    this.warningValue,
    this.criticalValue,
    this.style,
    this.numberOfTickMarks,
    this.numberOfMajorTickMarks,
    this.tickMarkPosition,
    this.editable,
    this.enabled,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// The level shown. `NSLevelIndicator.doubleValue`.
  double? value;

  /// The ends of the scale. `NSLevelIndicator.minValue` and `maxValue`, whose
  /// own defaults are 0 and 5 -- measured, not published: the header documents
  /// neither. Five is coherent with the class's own default style, which is
  /// `discreteCapacity`, and with `rating`: both of those read the range as a
  /// count, so a scale that ran to 100 by default would start every indicator
  /// as a hundred blocks or a hundred stars.
  double? minValue;
  double? maxValue;

  /// Where the capacity styles turn yellow and then red.
  /// `NSLevelIndicator.warningValue` and `criticalValue`.
  ///
  /// Only the capacity styles read these; relevancy and rating ignore them.
  ///
  /// And only while `drawsTieredCapacityLevels` is false, which is its own
  /// default and the reason this schema does not carry it: set true, a capacity
  /// bar keeps its normal fill at every value and these two thresholds stop
  /// doing anything at all. Anyone adding that field should know it switches
  /// off the behaviour these fields are here for.
  double? warningValue;
  double? criticalValue;

  /// Which of the four indicators this is.
  /// `NSLevelIndicator.levelIndicatorStyle`.
  NativeLevelIndicatorStyle? style;

  /// The tick marks along the control. `NSLevelIndicator.numberOfTickMarks`
  /// and `numberOfMajorTickMarks`, both 0 by default.
  int? numberOfTickMarks;
  int? numberOfMajorTickMarks;

  /// Which side the tick marks sit on. `NSLevelIndicator.tickMarkPosition`.
  NativeTickMarkPosition? tickMarkPosition;

  /// Whether the user may drag the level. `NSLevelIndicator.isEditable`,
  /// false by default -- an indicator shows rather than asks.
  bool? editable;

  bool? enabled;
}

@HostApi()
abstract class LevelIndicatorApi {
  void setProperties(LevelIndicatorProperties properties);
}

@FlutterApi()
abstract class LevelIndicatorEvents {
  /// The user dragged the level, which only [LevelIndicatorProperties.editable]
  /// allows.
  void onChanged(double value);
}

/// Which of the two disclosure bezels an `NSButton` wears.
///
/// Both draw the same chevron and carry the same state; they differ in whether
/// there is a button around it, and in size -- `.disclosure` is a flat 13 by 13
/// at every `controlSize`, `.pushDisclosure` the usual 16/20/24/28 ladder.
/// Measured on macOS 27.
enum NativeDisclosureStyle {
  /// `NSBezelStyleDisclosure`: the bare chevron, 13 by 13.
  plain,

  /// `NSBezelStylePushDisclosure`: the same chevron inside a push button,
  /// 24 by 24 at the regular control size.
  bezeled,
}

/// `NSButton` at `NSBezelStyleHelpButton` -- the circled question mark a Mac
/// puts in the corner of a sheet.
///
/// There is no title here, and that is the control rather than an omission:
/// measured, this bezel reports the same 24 by 24 for a title of 0, 1, 8 and 40
/// characters, where a push button goes from 34 to 475. The string is still
/// worth sending, because it is what reaches the accessibility tree -- so it is
/// named `label` rather than `title`, to say what it is for.
class HelpButtonProperties {
  HelpButtonProperties({this.theme, this.textDirection, this.label, this.enabled});

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// What the button announces itself as. `NSButton.title`, which this bezel
  /// style never draws.
  String? label;

  /// Whether the button can be pressed. `NSControl.isEnabled`.
  bool? enabled;
}

@HostApi()
abstract class HelpButtonApi {
  void setProperties(HelpButtonProperties properties);
}

@FlutterApi()
abstract class HelpButtonEvents {
  /// The user pressed the button.
  void onPressed();
}

/// `NSButton` at one of the two disclosure bezels -- the chevron that opens a
/// section.
///
/// Like the help button, this draws no title and reports the same intrinsic
/// size whatever the string is, so the string is a label. What it does draw is
/// the state: measured by comparing bitmaps, `.off` and `.on` differ -- and
/// which way the chevron points is not the same answer for the two styles.
/// `.disclosure` points right when off and down when on; `.pushDisclosure`,
/// which is the "show more / show less" button, points down when off and up
/// when on.
class DisclosureButtonProperties {
  DisclosureButtonProperties({
    this.theme,
    this.textDirection,
    this.label,
    this.style,
    this.expanded,
    this.enabled,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// What the button announces itself as. `NSButton.title`, never drawn.
  String? label;

  /// Which bezel to wear. `NSButton.bezelStyle`.
  NativeDisclosureStyle? style;

  /// Whether the section this opens is open. `NSButton.state`, where `.on` is
  /// the chevron pointing down.
  bool? expanded;

  /// Whether the button can be pressed. `NSControl.isEnabled`.
  bool? enabled;
}

@HostApi()
abstract class DisclosureButtonApi {
  void setProperties(DisclosureButtonProperties properties);
}

@FlutterApi()
abstract class DisclosureButtonEvents {
  /// The user pressed the chevron, which reports the state it moved to rather
  /// than the fact of the press.
  void onChanged(bool expanded);
}

/// `UIPasteControl.DisplayMode`.
enum NativePasteControlDisplayMode {
  iconAndLabel,
  iconOnly,
  labelOnly,
  arrowAndLabel,
}

/// The configuration of a `UIPasteControl`.
///
/// Every field here lands on `UIPasteControlConfiguration`, which the control
/// exposes **read-only**: there is no way to reconfigure a live
/// `UIPasteControl`, only to build another one. So the native side replaces
/// the control when any of these moves, which is why the struct is small — a
/// field that changes often would be a control rebuilt often.
class PasteControlProperties {
  PasteControlProperties({
    this.theme,
    this.textDirection,
    this.displayMode,
    this.symbolLeading,
    this.cornerRadius,
    this.foregroundColor,
    this.backgroundColor,
    this.enabled,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  NativePasteControlDisplayMode? displayMode;

  /// Whether the image goes before the label rather than after it.
  /// `UIPasteControlConfiguration.imagePlacement`.
  bool? symbolLeading;

  /// `UIPasteControlConfiguration.cornerRadius`. Honoured only alongside a
  /// fixed corner style, which the native side sets when a radius is given.
  double? cornerRadius;

  /// `baseForegroundColor` and `baseBackgroundColor`.
  int? foregroundColor;
  int? backgroundColor;

  /// `UIControl.isEnabled`. The control also disables itself when the
  /// pasteboard holds nothing it can accept, which this does not override.
  bool? enabled;
}

@HostApi()
abstract class PasteControlApi {
  void setProperties(PasteControlProperties properties);
}

@FlutterApi()
abstract class PasteControlEvents {
  /// The user pasted, and the item providers resolved to this text.
  ///
  /// Text only: a `UIPasteControl` hands its target whatever the pasteboard
  /// holds, and this reports the strings among it. An app that needs images or
  /// files reads the pasteboard itself — but it then gets the system's paste
  /// banner, which is the thing this control exists to avoid.
  ///
  /// Empty when the paste carried nothing textual, so a report always means a
  /// paste happened.
  void onPasted(List<String> text);
}

/// Which `UIContentUnavailableConfiguration` factory to start from.
///
/// These are not styles: each is a configuration with its own defaults, and
/// [loading] in particular carries a spinner rather than an image. Starting
/// from the right one is how a view gets the system's own wording and metrics
/// instead of this package's guess at them.
enum NativeContentUnavailablePreset {
  /// `.empty()`: nothing here yet.
  empty,

  /// `.loading()`: a spinner and, if given, text.
  loading,

  /// `.search()`: the system's own "No Results" presentation.
  search,
}

/// `UIContentUnavailableAlignment`.
enum NativeContentUnavailableAlignment { center, natural }

class ContentUnavailableProperties {
  ContentUnavailableProperties({
    this.theme,
    this.textDirection,
    this.preset,
    this.symbol,
    this.text,
    this.secondaryText,
    this.buttonTitle,
    this.secondaryButtonTitle,
    this.alignment,
    this.scrollEnabled,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  NativeContentUnavailablePreset? preset;

  /// An SF Symbol for the image. Ignored by
  /// [NativeContentUnavailablePreset.loading], which shows a spinner, and left
  /// at the system's magnifying glass by [NativeContentUnavailablePreset.search]
  /// when null.
  String? symbol;

  String? text;
  String? secondaryText;

  /// The title of the action button, or null for no button. The button's own
  /// configuration is the one the preset already carries, so only the title
  /// comes from here.
  String? buttonTitle;

  String? secondaryButtonTitle;

  NativeContentUnavailableAlignment? alignment;

  /// `UIContentUnavailableView.scrollEnabled`, which lets the content scroll
  /// when it does not fit. Default NO, as UIKit's is.
  bool? scrollEnabled;
}

@HostApi()
abstract class ContentUnavailableApi {
  void setProperties(ContentUnavailableProperties properties);
}

@FlutterApi()
abstract class ContentUnavailableEvents {
  void onButtonPressed();

  void onSecondaryButtonPressed();
}

// ---------------------------------------------------------------------------
// CupertinoIcon — an SF Symbol image
// ---------------------------------------------------------------------------

/// The nine `UIImage.SymbolWeight` steps.
enum NativeSymbolWeight {
  ultraLight,
  thin,
  light,
  regular,
  medium,
  semibold,
  bold,
  heavy,
  black,
}

/// `UIImage.SymbolScale`.
enum NativeSymbolScale { small, medium, large }

class IconProperties {
  IconProperties({
    this.theme,
    this.textDirection,
    this.symbol,
    this.pointSize,
    this.color,
    this.weight,
    this.scale,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// The SF Symbol name.
  String? symbol;

  double? pointSize;
  int? color;
  NativeSymbolWeight? weight;
  NativeSymbolScale? scale;
}

@HostApi()
abstract class IconApi {
  void setProperties(IconProperties properties);
}

@FlutterApi()
abstract class IconEvents {
  /// This release has no symbol by that name, so the Dart side should fall
  /// back to upstream's glyph rather than show an empty box.
  void onSymbolUnavailable(String symbol);
}

// ---------------------------------------------------------------------------
// The navigation and tab bar backdrop — UIGlassEffect / NSGlassEffectView,
// blur underneath
// ---------------------------------------------------------------------------

/// Which system material a bar's backdrop is made of.
enum NativeBarMaterial { ultraThin, chrome, sidebar, sheet }

class BarMaterialProperties {
  BarMaterialProperties({this.theme, this.material, this.tintColor});

  NativeTheme? theme;
  NativeBarMaterial? material;
  int? tintColor;
}

@HostApi()
abstract class BarMaterialApi {
  void setProperties(BarMaterialProperties properties);
}

// ---------------------------------------------------------------------------
// CupertinoGlassContainer — UIGlassContainerEffect / NSGlassEffectContainerView
// ---------------------------------------------------------------------------

/// Which of the two glass materials a panel is made of.
///
/// `UIGlassEffect.Style` and `NSGlassEffectView.Style`, which have the same
/// two cases on both platforms.
enum NativeGlassStyle { regular, clear }

/// Where one glass panel goes, in the container's own coordinates.
///
/// Flutter lays the panels out, because the things being grouped are Flutter
/// widgets; the native side only places a glass shape under each one. Top-left
/// origin, logical pixels, matching the Flutter rect the panel was measured
/// from.
class GlassPanelGeometry {
  GlassPanelGeometry({
    this.x,
    this.y,
    this.width,
    this.height,
    this.cornerRadius,
  });

  double? x;
  double? y;
  double? width;
  double? height;
  double? cornerRadius;
}

/// The whole cluster, sent as one message.
///
/// The panels arrive together rather than one per channel because merging is a
/// property of the set: a panel that arrived a frame late would be a shape
/// that fused with its neighbours a frame late.
class GlassContainerProperties {
  GlassContainerProperties({
    this.theme,
    this.spacing,
    this.style,
    this.tintColor,
    this.panels,
  });

  NativeTheme? theme;

  /// The proximity at which neighbouring panels begin to merge.
  ///
  /// Zero is the system's own default and is not "off": AppKit documents zero
  /// as still batching the panels into one render pass while declining to
  /// distort them toward each other.
  double? spacing;

  NativeGlassStyle? style;
  int? tintColor;
  List<GlassPanelGeometry?>? panels;
}

@HostApi()
abstract class GlassContainerApi {
  void setProperties(GlassContainerProperties properties);
}

// ---------------------------------------------------------------------------
// CupertinoPicker — UIPickerView, iOS only
// ---------------------------------------------------------------------------

class PickerProperties {
  PickerProperties({
    this.theme,
    this.textDirection,
    this.titles,
    this.selectedIndex,
    this.itemExtent,
    this.fontSize,
    this.fontWeight,
    this.foregroundColor,
    this.backgroundColor,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// One row title per child, in order.
  List<String>? titles;

  int? selectedIndex;
  double? itemExtent;

  double? fontSize;
  NativeFontWeight? fontWeight;
  int? foregroundColor;
  int? backgroundColor;
}

@HostApi()
abstract class PickerApi {
  void setProperties(PickerProperties properties);
}

@FlutterApi()
abstract class PickerEvents {
  void onSelectedIndexChanged(int index);
}

// ---------------------------------------------------------------------------
// CupertinoDatePicker and CupertinoTimerPicker — UIDatePicker / NSDatePicker
// ---------------------------------------------------------------------------

/// What the picker picks. `countDownTimer` is `CupertinoTimerPicker`, which is
/// iOS-only: `NSDatePicker` has no countdown mode.
enum NativeDatePickerMode { time, date, dateAndTime, countDownTimer }

class DatePickerProperties {
  DatePickerProperties({
    this.theme,
    this.textDirection,
    this.mode,
    this.initialMilliseconds,
    this.minimumDate,
    this.maximumDate,
    this.minuteInterval,
    this.backgroundColor,
    this.locale,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  NativeDatePickerMode? mode;

  /// Milliseconds since the epoch. Milliseconds rather than a `DateTime`
  /// because the native side wants a `TimeInterval` and this is the one
  /// representation neither platform has to parse.
  int? initialMilliseconds;
  int? minimumDate;
  int? maximumDate;

  int? minuteInterval;
  int? backgroundColor;

  /// An IETF BCP 47 language tag, from `Localizations.maybeLocaleOf`.
  String? locale;
}

@HostApi()
abstract class DatePickerApi {
  void setProperties(DatePickerProperties properties);
}

@FlutterApi()
abstract class DatePickerEvents {
  /// The picker moved to this instant, in milliseconds since the epoch.
  void onChanged(int milliseconds);
}

// ---------------------------------------------------------------------------
// CupertinoSegmentedControl and CupertinoSlidingSegmentedControl —
// UISegmentedControl / NSSegmentedControl
// ---------------------------------------------------------------------------

/// Which of upstream's two segmented controls this is.
///
/// Both are one `UISegmentedControl`; they differ in chrome, and in that the
/// bordered one draws its own border colour.
enum NativeSegmentedStyle { sliding, bordered }

class NativeSegment {
  NativeSegment({this.title, this.symbol, this.enabled});

  /// The segment's text, when its child is a `Text`.
  String? title;

  /// An SF Symbol name, when its child is a `CupertinoIcon`.
  String? symbol;

  bool? enabled;
}

class SegmentedControlProperties {
  SegmentedControlProperties({
    this.theme,
    this.textDirection,
    this.segments,
    this.selectedIndex,
    this.style,
    this.momentary,
    this.proportionalWidth,
    this.fontSize,
    this.fontWeight,
    this.thumbColor,
    this.backgroundColor,
    this.borderColor,
    this.foregroundColor,
    this.selectedForegroundColor,
    this.disabledForegroundColor,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  List<NativeSegment>? segments;

  /// The selected segment, or -1 for none. -1 rather than null because
  /// `UISegmentedControl` spells "nothing selected" as
  /// `noSegment`, and a null here would be indistinguishable from
  /// "unchanged".
  int? selectedIndex;

  NativeSegmentedStyle? style;

  /// Whether a segment springs back rather than staying selected.
  bool? momentary;

  /// Whether segments are sized to their content rather than evenly.
  bool? proportionalWidth;

  double? fontSize;
  NativeFontWeight? fontWeight;

  int? thumbColor;
  int? backgroundColor;
  int? borderColor;
  int? foregroundColor;
  int? selectedForegroundColor;
  int? disabledForegroundColor;
}

@HostApi()
abstract class SegmentedControlApi {
  void setProperties(SegmentedControlProperties properties);
}

@FlutterApi()
abstract class SegmentedControlEvents {
  void onValueChanged(int index);
}

// ---------------------------------------------------------------------------
// CupertinoTabBar — UITabBar, iOS only
// ---------------------------------------------------------------------------

class NativeTabBarItem {
  NativeTabBarItem({this.symbol, this.selectedSymbol, this.label, this.tooltip});

  /// The item's SF Symbol name.
  String? symbol;

  /// The symbol shown while this item is the current one, if it differs.
  String? selectedSymbol;

  String? label;
  String? tooltip;
}

class TabBarProperties {
  TabBarProperties({
    this.theme,
    this.textDirection,
    this.items,
    this.currentIndex,
    this.iconSize,
    this.enabled,
    this.activeColor,
    this.inactiveColor,
    this.backgroundColor,
    this.translucent,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  List<NativeTabBarItem>? items;
  int? currentIndex;
  double? iconSize;

  /// Whether taps have a handler.
  bool? enabled;

  int? activeColor;
  int? inactiveColor;
  int? backgroundColor;

  /// Whether the bar's own material shows through it.
  bool? translucent;
}

@HostApi()
abstract class TabBarApi {
  void setProperties(TabBarProperties properties);
}

@FlutterApi()
abstract class TabBarEvents {
  void onTap(int index);
}

// ---------------------------------------------------------------------------
// CupertinoTextField and CupertinoSearchTextField — UITextField /
// NSTextField, UISearchTextField / NSSearchField
// ---------------------------------------------------------------------------

/// What the field draws around itself.
///
/// `system` is the platform's own border — a `UITextField` rounded rect, a
/// bezeled `NSTextField` — and is what a field left at upstream's defaults
/// gets. `custom` means the Dart side is supplying the border colour, width
/// and radius and the native chrome must get out of the way. `plain` is a
/// field with `decoration: null`.
///
/// `plain` rather than `none`, and the same below for
/// [NativeTextCapitalization.off] and [NativeTextInputAction.noAction], for a
/// Swift reason worth stating once. Every one of these fields is optional, and
/// in Swift a `case .none` or an `== .none` against an optional enum binds to
/// `Optional.none` — nil — and not to the enum's own `none`. The switch form
/// at least fails to compile as non-exhaustive; the comparison form compiles
/// and quietly asks the wrong question. There is no spelling of `none` that is
/// safe in both languages, so the case is named something else.
enum NativeTextFieldChrome { system, plain, custom }

/// When the clear button appears, mirroring `OverlayVisibilityMode`.
enum NativeOverlayVisibilityMode { never, editing, notEditing, always }

/// The keyboard a field asks for. One case per `TextInputType` that has a
/// `UIKeyboardType`; everything else is [text].
enum NativeKeyboardType {
  text,
  number,
  phone,
  email,
  url,
  visiblePassword,
  name,
  streetAddress,
}

/// The return key's action, mirroring `TextInputAction`.
enum NativeTextInputAction {
  /// `TextInputAction.none`, renamed; see [NativeTextFieldChrome].
  noAction,
  unspecified,
  done,
  go,
  search,
  send,
  next,
  previous,
  continueAction,
  join,
  route,
  emergencyCall,
  newline,
}

/// Mirrors `TextCapitalization`.
///
/// `off` is `TextCapitalization.none`, renamed; see [NativeTextFieldChrome].
enum NativeTextCapitalization { off, words, sentences, characters }

/// Mirrors `TextAlign`.
enum NativeTextAlign { left, right, center, justify, start, end }

/// The `AutofillHints` values that have a `UITextContentType`.
///
/// A closed set rather than a free string: a hint the system does not know is
/// not a hint, and an enum makes that a compile error instead of a silently
/// ignored field. `UITextField` takes one `textContentType`, not a list, so
/// the Dart side sends the first hint that maps.
///
/// All thirty of them, and the count matters: these mirror the `AutofillHints`
/// values that have a `UITextContentType`, one for one, and a missing case is
/// a field that quietly stops autofilling rather than one that fails.
enum NativeAutofillHint {
  name,
  namePrefix,
  givenName,
  middleName,
  familyName,
  nameSuffix,
  nickname,
  jobTitle,
  organizationName,
  location,
  fullStreetAddress,
  streetAddressLine1,
  streetAddressLine2,
  addressCity,
  addressState,
  addressCityAndState,
  countryName,
  postalCode,
  telephoneNumber,
  email,
  url,
  creditCardNumber,
  username,
  password,
  newPassword,
  oneTimeCode,
  birthday,
  birthdayDay,
  birthdayMonth,
  birthdayYear,
}

class TextFieldProperties {
  TextFieldProperties({
    this.theme,
    this.textDirection,
    this.text,
    this.textRevision,
    this.inputAccessoryItems,
    this.inputAccessoryTintColor,
    this.selectionStart,
    this.selectionEnd,
    this.placeholder,
    this.searchStyle,
    this.chrome,
    this.enabled,
    this.readOnly,
    this.obscureText,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization,
    this.textAlign,
    this.autocorrect,
    this.enableSuggestions,
    this.smartDashes,
    this.smartQuotes,
    this.maxLength,
    this.clearButtonMode,
    this.keyboardAppearance,
    this.autofillHint,
    this.fontSize,
    this.fontWeight,
    this.letterSpacing,
    this.foregroundColor,
    this.placeholderColor,
    this.placeholderFontSize,
    this.cursorColor,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth,
    this.borderRadius,
    this.contentInsets,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  String? text;

  /// Which revision of [text] this is, counted by the Dart side.
  ///
  /// Bumped only when the *caller* changes the text, never for the echo of a
  /// keystroke the native field originated. It is what lets the platform view
  /// tell the two apart, which comparing [text] cannot do: during fast typing
  /// the echo for `'hell'` reaches a field that already holds `'hello75'`, and
  /// the two strings differ, so a value comparison assigns the stale one and
  /// destroys the characters typed in flight. Comparing against the last text
  /// *pushed* fails the other way: a caller re-assigning a value the field
  /// once held would be read as an echo and ignored. A counter is the only
  /// thing that answers "did the caller ask for this" in every order. See #76.
  ///
  /// Null where the Dart side is not tracking revisions, which no caller in
  /// this package does; the platform views treat a null as "apply it", so an
  /// untracked push behaves as it did before this field existed.
  int? textRevision;

  /// The bar to put above the keyboard, as `inputAccessoryView`.
  ///
  /// The same slots a `CupertinoToolbar` takes, because the bar above an iOS
  /// keyboard is a `UIToolbar` -- that is what `inputAccessoryView` is nearly
  /// always set to, and the one this package already knows how to build.
  ///
  /// Null is the ordinary case: no bar. An empty list is not the same thing and
  /// is refused on the Dart side rather than sent, because a `UIToolbar` with
  /// no items is a visible empty bar above the keyboard, not the absence of
  /// one.
  ///
  /// macOS reads this and does nothing with it: there is no keyboard for a bar
  /// to sit above, and a Mac form puts the same affordances in the window. The
  /// Dart side never sends it there.
  List<NativeToolbarItem>? inputAccessoryItems;

  /// `UIToolbar.tintColor` for the accessory bar, if one is set.
  int? inputAccessoryTintColor;

  /// The selection, in UTF-16 code units. Both ends are always sent together
  /// and are the caret position when they are equal.
  int? selectionStart;
  int? selectionEnd;

  String? placeholder;

  /// Whether this is a `CupertinoSearchTextField`, and so a
  /// `UISearchTextField` or `NSSearchField` rather than a plain field.
  bool? searchStyle;

  NativeTextFieldChrome? chrome;

  bool? enabled;
  bool? readOnly;
  bool? obscureText;

  NativeKeyboardType? keyboardType;
  NativeTextInputAction? textInputAction;
  NativeTextCapitalization? textCapitalization;
  NativeTextAlign? textAlign;

  bool? autocorrect;
  bool? enableSuggestions;

  /// Whether the system turns straight quotes into curly ones, and "--" into
  /// a dash.
  ///
  /// Carried rather than defaulted, for the same reason as
  /// [TextViewProperties.smartDashes]: upstream decides it, and both default
  /// to **enabled** unless `obscureText` is on.
  ///
  /// The two platforms need this for opposite reasons, measured rather than
  /// assumed:
  ///
  ///  * on iOS, `UITextField.smartQuotesType` and `smartDashesType` both
  ///    default to `.default` (raw value 0), which leaves the decision to the
  ///    keyboard and is usually "on". So the common case already agreed with
  ///    upstream and only an explicit `disabled` was being dropped.
  ///  * on macOS the properties are not on `NSTextField` at all -- it does not
  ///    respond to `isAutomaticQuoteSubstitutionEnabled`. Substitution belongs
  ///    to the window's **field editor**, the `NSTextView` that
  ///    `currentEditor()` returns while the field is being edited, and there
  ///    both default to **false**. So the macOS field was doing no
  ///    substitution at all, and disagreed with upstream's default as well as
  ///    with an explicit one.
  ///
  /// One consequence of where the macOS properties live: a window has a
  /// single field editor, shared by every field in it, so this has to be set
  /// each time the field begins editing rather than once when it is built.
  bool? smartDashes;
  bool? smartQuotes;

  /// Null when unlimited, or when `maxLengthEnforcement` leaves enforcement to
  /// Dart.
  int? maxLength;

  NativeOverlayVisibilityMode? clearButtonMode;

  /// `UIKeyboardAppearance`, which is iOS-only.
  NativeBrightness? keyboardAppearance;

  NativeAutofillHint? autofillHint;

  double? fontSize;
  NativeFontWeight? fontWeight;
  double? letterSpacing;

  int? foregroundColor;
  int? placeholderColor;
  double? placeholderFontSize;
  int? cursorColor;
  int? backgroundColor;

  int? borderColor;
  double? borderWidth;
  double? borderRadius;
  NativeEdgeInsets? contentInsets;
}

@HostApi()
abstract class TextFieldApi {
  void setProperties(TextFieldProperties properties);

  /// Makes the native field first responder.
  void focus();

  /// Gives up first responder.
  void unfocus();
}

@FlutterApi()
abstract class TextFieldEvents {
  /// The field's text or selection moved.
  void onChanged(String text, int selectionStart, int selectionEnd);

  /// The return key was pressed.
  void onSubmitted(String text);

  /// The field was tapped.
  ///
  /// `CupertinoTextField.onTap` is reported from here rather than from a
  /// Flutter `GestureDetector`, because the tap lands on the native field and
  /// never reaches Flutter's gesture arena.
  void onTap();

  /// An item in the keyboard accessory bar was tapped, by its index in
  /// `inputAccessoryItems`. Spacers are counted and never report, exactly as
  /// [ToolbarEvents.onItemPressed] counts them.
  void onAccessoryItemPressed(int index);

  /// First-responder status changed.
  ///
  /// The one real focus event in this schema: unlike the embedded controls,
  /// a native text field owns its own first-responder status and the keyboard
  /// that comes with it.
  void onFocusChange(bool focused);
}

// ---------------------------------------------------------------------------
// CupertinoAlertDialog and CupertinoActionSheet — UIAlertController / NSAlert
// ---------------------------------------------------------------------------

/// Which of the two `UIAlertController` styles this is.
///
/// `NSAlert` has only one shape, so macOS distinguishes these by button
/// layout: an alert's buttons are a row and so are reversed into AppKit's
/// trailing-first order, while an action sheet's are a stacked list and keep
/// the order Dart sent.
enum NativeAlertStyle { alert, actionSheet }

/// A button's role, mapping to `UIAlertAction.Style` and to the key
/// equivalents `NSAlert` gives its buttons.
enum NativeAlertActionStyle { normal, cancel, destructive }

class NativeAlertAction {
  NativeAlertAction({this.title, this.style, this.enabled, this.preferred});

  String? title;
  NativeAlertActionStyle? style;

  /// False when the action has no handler, which both systems draw as a
  /// disabled button.
  bool? enabled;

  /// Whether this is the action the system should promote — the default
  /// button, bold on iOS and return-keyed on macOS.
  ///
  /// When no action is preferred, neither platform may promote one of its own
  /// accord: `NSAlert` promotes its first button unless told otherwise, and
  /// undoing that is the native side's job.
  bool? preferred;
}

class NativeAlertRequest {
  NativeAlertRequest({
    this.id,
    this.style,
    this.title,
    this.message,
    this.actions,
    this.brightness,
  });

  /// Identifies this alert for [AlertApi.dismiss]. Assigned by the Dart side,
  /// which is the only side that knows when the widget leaves the tree.
  int? id;

  NativeAlertStyle? style;
  String? title;
  String? message;

  /// The buttons, in the order the system should show them.
  List<NativeAlertAction>? actions;

  /// The appearance to pin the modal to, or null to leave it alone.
  ///
  /// Null is the normal case and the point of it: the system's own alert
  /// follows the system's appearance, and forcing one on it because the app
  /// did not name a brightness is the kind of invented default that makes a
  /// native control stop looking native. Only a `CupertinoTheme` that was
  /// given an explicit brightness sends one.
  NativeBrightness? brightness;
}

@HostApi()
abstract class AlertApi {
  /// Presents the alert and completes with the index of the button the user
  /// chose, or null if it was dismissed without one.
  @async
  int? present(NativeAlertRequest request);

  /// Takes down the alert presented under [id], if it is still up.
  void dismiss(int id);
}

// ---------------------------------------------------------------------------
// CupertinoMenuAnchor — NSMenu, macOS only
// ---------------------------------------------------------------------------

class NativeMenuItem {
  NativeMenuItem({
    this.separator,
    this.title,
    this.subtitle,
    this.symbol,
    this.destructive,
    this.enabled,
  });

  /// Whether this item is a separator rather than a command, in which case
  /// every other field is ignored.
  bool? separator;

  String? title;
  String? subtitle;

  /// An SF Symbol name for the item's image.
  String? symbol;

  bool? destructive;
  bool? enabled;
}

class NativeMenuRequest {
  NativeMenuRequest({this.id, this.items, this.anchor, this.brightness});

  /// Identifies this menu for [MenuApi.dismiss].
  int? id;

  List<NativeMenuItem>? items;

  /// Where the menu hangs from, in logical pixels measured from the top-left
  /// of the Flutter view, which is what the native side converts from.
  NativeRect? anchor;

  /// The appearance to pin the menu to, or null to follow the system. See
  /// [NativeAlertRequest.brightness].
  NativeBrightness? brightness;
}

@HostApi()
abstract class MenuApi {
  /// Pops the menu up and completes with the index of the item the user chose,
  /// or null if it was dismissed without one.
  @async
  int? show(NativeMenuRequest request);

  /// Takes down the menu popped up under [id], if it is still open.
  void dismiss(int id);
}

// ---------------------------------------------------------------------------
// The presenters that are not modal
// ---------------------------------------------------------------------------
//
// An alert and a menu complete: they go up, the user chooses, one value comes
// back. The four below do not all work that way, and the schema has to say
// which is which rather than pretend they are uniform.
//
// The share sheet and the file picker complete, so they are `@async` host
// methods like the alert's. The colour and font pickers do not: on macOS they
// are `NSColorPanel` and `NSFontPanel`, which are *shared, app-wide, modeless*
// panels -- one per application, not one per call -- and they stream changes
// for as long as they are open rather than returning anything. On iOS the
// matching controllers are modal, but a `UIColorPickerViewController` also
// reports every colour the user moves through, not only the last one, and a
// caller painting a preview wants those. So both pickers are a void `present`
// plus a `@FlutterApi` of events, keyed by the request's own id exactly as a
// control's channel is keyed by its platform-view id.

/// One thing a share sheet is given.
///
/// Exactly one field is set. The three are not interchangeable to either
/// system: `UIActivityViewController` and `NSSharingServicePicker` both offer a
/// different set of destinations for a URL than for the text of one, and a file
/// is offered to things that take files.
class NativeShareItem {
  NativeShareItem({this.text, this.url, this.filePath});

  String? text;

  /// A link, as its string. Sent down as a string rather than parsed on this
  /// side because what both systems want is their own URL type, and a string
  /// that neither can parse should fail on the side that knows the rules.
  String? url;

  /// A file on disk, by path.
  String? filePath;
}

class NativeShareRequest {
  NativeShareRequest({
    this.id,
    this.items,
    this.subject,
    this.excludedActivityTypes,
    this.anchor,
    this.brightness,
  });

  /// Identifies this sheet for [ShareApi.dismiss].
  int? id;

  List<NativeShareItem>? items;

  /// The subject line a destination that has one should use -- Mail, mostly.
  ///
  /// iOS only, and not for want of plumbing: `UIActivityViewController` takes
  /// it through `UIActivityItemSource`, and `NSSharingServicePicker` has no
  /// equivalent at all. A Mac's sharing services read the subject from the
  /// items themselves.
  String? subject;

  /// Activity types to leave out of the sheet, as
  /// `UIActivity.ActivityType` raw values -- "com.apple.UIKit.activity.Print"
  /// and the like.
  ///
  /// iOS only. `NSSharingServicePicker` filters through a delegate that is
  /// handed the services, so the same list cannot be applied blind; a Mac
  /// caller gets the whole picker.
  List<String>? excludedActivityTypes;

  /// What the sheet points at, in logical pixels from the top-left of the
  /// Flutter view. See [NativeMenuRequest.anchor].
  ///
  /// Required in practice rather than by type: on iPad a
  /// `UIActivityViewController` is a popover and UIKit raises if it has
  /// nothing to point at, and `NSSharingServicePicker` shows relative to a
  /// rect in a view. A null anchor is answered with the Flutter view's own
  /// bottom centre, which is where a phone's sheet comes from anyway.
  NativeRect? anchor;

  /// The appearance to pin the sheet to, or null to follow the system. See
  /// [NativeAlertRequest.brightness].
  ///
  /// iOS only, and unlike `subject` and `excludedActivityTypes` this one is not
  /// a matter of the API: `NSSharingServicePicker` has no appearance property
  /// and the picker is not a view this plugin owns, so the only lever would be
  /// setting `appearance` on the Flutter view -- recolouring the whole app's
  /// content in order to position a popover. The macOS side ignores it.
  NativeBrightness? brightness;
}

class NativeShareResult {
  NativeShareResult({this.completed, this.activityType});

  /// Whether the user actually shared, as against dismissing the sheet.
  bool? completed;

  /// What they shared to: the `UIActivity.ActivityType` raw value on iOS, the
  /// `NSSharingService.title` on macOS.
  ///
  /// Null when nothing was chosen, and also when the system declines to say --
  /// iOS reports no activity type for some extensions.
  String? activityType;
}

@HostApi()
abstract class ShareApi {
  /// Puts the sheet up and completes when it goes away.
  @async
  NativeShareResult present(NativeShareRequest request);

  /// Takes the sheet down, if it is still up.
  void dismiss(int id);
}

class NativeColorPickerRequest {
  NativeColorPickerRequest({
    this.id,
    this.initialColor,
    this.supportsAlpha,
    this.title,
    this.anchor,
    this.brightness,
  });

  /// Identifies this picker for [ColorPickerApi.dismiss], and is the suffix
  /// its [ColorPickerEvents] channel is bound under.
  int? id;

  /// The colour to open on, as `NativeColor`'s own encoding.
  int? initialColor;

  /// Whether the picker offers an opacity control.
  /// `UIColorPickerViewController.supportsAlpha` and
  /// `NSColorPanel.showsAlpha`.
  ///
  /// The macOS one is a property of the shared panel, so setting it here
  /// changes it for the whole application until something changes it back --
  /// which is a property of `NSColorPanel`, not a choice this package made.
  bool? supportsAlpha;

  /// The picker's title.
  ///
  /// `UIColorPickerViewController.title` and `NSColorPanel.title`. The macOS
  /// one is the shared panel's, so it stays until something sets it again --
  /// the same leak `supportsAlpha` has, and the reason a null title is left
  /// alone rather than written through as an empty string.
  String? title;

  /// Where the picker comes from, in logical pixels from the top-left of the
  /// Flutter view. iPad popovers need it; `NSColorPanel` is a free-floating
  /// window and ignores it.
  NativeRect? anchor;

  /// The appearance to pin the picker to, or null to follow the system. See
  /// [NativeAlertRequest.brightness].
  ///
  /// On macOS this is the shared panel's `appearance` and it leaks exactly as
  /// [supportsAlpha] does: measured, it survives the panel being closed and
  /// reopened, so a picker that pinned itself dark leaves the next one dark.
  /// Which is why null is left alone instead of being written through.
  NativeBrightness? brightness;
}

@HostApi()
abstract class ColorPickerApi {
  /// Opens the picker. Returns as soon as it is up, not when it closes: what
  /// the user does arrives through [ColorPickerEvents].
  void present(NativeColorPickerRequest request);

  /// Closes the picker opened under [id], if this package still has it open.
  void dismiss(int id);
}

@FlutterApi()
abstract class ColorPickerEvents {
  /// A colour the user has moved to, in `NativeColor`'s encoding.
  ///
  /// Sent for every colour, not only the one they settle on, because that is
  /// what both systems report and a caller painting a live preview needs them.
  void onChanged(int color);

  /// The picker has closed.
  ///
  /// On macOS this fires when the panel's window closes. It does *not* fire
  /// because another part of the application took the shared panel over, which
  /// it can: `NSColorPanel` has one instance and whoever asks last owns it,
  /// and measured, a takeover is invisible from the losing side -- no
  /// notification, no close, nothing to observe.
  ///
  /// It does fire, though, when the *second* call through this package
  /// supersedes the first. Not for symmetry: a handle that never reaches a
  /// terminal state is a handle whose event channel is never torn down, and
  /// this package knows about its own second call where it cannot know about
  /// anyone else's.
  void onClosed();
}

/// The font a picker came back with.
///
/// Not a font object: a `UIFontDescriptor` and an `NSFont` have no Flutter
/// counterpart, and a `TextStyle` cannot be built from either without going
/// through names and numbers anyway. So this is the part of the selection
/// Flutter can actually act on.
class NativeFontSelection {
  NativeFontSelection({
    this.familyName,
    this.postScriptName,
    this.size,
    this.bold,
    this.italic,
  });

  /// The family, which is what `TextStyle.fontFamily` takes.
  String? familyName;

  /// The specific face within the family, as the system names it -- the
  /// `NSFontNameAttribute` / `postscriptName`. Carried because a family plus a
  /// weight does not identify a face: "Helvetica Neue Condensed Black" is one
  /// of the fourteen faces `availableMembers(ofFontFamily:)` reports under
  /// that one family name on macOS 27, and the family itself is all
  /// `TextStyle.fontFamily` can carry.
  String? postScriptName;

  /// Points, in the system's own unit, which is the same as Flutter's logical
  /// pixel on both platforms.
  double? size;

  /// The two traits that survive the trip.
  ///
  /// `UIFontDescriptor.SymbolicTraits` and `NSFontTraitMask` both carry more --
  /// condensed, expanded, monospace, a nine-step weight -- and none of the rest
  /// has a `TextStyle` field to land in. A caller who needs them has
  /// [postScriptName], which names the face exactly.
  bool? bold;
  bool? italic;
}

class NativeFontPickerRequest {
  NativeFontPickerRequest({
    this.id,
    this.initialFont,
    this.anchor,
    this.brightness,
  });

  /// Identifies this picker for [FontPickerApi.dismiss], and is the suffix its
  /// [FontPickerEvents] channel is bound under.
  int? id;

  /// The font to open on, or null to open on whatever the system offers.
  NativeFontSelection? initialFont;

  /// Where the picker comes from. See [NativeColorPickerRequest.anchor].
  NativeRect? anchor;

  /// The appearance to pin the picker to, or null to follow the system. See
  /// [NativeAlertRequest.brightness].
  NativeBrightness? brightness;
}

@HostApi()
abstract class FontPickerApi {
  /// Opens the picker. What the user does arrives through
  /// [FontPickerEvents], for the reason [ColorPickerApi.present] gives.
  void present(NativeFontPickerRequest request);

  /// Closes the picker opened under [id], if this package still has it open.
  void dismiss(int id);
}

@FlutterApi()
abstract class FontPickerEvents {
  /// The font the user has chosen.
  ///
  /// Once on iOS, where `UIFontPickerViewController` is modal and reports the
  /// one selection it was dismissed with. Repeatedly on macOS, where
  /// `NSFontPanel` is modeless and sends `changeFont(_:)` as the user moves
  /// through the list.
  void onChanged(NativeFontSelection font);

  /// The picker has closed. See [ColorPickerEvents.onClosed].
  void onClosed();
}

/// What a file picker is for.
///
/// Three different system classes, not three configurations of one:
/// `UIDocumentPickerViewController` opens in two of these modes and cannot
/// save, and macOS splits open and save across `NSOpenPanel` and
/// `NSSavePanel`.
enum NativeFilePickerMode { openFile, openDirectory, save }

class NativeFilePickerRequest {
  NativeFilePickerRequest({
    this.id,
    this.mode,
    this.allowsMultiple,
    this.allowedExtensions,
    this.suggestedName,
    this.initialDirectory,
    this.anchor,
    this.brightness,
  });

  /// Identifies this picker for [FilePickerApi.dismiss].
  int? id;

  NativeFilePickerMode? mode;

  /// Whether more than one file may be chosen. Ignored when saving.
  bool? allowsMultiple;

  /// What may be chosen, as bare file extensions -- "png", "pdf" -- without
  /// the dot.
  ///
  /// Extensions rather than the UTIs both systems actually want, because a
  /// `UTType` identifier is not something a Flutter caller has any way to know
  /// and is not the same string on both platforms for everything. The native
  /// side turns each one into the system's type for that extension; an
  /// extension the system has no type for is dropped rather than failing the
  /// whole call, and the native side's own documentation says so. Null or
  /// empty means everything.
  List<String>? allowedExtensions;

  /// The name to put in the save field. Saving only.
  String? suggestedName;

  /// The directory to open in, by path, or null for wherever the system last
  /// left the user.
  String? initialDirectory;

  /// Where the picker comes from, and dead in the normal path on both
  /// platforms — kept because it costs nothing and a popover with no source
  /// raises.
  ///
  /// Unlike the other three, this picker is never a popover. A
  /// `UIDocumentPickerViewController` is a form sheet on iPad and a page sheet
  /// on iPhone, so there is nothing to point at; and on macOS a panel is
  /// either a sheet AppKit centres on its parent or a free-standing window the
  /// window server places, neither of which takes a rect at all.
  NativeRect? anchor;

  /// The appearance to pin the picker to, or null to follow the system. See
  /// [NativeAlertRequest.brightness].
  ///
  /// Both pickers here are hosted out of process --
  /// `com.apple.appkit.xpc.openAndSavePanelService` -- so this reaches what
  /// the host process draws and may not reach the file list itself. Set
  /// anyway; null, which is the common case, asks for nothing either way.
  NativeBrightness? brightness;
}

@HostApi()
abstract class FilePickerApi {
  /// Puts the picker up and completes with the paths chosen, empty if the user
  /// cancelled.
  ///
  /// The paths are readable when they arrive, which on iOS is work rather than
  /// a given: a `UIDocumentPickerViewController` hands back security-scoped
  /// URLs that are valid only inside a
  /// `startAccessingSecurityScopedResource` pair, and a path out of one is
  /// useless to Dart's `File`. The two open modes answer that differently,
  /// because the right answer differs:
  ///
  ///  * [NativeFilePickerMode.openFile] copies each chosen file into the app's
  ///    own temporary directory and returns *that* path -- a copy the caller
  ///    owns, rather than a reference it has no right to read. A copy that
  ///    fails drops that one file rather than failing the call, so a caller
  ///    handed fewer paths than the user chose knows why.
  ///  * [NativeFilePickerMode.openDirectory] does not copy. Copying a folder
  ///    tree into `tmp` is the wrong answer above trivial sizes, and it throws
  ///    away the thing the user actually granted, which is access to *that*
  ///    folder. So the scope is opened and left open, and the folder's real
  ///    path is returned: the sandbox extension is process-wide, so Dart's
  ///    `Directory` works under it knowing nothing about any of this. The
  ///    costs, which the Dart side documents: nothing releases the scope but
  ///    the app exiting, and the path must not be persisted across launches --
  ///    the durable form is a security-scoped bookmark, which this schema has
  ///    no field for.
  @async
  List<String> present(NativeFilePickerRequest request);

  /// Takes the picker down, if it is still up.
  void dismiss(int id);
}

// ---------------------------------------------------------------------------
// The framework views
// ---------------------------------------------------------------------------
//
// `WKWebView`, `MKMapView` and `PHPickerViewController`: three classes that
// bring a whole Apple framework with them rather than a control. Two are
// embedded and one is presented, so they do not share a shape; what they share
// is that the hard part is deciding what to expose.
//
// Each of these schemas is deliberately narrow, and #52 says why: unlike every
// control in this package, all three are already covered by an existing plugin
// -- `webview_flutter` and `image_picker` are flutter.dev's own, and the latter
// is a `PHPickerViewController` underneath. These exist so that an app already
// on this package can drop a page or a map in without taking another
// dependency. Anything past what is here means reaching for those plugins, and
// the Dart doc of each widget says so by name.

/// How a `CupertinoWebView` was asked to load.
///
/// Two cases rather than one nullable field: `loadHTMLString(_:baseURL:)` and
/// `load(URLRequest)` are different calls with different security models --
/// an HTML string has whatever origin its base URL gives it, and no base URL
/// means it can reach nothing.
enum NativeWebContentKind { url, html }

class WebViewProperties {
  WebViewProperties({
    this.theme,
    this.textDirection,
    this.contentKind,
    this.content,
    this.baseUrl,
    this.allowsBackForwardGestures,
    this.scrollEnabled,
    this.opaque,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// Which of the two load calls [content] is for.
  NativeWebContentKind? contentKind;

  /// The URL to load, or the HTML to render, as [contentKind] says.
  ///
  /// A push whose content equals what the view is already showing does not
  /// reload: a reload would throw away the user's scroll position and any form
  /// they had half filled in, and a rebuild that changed some other property
  /// must not do that. `CupertinoWebView.reload` is how a caller asks for one
  /// on purpose.
  String? content;

  /// The origin an HTML string is loaded against, for
  /// `loadHTMLString(_:baseURL:)`.
  ///
  /// Null means no base URL, which is not a neutral default -- it is the
  /// restrictive one. HTML loaded with no base URL cannot fetch a stylesheet,
  /// an image or a script from anywhere, so a caller who wants their own
  /// assets has to name an origin and know what they are doing. Unread when
  /// [contentKind] is `url`.
  String? baseUrl;

  /// Whether a swipe from the edge goes back in history.
  /// `WKWebView.allowsBackForwardNavigationGestures`, which is false by
  /// default on both platforms.
  ///
  /// Worth leaving off inside a Flutter route: an edge swipe is also how a
  /// `CupertinoPageRoute` is popped, and a web view that claims the gesture
  /// takes it away from the navigator.
  bool? allowsBackForwardGestures;

  /// Whether the page scrolls.
  ///
  /// iOS only, and it is `scrollView.isScrollEnabled` on the underlying
  /// `UIScrollView`. A Mac's `WKWebView` has no scroll view to reach, so the
  /// macOS side ignores this -- the page scrolls, and a caller who wants
  /// otherwise has to say so in CSS.
  bool? scrollEnabled;

  /// Whether the view draws its own background.
  ///
  /// False lets a page with a transparent body show Flutter through it, which
  /// is the only way to put a web view on a themed surface without a white
  /// flash on every load. iOS is `isOpaque` on the view; macOS is
  /// `setValue(false, forKey: "drawsBackground")`, which is the long-standing
  /// private-ish route and the native side says as much.
  bool? opaque;
}

@HostApi()
abstract class WebViewApi {
  void setProperties(WebViewProperties properties);

  /// Runs [javaScript] in the page and completes with its result as a string.
  ///
  /// A string rather than a typed value because `evaluateJavaScript` answers
  /// `Any?` -- a number, a string, a boolean, a dictionary, an array or an
  /// `NSNull` -- and Pigeon has no union to land that in. The conversions were
  /// measured rather than assumed, and two of them are not what the obvious
  /// code would produce:
  ///
  ///  * A boolean arrives as `__NSCFBoolean`, whose `stringValue` is **"1"**
  ///    for true -- indistinguishable from the number 1. It is identified by
  ///    `CFGetTypeID` instead and sent as "true" or "false".
  ///  * A dictionary or an array is run through `JSONSerialization` where it
  ///    will go, because the alternative is an Objective-C `description` in
  ///    property-list syntax that no Dart caller can parse. A caller who means
  ///    to parse the result should still have the script `JSON.stringify` it,
  ///    since that is the only form guaranteed to come back.
  ///
  /// Null covers more than "evaluated to nothing": JavaScript `null`,
  /// `undefined`, `void 0` and a statement with no value all arrive as null,
  /// the first as an `NSNull` and the rest as a literal nil. `JSON.stringify`
  /// is how a caller tells them apart -- "null" against nothing at all.
  ///
  /// A script that throws is an error rather than a null result. Measured: it
  /// is `WKErrorDomain` 4 for every such script and its `localizedDescription`
  /// is the generic "A JavaScript exception occurred" in all cases, with the
  /// real message in `userInfo["WKJavaScriptExceptionMessage"]`, which
  /// `WKError.h` does not publish as a constant. The native side digs that out
  /// so the error says what actually went wrong.
  @async
  String? evaluateJavaScript(String javaScript);

  /// Goes back or forward in history, if there is anywhere to go.
  ///
  /// Answers whether it moved, so a caller does not have to track
  /// [WebViewEvents.onHistoryChanged] to know.
  @async
  bool goBack();

  @async
  bool goForward();

  /// Loads the current content again.
  ///
  /// Not always `WKWebView.reload()`, and that is measured rather than
  /// fastidious: a page put up with `loadHTMLString` sits at `about:blank`, so
  /// `reload()` reloads `about:blank` and the page comes back **empty** --
  /// `reloadFromOrigin()` too. The one call a caller would make to refresh the
  /// page is the one that wipes it. So for [NativeWebContentKind.html] the
  /// native side re-runs `loadHTMLString` with the content it holds, and only
  /// a URL is reloaded through `reload()`.
  void reload();

  /// Stops whatever is loading now.
  ///
  /// This produces a navigation failure on the native side, not a quiet stop:
  /// see [WebViewEvents.onNavigationFailed] for why it is not reported as one.
  void stopLoading();
}

@FlutterApi()
abstract class WebViewEvents {
  /// A navigation has started, with the URL it is going to.
  void onNavigationStarted(String url);

  /// A navigation has finished. [title] is the page's own, which is often
  /// empty at this point for a page that sets it from script.
  void onNavigationFinished(String url, String? title);

  /// A navigation failed. [description] is the system's own message, in the
  /// user's language, which is the only honest thing to show them.
  ///
  /// Two delegate methods produce this -- `didFail` and
  /// `didFailProvisionalNavigation` -- and **a cancellation is not reported at
  /// all**. That is `NSURLErrorDomain` -999, and it is excluded on two measured
  /// grounds rather than one. Its description is "The operation couldn't be
  /// completed. (NSURLErrorDomain error -999.)", which is not a message to show
  /// anyone and so fails this event's own standard; and starting a load while
  /// another is in flight cancels the first with that same -999, so passing it
  /// on would report a failure every time the user navigated somewhere else.
  ///
  /// [url] comes from `userInfo[NSURLErrorFailingURLErrorKey]` and not from
  /// `webView.url`, which by then is already the page being navigated *to*:
  /// measured, at the moment a load of `/a` failed, `webView.url` was `/b`.
  /// (`NSURLErrorFailingURLStringErrorKey` was nil in the same error, so it is
  /// the URL key or nothing.)
  void onNavigationFailed(String url, String description);

  /// How far along the current load is, from 0 to 1.
  /// `WKWebView.estimatedProgress`, observed through KVO because there is no
  /// delegate call for it.
  ///
  /// Reaching 1 is not the same as finishing, in two measured ways. It arrives
  /// about a millisecond *before* `didFinish`, with `isLoading` still true --
  /// so a caller hiding a spinner on 1 hides it marginally early rather than
  /// late. And it reaches 1 for a load that was **stopped**, so it says nothing
  /// about success: [onNavigationFinished] and [onNavigationFailed] are what
  /// say how it ended.
  void onProgress(double progress);

  /// Whether going back or forward would do anything now.
  void onHistoryChanged(bool canGoBack, bool canGoForward);
}

/// `MKMapType`, less the three that are not on both platforms.
///
/// `mutedStandard` is 11.0 on both and could be here; it is left out because
/// it exists to put a developer's own overlays on top of a quietened map, and
/// overlays are explicitly not in this widget's scope. The satellite- and
/// hybrid-flyover types are left out for the same kind of reason: they are a
/// camera mode more than a map type, and this widget has no camera.
enum NativeMapType { standard, satellite, hybrid }

/// A point on the map.
class NativeCoordinate {
  NativeCoordinate({this.latitude, this.longitude});

  double? latitude;
  double? longitude;
}

/// What the map is looking at: a centre, and how much of the world is in view.
///
/// A span in degrees rather than a zoom level, because that is what
/// `MKCoordinateRegion` is. A zoom level is a tile-server idea; MapKit has
/// never had one, and inventing a conversion here would be arithmetic this
/// package made up pretending to be a system metric.
/// Out of range is fatal here, not merely wrong, which is why both sides
/// validate before anything reaches MapKit. Measured on macOS 26 and iOS 27:
/// `-[MKMapView setRegion:animated:]` raises `NSInvalidArgumentException` --
/// "Invalid Region" -- and kills the process, uncatchably from Swift, for a
/// latitude past 90, for a NaN in any field, and for a negative span. By
/// bisection the span ceiling is exactly 180 by 360: 181 by 360 and 180 by 361
/// both raise.
///
/// A span of zero is the one degenerate case MapKit is happy with: it reads it
/// as "as close as possible" and clamps to the view's closest zoom, which
/// measured identically on both platforms at 0.000213 by 0.000268 in a 400 by
/// 400 box. The clamp is a function of the box rather than of the number, so a
/// span of 1e-7 lands on the same place.
class NativeMapRegion {
  NativeMapRegion({
    this.center,
    this.latitudeSpan,
    this.longitudeSpan,
  });

  NativeCoordinate? center;
  double? latitudeSpan;
  double? longitudeSpan;
}

class NativeMapAnnotation {
  NativeMapAnnotation({this.id, this.coordinate, this.title, this.subtitle});

  /// The caller's own identifier, which comes back in
  /// [MapViewEvents.onAnnotationTapped]. Not an index: a caller that adds and
  /// removes pins would have to track index shifts, and the tap would land on
  /// the wrong pin for exactly one frame.
  String? id;

  NativeCoordinate? coordinate;
  String? title;
  String? subtitle;
}

class MapViewProperties {
  MapViewProperties({
    this.theme,
    this.textDirection,
    this.region,
    this.mapType,
    this.annotations,
    this.showsUserLocation,
    this.scrollEnabled,
    this.zoomEnabled,
    this.rotateEnabled,
    this.showsCompass,
    this.showsScale,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// Where to look. A push whose region equals the one the map is already
  /// showing does not move it -- see [WebViewProperties.content] for why a
  /// no-op push has to stay a no-op.
  ///
  /// With one wrinkle worth knowing, which is MapKit's rather than this
  /// package's: the map widens one span to its own aspect ratio, so the region
  /// it reports back is never quite the one it was given -- measured, a 0.05 by
  /// 0.05 request in a 400 by 400 box reads back as 0.05 by 0.06288. A caller
  /// that stores [MapViewEvents.onRegionChanged] and feeds it back as `region`
  /// is therefore pushing a different struct from the one it first sent, so
  /// that push is a real move. It costs one extra `setRegion`, which fires
  /// nothing further because the second one genuinely is a no-op, and then it
  /// is stable. The comparison on the native side is against the struct Dart
  /// sent and not against `map.region`, for the same reason: comparing against
  /// the map would make every push look like a move.
  NativeMapRegion? region;

  NativeMapType? mapType;

  /// The pins, by [NativeMapAnnotation.id]. A push diffs against what the map
  /// holds rather than clearing and re-adding: re-adding makes every pin drop
  /// again, which is an animation the user did not ask for.
  List<NativeMapAnnotation>? annotations;

  /// Whether to show where the user is.
  ///
  /// Setting this is what makes MapKit ask for location permission, so it is
  /// false unless a caller says otherwise, and the widget's documentation says
  /// the app needs the usage description in its Info.plist. This package does
  /// not request authorisation itself and does not report it: a caller who
  /// needs to know has `CLLocationManager` through a location plugin, and a
  /// half-answer here would be worse than none.
  bool? showsUserLocation;

  bool? scrollEnabled;
  bool? zoomEnabled;
  bool? rotateEnabled;

  /// `showsCompass` and `showsScale`, both of which exist on iOS and macOS --
  /// but with different defaults, which is the part a caller needs. Measured:
  /// `showsCompass` starts **true on iOS and false on macOS**, while
  /// `showsScale` is false on both. So null here has to mean "leave MapKit's
  /// own", rather than being filled in with a default that would quietly turn
  /// the iOS compass off.
  bool? showsCompass;
  bool? showsScale;
}

@HostApi()
abstract class MapViewApi {
  void setProperties(MapViewProperties properties);

  // Nothing else, and that has a consequence past the one #52 states. Ruling
  // out camera animation curves also rules out a plain animated pan: with the
  // region arriving only as a property, every move is `animated: false`. A map
  // that glides to a new centre needs an imperative call this API does not
  // have, which is `apple_maps_flutter`'s territory.
}

@FlutterApi()
abstract class MapViewEvents {
  /// The visible region has settled, after a pan or a zoom.
  ///
  /// Sent when the move finishes rather than throughout it:
  /// `regionDidChangeAnimated:` is the delegate call, and a region sent on
  /// every frame of a pan would be a channel message per frame.
  ///
  /// Not sent for this package's own [MapViewProperties.region] push, which is
  /// the one cause a reader might expect and the one cause excluded: Dart
  /// already knows where it asked the map to look, and reporting it back is the
  /// first half of a loop. Measured, so the guard can be exact rather than a
  /// timer: `setRegion(animated: false)` on a laid-out map fires
  /// `regionWillChange` and `regionDidChange` synchronously, inside the call,
  /// once each; the same call on a map with empty bounds -- which is every
  /// creation-parameter push, before Flutter has sized the view -- fires
  /// nothing then and one `regionDidChange` at the first real layout.
  ///
  /// It *is* sent when a relayout changes the region, because that is a change
  /// the map made and Dart has no other way to learn: measured, every resize
  /// fires it, and a 300 by 600 box reporting a 0.0249 by 0.0200 span becomes
  /// 0.01245 by 0.0400 at 600 by 300. That cannot loop, because pushing the
  /// reported region back calls `setRegion` with what the map already shows.
  void onRegionChanged(NativeMapRegion region);

  /// A pin was selected, by the [NativeMapAnnotation.id] the caller gave it.
  void onAnnotationTapped(String id);
}

/// What a photo picker is allowed to return.
///
/// Three cases rather than the fuller set `PHPickerFilter` has, and two
/// measured traps behind them. `PHPickerFilter.any(of: [])` does not answer an
/// empty filter -- it calls `abort()` inside PhotoFoundation, which is not a
/// catchable exception -- so "no filter" has to reach the configuration as nil
/// rather than as an empty combination. And on the macOS panel branch, where
/// these become `UTType`s, `videos` must map through `public.movie` and not
/// `public.video`: `public.mpeg-4` conforms to the first and not the second,
/// so filtering on `UTType.video` would hide every `.mp4` and `.mov` the user
/// owns.
enum NativePhotoFilter { images, videos, livePhotos }

class NativePhotoPickerRequest {
  NativePhotoPickerRequest({
    this.id,
    this.selectionLimit,
    this.filters,
    this.anchor,
    this.brightness,
  });

  /// Identifies this picker for [PhotoPickerApi.dismiss].
  int? id;

  /// How many assets may be chosen. `PHPickerConfiguration.selectionLimit`,
  /// where 0 means no limit and 1 is the default.
  int? selectionLimit;

  /// What may be chosen. Null or empty means everything the picker offers.
  List<NativePhotoFilter>? filters;

  /// Where the picker comes from. See [NativeFilePickerRequest.anchor]: this
  /// one is a sheet too, so the anchor is dead in the normal path.
  NativeRect? anchor;

  /// The appearance to pin the picker to, or null to follow the system. See
  /// [NativeAlertRequest.brightness].
  NativeBrightness? brightness;
}

@HostApi()
abstract class PhotoPickerApi {
  /// Puts the picker up and completes with paths to the chosen assets, empty
  /// if the user cancelled.
  ///
  /// Paths to *copies*, in the app's own temporary directory, for the reason
  /// [FilePickerApi.present] gives at greater length: a `PHPickerResult`
  /// carries an `NSItemProvider` for an asset that may be hundreds of
  /// megabytes and may not be on the device yet, and bytes in a channel
  /// message would be the wrong shape at that size. The caller owns each copy
  /// from the moment the path arrives.
  ///
  /// No photo-library authorisation is asked for, and none is needed:
  /// `PHPickerViewController` runs out of process and hands back only what the
  /// user picked, which is the whole reason it replaced
  /// `UIImagePickerController`. An app using this needs no
  /// `NSPhotoLibraryUsageDescription` at all.
  ///
  /// macOS has `PHPickerViewController` too, from **macOS 13** -- measured,
  /// because this schema first claimed it did not: the class fails to
  /// typecheck at `-target arm64-apple-macos11.0` with "only available in
  /// macOS 13 or newer" and compiles at 13.0. The plugin's floor is 11, so the
  /// macOS side runs the real picker where the system has it and falls back to
  /// an `NSOpenPanel` filtered to the matching types below that -- the same
  /// shape `NSComboButton` is handled in. The panel is a substitution rather
  /// than an equivalent, since it browses the file system instead of the photo
  /// library, and the Dart side states that against the version range it
  /// applies to rather than against macOS as a whole.
  @async
  List<String> present(NativePhotoPickerRequest request);

  /// Takes the picker down, if it is still up.
  void dismiss(int id);
}

// ---------------------------------------------------------------------------
// The editing model — UITextView / NSTextView, and UICalendarView
// ---------------------------------------------------------------------------

/// A multiline `CupertinoTextField`, behind `UITextView` or `NSTextView`.
///
/// Separate from [TextFieldProperties] rather than a flag on it, because the
/// two controls are genuinely different and sharing one struct would mean a
/// pile of fields that are `nil` for one of them. A text field has a clear
/// button, a search style and a secure-entry mode; a text view has a line
/// count, its own scrolling and a container inset. The handful they share --
/// the text, the selection, the typography -- is cheap to repeat and clearer
/// than one struct that is half-empty whichever control reads it.
///
/// `isRichText` is turned off on the macOS side rather than exposed here.
/// There is no property for a caller to set, because there is no configuration
/// in which it should be on: a text view that accepts pasted fonts and colours
/// is not a `CupertinoTextField`, whatever its `maxLines` says.
///
/// Which default it is turned off *from* depends on how the view was made, and
/// the distinction is worth recording because this schema first got it wrong.
/// Measured on macOS 27.0.1: `NSTextView(frame:)` has `isRichText`,
/// `usesFontPanel` and `usesRuler` all **true**, while the text view that
/// `NSTextView.scrollableTextView()` hands back has all three **false**. So
/// the claim "rich text is on by default" is true of the class and false of
/// the factory. The macOS side assembles the scroll view and text view by hand
/// rather than using that factory, and sets all three explicitly, so it does
/// not depend on either default.
class TextViewProperties {
  TextViewProperties({
    this.theme,
    this.textDirection,
    this.text,
    this.selectionStart,
    this.selectionEnd,
    this.placeholder,
    this.placeholderFontSize,
    this.chrome,
    this.enabled,
    this.readOnly,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization,
    this.textAlign,
    this.autocorrect,
    this.enableSuggestions,
    this.smartDashes,
    this.smartQuotes,
    this.maxLength,
    this.keyboardAppearance,
    this.maxLines,
    this.minLines,
    this.expands,
    this.scrollEnabled,
    this.fontSize,
    this.fontWeight,
    this.letterSpacing,
    this.lineHeight,
    this.foregroundColor,
    this.placeholderColor,
    this.cursorColor,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth,
    this.borderRadius,
    this.contentInsets,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  String? text;

  int? selectionStart;
  int? selectionEnd;

  /// The prompt shown while the view is empty.
  ///
  /// Drawn by this package rather than by the system, and it is the one part
  /// of this control that is. Measured, because it decides the whole design:
  /// `UITextView` has no placeholder at all -- `tv.placeholder` does not
  /// compile against the iOS SDK -- and `NSTextView` *responds* to
  /// `placeholderString` and `setPlaceholderString:` at runtime while the
  /// compiler rejects both, so that route is private API and not a public one.
  ///
  /// So each platform adds a label subview, pinned to the text container's
  /// own origin so it sits exactly where the first glyph will, hidden as soon
  /// as there is text. The control under it is a real `UITextView`; what is
  /// supplied is a label the class omits, not an imitation of the editor.
  ///
  /// Falling back to [EditableText] whenever a placeholder is set was the
  /// alternative, and it was rejected: a multiline field nearly always has one
  /// ("Write a comment..."), so it would have left the common case unnative
  /// and the control barely worth having.
  String? placeholder;

  NativeTextFieldChrome? chrome;

  bool? enabled;
  bool? readOnly;

  NativeKeyboardType? keyboardType;
  NativeTextInputAction? textInputAction;
  NativeTextCapitalization? textCapitalization;
  NativeTextAlign? textAlign;
  bool? autocorrect;
  bool? enableSuggestions;

  /// Whether the system turns "..." into an ellipsis and "--" into a dash, and
  /// straight quotes into curly ones.
  ///
  /// Carried rather than decided here, because upstream decides it:
  /// `CupertinoTextField.smartDashesType` and `smartQuotesType` default to
  /// **enabled** unless `obscureText` is on. A text view that turned them off
  /// because plain text "ought" to be straight would quietly disagree with the
  /// same widget at `maxLines: 1`, and with the caller's own default.
  bool? smartDashes;
  bool? smartQuotes;

  int? maxLength;
  NativeBrightness? keyboardAppearance;

  /// The tallest the view grows before it starts scrolling, or null for no
  /// limit.
  ///
  /// Null is `CupertinoTextField.maxLines: null`, which upstream reads as "as
  /// tall as the text". It is not a scrolling view with no limit: the box still
  /// comes from the parent, and the composed form laid out underneath by
  /// `NativeMeasuredView` is what decides the height, exactly as it does for
  /// every other control here. The native side does not compute a height from
  /// this at all -- it is carried so the view knows whether to let its content
  /// scroll, which is the one behaviour that cannot be read off the box.
  int? maxLines;

  /// The shortest the view is drawn, in lines, or null for one line's worth.
  int? minLines;

  /// Whether the view takes the whole height it is given rather than the
  /// height of its text.
  bool? expands;

  /// Whether the view scrolls its own content.
  ///
  /// False is a view that shows what fits and no more, which is what
  /// `maxLines: null` inside a scrolling parent wants -- two scrollers nested
  /// in each other is the bug this exists to avoid.
  bool? scrollEnabled;

  double? fontSize;
  NativeFontWeight? fontWeight;
  double? letterSpacing;

  /// The line height as a multiple of the font size, from
  /// `TextStyle.height`, or null to leave the font's own leading alone.
  ///
  /// A text field has one line and no use for this; a text view has many, and
  /// a caller who set `height: 1.5` on a multiline field means it.
  double? lineHeight;

  int? foregroundColor;
  int? placeholderColor;

  /// The placeholder label's size, or null to use the text's own.
  ///
  /// Carried separately from [fontSize] for the same reason
  /// [TextFieldProperties.placeholderFontSize] is: the placeholder is drawn by
  /// this package rather than by the system, so nothing else would give it a
  /// size, and a caller who set one on `placeholderStyle` means it.
  double? placeholderFontSize;

  int? cursorColor;
  int? backgroundColor;
  int? borderColor;
  double? borderWidth;
  double? borderRadius;
  NativeEdgeInsets? contentInsets;
}

@HostApi()
abstract class TextViewApi {
  void setProperties(TextViewProperties properties);

  /// Makes the native view first responder.
  void focus();

  void unfocus();
}

@FlutterApi()
abstract class TextViewEvents {
  void onChanged(String text, int selectionStart, int selectionEnd);

  /// The action key was pressed.
  ///
  /// Only ever sent where a newline is not what the key means. A text view's
  /// Return inserts a line break, which is the whole point of a multiline
  /// field, so this fires only when [TextViewProperties.textInputAction] names
  /// something else -- `done`, `send`, `search` -- and the native side then
  /// swallows the newline rather than inserting it and reporting both.
  void onSubmitted(String text);

  void onTap();

  void onFocusChange(bool focused);

  /// The view's content height changed, in points.
  ///
  /// A text field never needs this: it is one line and its height is its
  /// font's. A text view's content grows as the user types, and a caller whose
  /// field is `maxLines: null` has a box that should grow with it. Flutter
  /// cannot measure the native layout, so the native side reports it.
  ///
  /// Sent only when the value actually changes, because it is computed on
  /// every edit and an unchanged height is a rebuild for nothing.
  void onContentHeightChanged(double height);
}

/// How a calendar view reports and takes a date.
///
/// Days since the Unix epoch rather than a timestamp, and that is deliberate:
/// a calendar selects a *day*, not an instant, and a timestamp forces every
/// hop across the channel to pick a time of day and a zone to express it in.
/// Two devices in different zones would then disagree about which square is
/// selected. A day number is the same number everywhere.
class NativeCalendarDate {
  NativeCalendarDate({this.daysSinceEpoch});

  int? daysSinceEpoch;
}

/// `UICalendarView` on iOS 16+, `NSDatePicker` in its calendar style on macOS.
class CalendarViewProperties {
  CalendarViewProperties({
    this.theme,
    this.textDirection,
    this.selected,
    this.minimum,
    this.maximum,
    this.visibleMonth,
    this.enabled,
    this.tintColor,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// The chosen day, or null for a calendar with nothing selected.
  ///
  /// Null is a real state on **iOS only**, and this schema first claimed it
  /// was a real state on both. `UICalendarSelectionSingleDate.selectedDate` is
  /// optional and clears properly. `NSDatePicker.dateValue` is a non-optional
  /// `Date`, and setting `objectValue` to nil on either the picker or its cell
  /// is silently ignored -- measured, the value reads back unchanged. Nor is
  /// "leave it alone" an option: a fresh `NSDatePicker` sits on **2001-01-01**,
  /// the Cocoa reference date, so a calendar given no selection would open on
  /// a month twenty-five years ago.
  ///
  /// So the macOS side shows **today** for a null selection, without reporting
  /// a selection it was not given, and the Dart doc says so. The difference is
  /// the control's, not this package's: AppKit has no way to express a
  /// date picker with no date.
  NativeCalendarDate? selected;

  NativeCalendarDate? minimum;
  NativeCalendarDate? maximum;

  /// The month to show, or null to let the view choose.
  ///
  /// `UICalendarView.visibleDateComponents`. Ignored on macOS, where
  /// `NSDatePicker` has no equivalent -- the visible month follows the
  /// selection and there is no way to scroll it from code.
  NativeCalendarDate? visibleMonth;

  bool? enabled;

  /// The colour of the selection and the today marker.
  ///
  /// iOS only, and inert on macOS rather than approximated. Measured:
  /// `NSDatePicker` does not respond to `setTintColor:`, `tintColor` or
  /// `setContentTintColor:`, and it is not KVC-compliant for the key --
  /// `setValue(_:forKey: "tintColor")` raises `NSUnknownKeyException`. Its
  /// `textColor` *is* settable and changes nothing in this style: the same
  /// picker rendered untouched and with `textColor = .systemPink` differs in
  /// **0 pixels**. The field is carried for uniformity and the macOS side
  /// ignores it, which is the honest option where the control has no such
  /// setting at all.
  int? tintColor;
}

@HostApi()
abstract class CalendarViewApi {
  void setProperties(CalendarViewProperties properties);
}

@FlutterApi()
abstract class CalendarViewEvents {
  /// The user picked a day, or cleared the selection.
  ///
  /// Not sent for a day pushed down from Dart: a programmatic selection is
  /// something the caller already knows about, and echoing it back is how a
  /// value control ends up in a loop.
  void onSelected(NativeCalendarDate date);

  /// The visible month changed, because the user paged the calendar.
  ///
  /// iOS only. `NSDatePicker` publishes nothing for this.
  void onVisibleMonthChanged(NativeCalendarDate month);
}

// ---------------------------------------------------------------------------
// CupertinoBox — NSBox, macOS only
// ---------------------------------------------------------------------------

/// `NSBoxType`.
///
/// The raw values are AppKit's own -- primary 0, separator 2, custom 4 -- but
/// Pigeon sends the enum's index, so the Swift side maps these back by name
/// rather than by number. `NSBoxOldStyle` (1) and `NSBoxSecondary` (3) are
/// deprecated in AppKit and left out.
enum NativeBoxType {
  /// `NSBoxPrimary`. Groups subviews with the standard look, and the only type
  /// that makes room for a title.
  primary,

  /// `NSBoxSeparator`. A one-point rule, measured; takes no content.
  separator,

  /// `NSBoxCustom`. Drawn from the fill, border and corner radius below.
  custom,
}

/// `NSBox.TitlePosition`, in AppKit's own order.
enum NativeBoxTitlePosition {
  noTitle,
  aboveTop,
  atTop,
  belowTop,
  aboveBottom,
  atBottom,
  belowBottom,
}

/// `NSBox` -- the standard Mac grouping box, which SwiftUI calls `GroupBox`.
///
/// AppKit only; UIKit has no counterpart, so `CupertinoBox` keeps its painted
/// look on iOS. See #91.
///
/// The box renders *behind* the caller's Flutter child rather than containing
/// it, because a platform view cannot be the parent of a Flutter subtree. The
/// child is padded into the box's own content area, whose insets are read
/// through `cupertino_ui_alt_box_content_inset` rather than written down --
/// measured, they are nine different answers across type and title position.
class BoxProperties {
  BoxProperties({
    this.theme,
    this.textDirection,
    this.title,
    this.titlePosition,
    this.type,
    this.fillColor,
    this.borderColor,
    this.borderWidth,
    this.cornerRadius,
    this.transparent,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// The box's title. `NSBox.title`.
  ///
  /// Null is sent as the empty string and not left alone, because
  /// `NSBox.title` defaults to the literal string "Title" -- measured, not
  /// documented. A box that never set it would otherwise say so on screen.
  String? title;

  /// Where the title sits. `NSBox.titlePosition`.
  NativeBoxTitlePosition? titlePosition;

  /// Which of the three looks to draw. `NSBox.boxType`.
  NativeBoxType? type;

  /// The custom type's fill and border. `NSBox.fillColor`,
  /// `NSBox.borderColor`, `NSBox.borderWidth` and `NSBox.cornerRadius`.
  ///
  /// Only `NativeBoxType.custom` draws from these; the other two types store
  /// them and ignore them, which is AppKit's behaviour and not this package's.
  /// Their own defaults are a clear fill, `secondaryLabelColor`, 1.0 and 0.0,
  /// measured from a real box -- so a null here means "keep AppKit's", not
  /// "use a number this package chose".
  int? fillColor;
  int? borderColor;
  double? borderWidth;
  double? cornerRadius;

  /// `NSBox.isTransparent`, which hides the border and fill but keeps the
  /// layout. False by default, measured.
  bool? transparent;
}

@HostApi()
abstract class BoxApi {
  void setProperties(BoxProperties properties);
}

// ---------------------------------------------------------------------------
// CupertinoScrubber — NSScrubber, macOS only
// ---------------------------------------------------------------------------

/// One item in a scrubber, reduced to what AppKit's own item views can hold.
///
/// This struct is the answer to #94, and the answer is that a scrubber's items
/// *are* describable. `NSScrubber` is data-source-driven, which is the shape
/// that keeps `NSTableView` and `NSOutlineView` out of this package -- but a
/// table row can hold any view a caller writes, where a scrubber item is one
/// of exactly two AppKit classes: `NSScrubberTextItemView`, whose whole
/// content is a `title`, and `NSScrubberImageItemView`, whose whole content is
/// an `image`. Both measured as subclasses of `NSScrubberArrangedView` with
/// nothing else on them. So the two fields below are not a reduction of the
/// control's vocabulary; they are the whole of it.
class NativeScrubberItem {
  NativeScrubberItem({this.title, this.symbol});

  /// The item's text, rendered by an `NSScrubberTextItemView`.
  ///
  /// Measured: that view's text field is the system font at 15 points, and the
  /// view reports no intrinsic size of its own -- the layout decides its width,
  /// so a title wider than the item is clipped rather than widening it. See
  /// [ScrubberProperties.itemWidth].
  String? title;

  /// An SF Symbol name, rendered by an `NSScrubberImageItemView`.
  ///
  /// When both this and [title] are set the symbol wins, because the two item
  /// views are different classes and one item is one view. A caller who wants
  /// both in one item is asking for a third view class that AppKit does not
  /// ship.
  String? symbol;
}

/// Which `NSScrubberLayout` arranges the items.
enum NativeScrubberLayout {
  /// `NSScrubberFlowLayout`: every item is [ScrubberProperties.itemWidth]
  /// wide, laid end to end, and the row scrolls when it overflows. AppKit's
  /// own default layout, measured, with an item size of 50 by 30 and zero
  /// spacing.
  flow,

  /// `NSScrubberProportionalLayout`: the width is divided by
  /// [ScrubberProperties.visibleItems] and every item gets an equal share.
  /// Measured: five visible items across 380 points gave each one exactly 76.
  proportional,
}

/// `NSScrubber.Mode`, in AppKit's own order.
enum NativeScrubberMode {
  /// `NSScrubber.Mode.fixed`. The default, measured. Items hold still and a
  /// click selects the one under the pointer.
  fixed,

  /// `NSScrubber.Mode.free`. The row scrolls under the pointer and the
  /// selection follows it.
  free,
}

/// What marks the selected item. Both of AppKit's shipped styles, plus the
/// absence of either.
enum NativeScrubberSelectionStyle {
  /// No marking at all. `nil`, which is AppKit's own default for both
  /// `selectionBackgroundStyle` and `selectionOverlayStyle` -- measured, and
  /// the reason the widget declares a default of its own rather than passing
  /// this one through.
  hidden,

  /// `NSScrubberSelectionStyle.roundedBackground`, which fills behind the
  /// item.
  roundedBackground,

  /// `NSScrubberSelectionStyle.outlineOverlay`, which draws a ring over it.
  outlineOverlay,
}

/// `NSScrubber.ItemAlignment`, in AppKit's own order. Where the selected item
/// comes to rest.
///
/// `unaligned` rather than `none` for the Swift reason given at
/// [NativeTextFieldChrome]: `case .none` against an optional enum binds
/// `Optional.none` and never the enum's own `none`, and the compiler says so
/// only by calling the switch non-exhaustive. AppKit's own case *is* `none`,
/// and it is the default, measured.
enum NativeScrubberItemAlignment { unaligned, leading, center, trailing }

class ScrubberProperties {
  ScrubberProperties({
    this.theme,
    this.textDirection,
    this.items,
    this.selectedIndex,
    this.layout,
    this.itemWidth,
    this.itemHeight,
    this.itemSpacing,
    this.visibleItems,
    this.mode,
    this.selectionBackgroundStyle,
    this.selectionOverlayStyle,
    this.itemAlignment,
    this.showsArrowButtons,
    this.showsAdditionalContentIndicators,
    this.floatsSelectionViews,
    this.continuous,
    this.backgroundColor,
    this.enabled,
  });

  NativeTheme? theme;
  NativeTextDirection? textDirection;

  /// The row's items, in order.
  List<NativeScrubberItem>? items;

  /// The selected item, or -1 for none.
  ///
  /// -1 rather than null for the same reason `SegmentedControlProperties`
  /// spells it that way: `NSScrubber.selectedIndex` is -1 when nothing is
  /// selected -- measured -- and a null here would be indistinguishable from
  /// "unchanged".
  int? selectedIndex;

  /// Which layout to install. `NSScrubber.scrubberLayout`.
  NativeScrubberLayout? layout;

  /// The flow layout's item size and gap. `NSScrubberFlowLayout.itemSize` and
  /// `.itemSpacing`.
  ///
  /// Read only by [NativeScrubberLayout.flow]; the proportional layout
  /// computes its own widths and has no spacing. Both layouts take the height
  /// from [itemHeight], which is also the scrubber's own height, because
  /// `NSScrubber` reports an intrinsic height of 30 and an unconstrained
  /// width -- measured -- so there is one vertical number and the Dart side
  /// owns it.
  double? itemWidth;
  double? itemHeight;
  double? itemSpacing;

  /// How many items the proportional layout shows at once.
  /// `NSScrubberProportionalLayout.numberOfVisibleItems`.
  int? visibleItems;

  /// Whether the items hold still or scroll under the pointer.
  /// `NSScrubber.mode`.
  NativeScrubberMode? mode;

  /// What marks the selection. `NSScrubber.selectionBackgroundStyle` and
  /// `.selectionOverlayStyle`.
  ///
  /// Two properties rather than one because AppKit has two and they stack: a
  /// scrubber can fill behind the selected item *and* ring it.
  NativeScrubberSelectionStyle? selectionBackgroundStyle;
  NativeScrubberSelectionStyle? selectionOverlayStyle;

  /// Where the selection comes to rest. `NSScrubber.itemAlignment`.
  NativeScrubberItemAlignment? itemAlignment;

  /// `NSScrubber.showsArrowButtons`, false by default, measured.
  bool? showsArrowButtons;

  /// `NSScrubber.showsAdditionalContentIndicators`, false by default,
  /// measured.
  bool? showsAdditionalContentIndicators;

  /// `NSScrubber.floatsSelectionViews`, false by default, measured.
  bool? floatsSelectionViews;

  /// `NSScrubber.isContinuous`, false by default, measured. True reports every
  /// item the pointer crosses rather than only the one it stops on.
  bool? continuous;

  /// `NSScrubber.backgroundColor`, which is non-nil out of the box --
  /// measured -- so null here means "keep AppKit's" and not "no background".
  int? backgroundColor;

  /// Whether the row responds to the pointer at all.
  ///
  /// `NSScrubber` has no disabled state: measured, it is not an `NSControl`
  /// and responds to neither `isEnabled` nor `setEnabled:`. So false here
  /// stops the row responding -- the container refuses the hit and no
  /// selection is reported -- and changes nothing about how it is drawn,
  /// because AppKit has no dimmed scrubber to copy and this package does not
  /// invent one. A caller who wants the row to *look* unavailable says so in
  /// Flutter, around the widget.
  bool? enabled;
}

@HostApi()
abstract class ScrubberApi {
  void setProperties(ScrubberProperties properties);
}

@FlutterApi()
abstract class ScrubberEvents {
  void onSelectedIndexChanged(int index);
}
