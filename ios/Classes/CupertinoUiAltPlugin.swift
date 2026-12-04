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
        // Flutter blocks its own gesture recognisers as soon as it decides
        // the platform view should get the touch, so a tap or horizontal drag
        // on a system control reaches that control instead of being swallowed
        // by Flutter's arena. A vertical drag is still claimed by an enclosing
        // scroll view, which is the behaviour a native control inside a
        // UITableView has.
        //
        // The policy is an anonymous C enum rather than an NS_ENUM, so Swift
        // imports its cases as global constants, not as members: `.eager` does
        // not compile.
        gestureRecognizersBlockingPolicy:
          FlutterPlatformViewGestureRecognizersBlockingPolicyEager
      )
    }

    register(NativeSwitchView.self, as: "cupertino_ui_alt/switch")
  }
}
