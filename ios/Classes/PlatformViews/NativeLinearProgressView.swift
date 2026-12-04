import Flutter
import UIKit

class NativeLinearProgressViewFactory: NSObject, FlutterPlatformViewFactory {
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
    return NativeLinearProgressView(frame: frame, viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeLinearProgressView: NSObject, FlutterPlatformView {
  private let progressView: UIProgressView
  private let channel: FlutterMethodChannel

  init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    progressView = UIProgressView(progressViewStyle: .default)
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/linear_progress/\(viewId)",
      binaryMessenger: messenger
    )
    super.init()

    progressView.frame = frame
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
    return progressView
  }

  // Material's indeterminate mode has no direct UIProgressView
  // equivalent; with no `value` supplied this just sits at 0.
  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    progressView.progress = Float(dict["value"] as? Double ?? 0)
    if let argb = dict["colorArgb"] as? Int { progressView.progressTintColor = UIColor(argb: argb) }
  }
}
