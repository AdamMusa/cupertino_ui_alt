import Flutter
import UIKit

class NativeCheckboxViewFactory: NSObject, FlutterPlatformViewFactory {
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
    return NativeCheckboxView(frame: frame, viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

// iOS has no native checkbox control; this approximates one with a
// UIButton toggling SF Symbols (checkmark.square.fill / square).
class NativeCheckboxView: NSObject, FlutterPlatformView {
  private let button: UIButton
  private let channel: FlutterMethodChannel
  private var isChecked = false
  private var tintColor: UIColor = .systemBlue

  init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    button = UIButton(type: .system)
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/checkbox/\(viewId)",
      binaryMessenger: messenger
    )
    super.init()

    button.frame = frame
    button.addTarget(self, action: #selector(handleTap), for: .touchUpInside)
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
    return button
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let value = dict["value"] as? Bool { isChecked = value }
    if let enabled = dict["enabled"] as? Bool { button.isEnabled = enabled }
    if let argb = dict["activeColorArgb"] as? Int { tintColor = UIColor(argb: argb) }
    updateImage()
  }

  private func updateImage() {
    let symbolName = isChecked ? "checkmark.square.fill" : "square"
    button.setImage(UIImage(systemName: symbolName), for: .normal)
    button.tintColor = isChecked ? tintColor : .systemGray
  }

  @objc private func handleTap() {
    isChecked.toggle()
    updateImage()
    channel.invokeMethod("onChanged", arguments: isChecked)
  }
}
