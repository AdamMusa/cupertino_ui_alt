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
  public static func register(with registrar: FlutterPluginRegistrar) {
    let messenger = registrar.messenger()

    func register<View: NativeControlPlatformView>(_ type: View.Type, as viewType: String) {
      registrar.register(
        NativeControlViewFactory<View>(messenger: messenger, viewType: viewType),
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
    register(NativeDatePickerView.self, as: "cupertino_ui_alt/date_picker")
    register(NativeDatePickerView.self, as: "cupertino_ui_alt/timer_picker")
    // No checkbox or radio here: UIKit has neither control. See
    // CupertinoNativeBackend.supportedControls.
  }
}
