// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Flutter
import UIKit

/// Creates platform views of one concrete `NativeControlPlatformView` subclass.
///
/// One factory instance is registered per view type, so the type the factory
/// builds is fixed at registration and there is no runtime switch on view type.
final class NativeControlViewFactory<View: NativeControlPlatformView>: NSObject,
  FlutterPlatformViewFactory
{
  private let messenger: FlutterBinaryMessenger
  private let viewType: String

  init(messenger: FlutterBinaryMessenger, viewType: String) {
    self.messenger = messenger
    self.viewType = viewType
    super.init()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    let view = View(
      viewId: viewId,
      arguments: args,
      messenger: messenger,
      viewType: viewType
    )
    view.container.frame = frame
    // Deferred until the subclass is fully constructed, so build() can safely
    // touch the subclass's own stored properties.
    view.applyInitialProperties()
    return view
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}
