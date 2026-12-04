import AppKit
import FlutterMacOS

class NativeSwitchViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    return NativeSwitchView(viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

// NSSwitch requires macOS 10.15+ (see macos/cupertino_ui_alt.podspec's
// platform floor). It has no tint-color API comparable to UISwitch's
// onTintColor, so activeColorArgb is accepted but not applied here.
class NativeSwitchView: NSView {
  private let switchControl: NSSwitch
  private let channel: FlutterMethodChannel

  init(viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    switchControl = NSSwitch()
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/switch/\(viewId)",
      binaryMessenger: messenger
    )
    super.init(frame: .zero)

    addSubview(switchControl)
    switchControl.target = self
    switchControl.action = #selector(handleValueChanged)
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
    switchControl.frame = bounds
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let value = dict["value"] as? Bool { switchControl.state = value ? .on : .off }
    if let enabled = dict["enabled"] as? Bool { switchControl.isEnabled = enabled }
  }

  @objc private func handleValueChanged() {
    channel.invokeMethod("onChanged", arguments: switchControl.state == .on)
  }
}
