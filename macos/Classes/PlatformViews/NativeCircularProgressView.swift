import AppKit
import FlutterMacOS

class NativeCircularProgressViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    return NativeCircularProgressView(viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

// NSProgressIndicator's spinning style has no tint-color API comparable
// to UIActivityIndicatorView's; colorArgb is accepted but not applied.
class NativeCircularProgressView: NSView {
  private let indicator: NSProgressIndicator
  private let channel: FlutterMethodChannel

  init(viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    indicator = NSProgressIndicator()
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/circular_progress/\(viewId)",
      binaryMessenger: messenger
    )
    super.init(frame: .zero)

    indicator.style = .spinning
    indicator.startAnimation(nil)
    addSubview(indicator)

    channel.setMethodCallHandler { _, result in result(nil) }
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) is not supported")
  }

  override func layout() {
    super.layout()
    indicator.frame = bounds
  }
}
