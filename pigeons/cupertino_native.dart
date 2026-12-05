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
