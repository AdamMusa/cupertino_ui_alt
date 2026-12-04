// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit
import FlutterMacOS

/// Creates platform views of one concrete `NativeControlPlatformView` subclass.
///
/// Unlike iOS, macOS's `FlutterPlatformViewFactory` returns the `NSView`
/// itself rather than a wrapper object. Nothing in the Flutter engine then
/// retains the `NativeControlPlatformView` that owns the method channel, so it
/// is kept alive by an association with the view it returns; without that the
/// controller is deallocated immediately and every property push lands on a
/// dead channel.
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

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    let controller = View(
      viewId: viewId,
      arguments: args,
      messenger: messenger,
      viewType: viewType
    )
    controller.applyInitialProperties()
    objc_setAssociatedObject(
      controller.container,
      &NativeControlViewFactoryKeys.controller,
      controller,
      .OBJC_ASSOCIATION_RETAIN
    )
    return controller.container
  }

  func createArgsCodec() -> (FlutterMessageCodec & NSObjectProtocol)? {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

private enum NativeControlViewFactoryKeys {
  static var controller: UInt8 = 0
}
