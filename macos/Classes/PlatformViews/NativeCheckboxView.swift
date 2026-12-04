import AppKit
import FlutterMacOS

class NativeCheckboxViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    return NativeCheckboxView(viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeCheckboxView: NSView {
  private let button: NSButton
  private let channel: FlutterMethodChannel

  init(viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    button = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/checkbox/\(viewId)",
      binaryMessenger: messenger
    )
    super.init(frame: .zero)

    addSubview(button)
    button.target = self
    button.action = #selector(handleTap)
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
    button.frame = bounds
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let value = dict["value"] as? Bool { button.state = value ? .on : .off }
    if let enabled = dict["enabled"] as? Bool { button.isEnabled = enabled }
  }

  @objc private func handleTap() {
    channel.invokeMethod("onChanged", arguments: button.state == .on)
  }
}
