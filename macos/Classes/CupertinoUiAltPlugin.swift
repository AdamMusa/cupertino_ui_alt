// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit
import FlutterMacOS

/// Registers one platform-view factory per native-backed Cupertino control.
///
/// The view-type strings must stay in step with
/// `CupertinoNativeControl.viewType` on the Dart side.
public final class CupertinoUiAltPlugin: NSObject, FlutterPlugin {
  /// The presenters this plugin owns, kept alive for the life of the engine.
  ///
  /// A platform-view factory is retained by the registrar when it is
  /// registered, but a presenter is only a channel handler and nothing else
  /// holds it. `registrar.publish` stores exactly one value per plugin, so
  /// publishing a second presenter would release the first; the method-call
  /// handler captures itself weakly and would then swallow every call in
  /// silence, which is a dialog that never opens. One published instance owns
  /// them both instead.
  private var presenters: [NSObject] = []

  public static func register(with registrar: FlutterPluginRegistrar) {
    let messenger = registrar.messenger
    let plugin = CupertinoUiAltPlugin()
    registrar.publish(plugin)

    // Alerts are presented by the application rather than embedded, so the
    // presenter is a plain channel handler and not a platform-view factory.
    plugin.presenters.append(
      NativeAlertPresenter(messenger: messenger, registrar: registrar))
    // AppKit can pop a menu up at a point, so CupertinoMenuAnchor gets a real
    // NSMenu here. UIKit has no equivalent, which is why there is no iOS
    // counterpart to this file; see cupertinoNativeMenusAvailable.
    plugin.presenters.append(
      NativeMenuPresenter(messenger: messenger, registrar: registrar))
    // The same arrangement for the four interfaces of #50. None is a platform
    // view: a sharing picker, the shared colour and font panels and an open or
    // save panel are all put up by the application rather than embedded.
    plugin.presenters.append(
      NativeShareSheetPresenter(messenger: messenger, registrar: registrar))
    plugin.presenters.append(
      NativeColorPickerPresenter(messenger: messenger, registrar: registrar))
    plugin.presenters.append(
      NativeFontPickerPresenter(messenger: messenger, registrar: registrar))
    plugin.presenters.append(
      NativeFilePickerPresenter(messenger: messenger, registrar: registrar))
    plugin.presenters.append(
      NativePhotoPickerPresenter(messenger: messenger, registrar: registrar))

    func register<View: NativeControlPlatformView>(_ type: View.Type, as viewType: String) {
      registrar.register(
        NativeControlViewFactory<View>(messenger: messenger),
        withId: viewType
      )
    }

    register(NativeSwitchView.self, as: "cupertino_ui_alt/switch")
    register(NativeSliderView.self, as: "cupertino_ui_alt/slider")
    register(NativeActivityIndicatorView.self, as: "cupertino_ui_alt/activity_indicator")
    register(
      NativeLinearActivityIndicatorView.self,
      as: "cupertino_ui_alt/linear_activity_indicator"
    )
    register(NativeCheckboxView.self, as: "cupertino_ui_alt/checkbox")
    register(NativeRadioView.self, as: "cupertino_ui_alt/radio")
    register(NativeButtonView.self, as: "cupertino_ui_alt/button")
    register(NativeIconView.self, as: "cupertino_ui_alt/icon")
    register(NativeMaterialView.self, as: "cupertino_ui_alt/bar_material")
    register(NativeSegmentedControlView.self, as: "cupertino_ui_alt/segmented_control")
    register(
      NativeSegmentedControlView.self,
      as: "cupertino_ui_alt/sliding_segmented_control"
    )
    register(NativeDatePickerView.self, as: "cupertino_ui_alt/date_picker")
    register(NativeTextFieldView.self, as: "cupertino_ui_alt/text_field")
    register(NativeTextFieldView.self, as: "cupertino_ui_alt/search_text_field")
    register(NativeStepperView.self, as: "cupertino_ui_alt/stepper")
    register(NativeColorWellView.self, as: "cupertino_ui_alt/color_well")
    register(NativePopUpButtonView.self, as: "cupertino_ui_alt/pop_up_button")
    register(NativeComboBoxView.self, as: "cupertino_ui_alt/combo_box")
    register(NativeTokenFieldView.self, as: "cupertino_ui_alt/token_field")
    register(NativePathControlView.self, as: "cupertino_ui_alt/path_control")
    register(NativeLevelIndicatorView.self, as: "cupertino_ui_alt/level_indicator")
    register(NativeBoxView.self, as: "cupertino_ui_alt/box")
    register(NativeHelpButtonView.self, as: "cupertino_ui_alt/help_button")
    register(NativeDisclosureButtonView.self, as: "cupertino_ui_alt/disclosure_button")
    register(NativeScrubberView.self, as: "cupertino_ui_alt/scrubber")
    // NSGlassEffectContainerView is macOS 26, and there is no older class
    // that merges glass, so the factory exists only where the class does --
    // the same arrangement as NSComboButton below.
    if #available(macOS 26.0, *) {
      register(NativeGlassContainerView.self, as: "cupertino_ui_alt/glass_container")
    }
    // No page control here: AppKit has none. A Mac does not page through
    // content with dots, so CupertinoPageControl keeps its painted dots.
    // NSComboButton is macOS 13, and the factory list is built once at
    // registration. Registering the view type only where the class exists is
    // what makes the Dart-side gate honest: below 13 there is no factory, and
    // CupertinoNativeBackend.supportedControls has already filtered the
    // control out, so nothing ever asks for one.
    if #available(macOS 13.0, *) {
      register(NativeComboButtonView.self, as: "cupertino_ui_alt/combo_button")
    }
    // The two framework views. Both bring a whole framework with them --
    // WebKit and MapKit -- and both are on iOS and macOS.
    register(NativeWebViewView.self, as: "cupertino_ui_alt/web_view")
    register(NativeMapViewView.self, as: "cupertino_ui_alt/map_view")
    // The multiline half of CupertinoTextField: an NSTextView in an
    // NSScrollView, which is what a multiline field is on a Mac.
    register(NativeTextViewView.self, as: "cupertino_ui_alt/text_view")
    // NSDatePicker in its calendar style, at every supported version -- no
    // gate here, unlike iOS, where UICalendarView is 16.
    register(NativeCalendarViewView.self, as: "cupertino_ui_alt/calendar_view")
    // No tab bar here: AppKit has no bottom tab bar. A Mac app puts that
    // navigation in a toolbar or a sidebar, so CupertinoTabBar keeps its
    // Flutter-painted look. See CupertinoNativeBackend.supportedControls.
  }
}
