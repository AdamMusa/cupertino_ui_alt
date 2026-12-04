import Flutter
import UIKit

class NativeCircularProgressViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    return NativeCircularProgressView(frame: frame, viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeCircularProgressView: NSObject, FlutterPlatformView {
  private let indicator: UIActivityIndicatorView
  private let channel: FlutterMethodChannel

  init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    indicator = UIActivityIndicatorView(style: .medium)
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/circular_progress/\(viewId)",
      binaryMessenger: messenger
    )
    super.init()

    indicator.frame = frame
    indicator.startAnimating()
    applyProperties(from: args)

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      if call.method == "setProperties" {
        self.applyProperties(from: call.arguments)
      }
      result(nil)
    }
  }

  func view() -> UIView {
    return indicator
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let argb = dict["colorArgb"] as? Int { indicator.color = UIColor(argb: argb) }
  }
}
