import Flutter
import UIKit

class NativeSwitchViewFactory: NSObject, FlutterPlatformViewFactory {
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
    return NativeSwitchView(frame: frame, viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeSwitchView: NSObject, FlutterPlatformView {
  private let switchControl: UISwitch
  private let channel: FlutterMethodChannel

  init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    switchControl = UISwitch(frame: frame)
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/switch/\(viewId)",
      binaryMessenger: messenger
    )
    super.init()

    switchControl.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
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
    return switchControl
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let value = dict["value"] as? Bool { switchControl.setOn(value, animated: false) }
    if let enabled = dict["enabled"] as? Bool { switchControl.isEnabled = enabled }
    if let argb = dict["activeColorArgb"] as? Int { switchControl.onTintColor = UIColor(argb: argb) }
  }

  @objc private func handleValueChanged() {
    channel.invokeMethod("onChanged", arguments: switchControl.isOn)
  }
}
