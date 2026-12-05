// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Flutter
import UIKit

/// Registers one platform-view factory per native-backed Cupertino control.
///
/// The view-type strings must stay in step with
/// `CupertinoNativeControl.viewType` on the Dart side.
public final class CupertinoUiAltPlugin: NSObject, FlutterPlugin {
  /// The presenters this plugin owns, kept alive for the life of the engine.
  ///
  /// A platform-view factory is retained by the registrar when it is
  /// registered, but a presenter is only a channel handler and nothing else
  /// holds it. `registrar.publish` stores exactly one value per plugin, so a
  /// second published presenter would release the first; the method-call
  /// handler captures itself weakly and would then swallow every call in
  /// silence, which is a dialog that never opens. One published instance owns
  /// them all instead.
  private var presenters: [NSObject] = []

  public static func register(with registrar: FlutterPluginRegistrar) {
    let messenger = registrar.messenger()
    let plugin = CupertinoUiAltPlugin()
    registrar.publish(plugin)

    // Alerts are presented by the application rather than embedded, so the
    // presenter is a plain channel handler and not a platform-view factory.
    plugin.presenters.append(NativeAlertPresenter(messenger: messenger))
    // The same arrangement for the four interfaces of #50. None is a platform
    // view: a share sheet, a colour picker, a font picker and a document
    // picker are all presented by the application over whatever is on screen.
    plugin.presenters.append(NativeShareSheetPresenter(messenger: messenger))
    plugin.presenters.append(NativeColorPickerPresenter(messenger: messenger))
    plugin.presenters.append(NativeFontPickerPresenter(messenger: messenger))
    plugin.presenters.append(NativeFilePickerPresenter(messenger: messenger))
    plugin.presenters.append(NativePhotoPickerPresenter(messenger: messenger))

    func register<View: NativeControlPlatformView>(_ type: View.Type, as viewType: String) {
      registrar.register(
        NativeControlViewFactory<View>(messenger: messenger),
        withId: viewType,
        // Blocking is decided by hit test rather than through Flutter's
        // gesture arena. The Eager policy was tried first and is wrong for
        // embedded controls: a tap gets through, but a drag on a UISlider
        // inside a scrollable never reaches the slider, because the arena has
        // not resolved and only touchesBegan is guaranteed to be delivered.
        // This policy is Flutter's own answer to that class of bug
        // (flutter/flutter#175099) and is what lets a system control own its
        // touches the way it would in a plain UIKit app.
        //
        // The policy is an anonymous C enum rather than an NS_ENUM, so Swift
        // imports its cases as global constants, not as members: `.eager` and
        // `.doNotBlockGesture` do not compile.
        gestureRecognizersBlockingPolicy:
          FlutterPlatformViewGestureRecognizersBlockingPolicyDoNotBlockGesture
      )
    }

    register(NativeSwitchView.self, as: "cupertino_ui_alt/switch")
    register(NativeSliderView.self, as: "cupertino_ui_alt/slider")
    register(NativeActivityIndicatorView.self, as: "cupertino_ui_alt/activity_indicator")
    register(
      NativeLinearActivityIndicatorView.self,
      as: "cupertino_ui_alt/linear_activity_indicator"
    )
    register(NativeButtonView.self, as: "cupertino_ui_alt/button")
    register(NativeIconView.self, as: "cupertino_ui_alt/icon")
    register(NativeTabBarView.self, as: "cupertino_ui_alt/tab_bar")
    register(NativeMaterialView.self, as: "cupertino_ui_alt/bar_material")
    register(NativeSegmentedControlView.self, as: "cupertino_ui_alt/segmented_control")
    register(
      NativeSegmentedControlView.self,
      as: "cupertino_ui_alt/sliding_segmented_control"
    )
    register(NativeDatePickerView.self, as: "cupertino_ui_alt/date_picker")
    register(NativeDatePickerView.self, as: "cupertino_ui_alt/timer_picker")
    register(NativePickerView.self, as: "cupertino_ui_alt/picker")
    register(NativeTextFieldView.self, as: "cupertino_ui_alt/text_field")
    register(NativeSearchTextFieldView.self, as: "cupertino_ui_alt/search_text_field")
    register(NativeStepperView.self, as: "cupertino_ui_alt/stepper")
    register(NativePageControlView.self, as: "cupertino_ui_alt/page_control")
    register(NativeColorWellView.self, as: "cupertino_ui_alt/color_well")
    register(NativePopUpButtonView.self, as: "cupertino_ui_alt/pop_up_button")
    register(NativeToolbarView.self, as: "cupertino_ui_alt/toolbar")
    register(NativeSearchBarView.self, as: "cupertino_ui_alt/search_bar")
    // UIPasteControl is iOS 16 and UIContentUnavailableView iOS 17, while this
    // plugin compiles against 15. The factory list is built once at
    // registration, so registering each view type only where its class exists
    // is what makes the Dart-side gate honest: below the version there is no
    // factory, and CupertinoNativeBackend.supportedControls has already
    // filtered the control out, so nothing ever asks for one.
    if #available(iOS 16.0, *) {
      register(NativePasteControlView.self, as: "cupertino_ui_alt/paste_control")
    }
    if #available(iOS 17.0, *) {
      register(
        NativeContentUnavailableView.self,
        as: "cupertino_ui_alt/content_unavailable_view"
      )
    }
    // UIGlassContainerEffect is iOS 26, and there is no older effect that
    // merges glass, so the factory exists only where the class does.
    if #available(iOS 26.0, *) {
      register(NativeGlassContainerView.self, as: "cupertino_ui_alt/glass_container")
    }
    // The two framework views. Both bring a whole framework with them --
    // WebKit and MapKit -- and both are on iOS and macOS.
    register(NativeWebViewView.self, as: "cupertino_ui_alt/web_view")
    register(NativeMapViewView.self, as: "cupertino_ui_alt/map_view")
    // The multiline half of CupertinoTextField. A text field and a text view
    // are two controls serving one upstream API; which one is built depends on
    // the caller's maxLines, decided on the Dart side.
    register(NativeTextViewView.self, as: "cupertino_ui_alt/text_view")
    // UICalendarView is iOS 16, so the factory is registered only where the
    // class exists -- the same arrangement as UIPasteControl above.
    if #available(iOS 16.0, *) {
      register(NativeCalendarViewView.self, as: "cupertino_ui_alt/calendar_view")
    }
    // No checkbox or radio here: UIKit has neither control. See
    // CupertinoNativeBackend.supportedControls.
  }
}
