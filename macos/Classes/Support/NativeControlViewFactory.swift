// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit
import FlutterMacOS

/// Creates platform views of one concrete `NativeControlPlatformView` subclass.
///
/// One factory instance is registered per view type, so the type the factory
/// builds is fixed at registration: there is no runtime switch on view type,
/// and `createArgsCodec()` returning the generated Pigeon codec means the
/// creation parameters arrive already decoded into that type's properties
/// struct.
///
/// Unlike iOS, macOS's `FlutterPlatformViewFactory` returns the `NSView`
/// itself rather than a wrapper object. Nothing in the Flutter engine then
/// retains the `NativeControlPlatformView` that owns the control's channels,
/// so it is kept alive by an association with the view it returns; without
/// that the controller is deallocated immediately, its `deinit` unbinds the
/// generated host API, and every property push lands on nothing.
final class NativeControlViewFactory<View: NativeControlPlatformView>: NSObject,
  FlutterPlatformViewFactory
{
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    let controller = View(viewId: viewId, messenger: messenger)
    controller.start(creationArguments: args)
    objc_setAssociatedObject(
      controller.container,
      &NativeControlViewFactoryKeys.controller,
      controller,
      .OBJC_ASSOCIATION_RETAIN
    )
    return controller.container
  }

  func createArgsCodec() -> (FlutterMessageCodec & NSObjectProtocol)? {
    CupertinoNativePigeonCodec.shared
  }
}

private enum NativeControlViewFactoryKeys {
  static var controller: UInt8 = 0
}
