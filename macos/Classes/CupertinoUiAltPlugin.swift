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
  public static func register(with registrar: FlutterPluginRegistrar) {
    let messenger = registrar.messenger

    func register<View: NativeControlPlatformView>(_ type: View.Type, as viewType: String) {
      registrar.register(
        NativeControlViewFactory<View>(messenger: messenger, viewType: viewType),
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
    register(NativeDatePickerView.self, as: "cupertino_ui_alt/date_picker")
    // No tab bar here: AppKit has no bottom tab bar. A Mac app puts that
    // navigation in a toolbar or a sidebar, so CupertinoTabBar keeps its
    // Flutter-painted look. See CupertinoNativeBackend.supportedControls.
  }
}
