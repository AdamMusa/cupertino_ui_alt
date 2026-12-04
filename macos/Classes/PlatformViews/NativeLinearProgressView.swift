import AppKit
import FlutterMacOS

class NativeLinearProgressViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    return NativeLinearProgressView(viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeLinearProgressView: NSView {
  private let indicator: NSProgressIndicator
  private let channel: FlutterMethodChannel

  init(viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    indicator = NSProgressIndicator()
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/linear_progress/\(viewId)",
      binaryMessenger: messenger
    )
    super.init(frame: .zero)

    indicator.style = .bar
    indicator.isIndeterminate = false
    indicator.minValue = 0
    indicator.maxValue = 1
    addSubview(indicator)
    applyProperties(from: args)

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      if call.method == "setProperties" {
        self.applyProperties(from: call.arguments)
      }
      result(nil)
    }
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) is not supported")
  }

  override func layout() {
    super.layout()
    indicator.frame = bounds
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let value = dict["value"] as? Double { indicator.doubleValue = value }
  }
}
