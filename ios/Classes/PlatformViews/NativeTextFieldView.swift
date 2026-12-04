import Flutter
import UIKit

class NativeTextFieldViewFactory: NSObject, FlutterPlatformViewFactory {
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
    return NativeTextFieldView(frame: frame, viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeTextFieldView: NSObject, FlutterPlatformView, UITextFieldDelegate {
  private let textField: UITextField
  private let channel: FlutterMethodChannel

  init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    textField = UITextField(frame: frame)
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/textfield/\(viewId)",
      binaryMessenger: messenger
    )
    super.init()

    textField.borderStyle = .roundedRect
    textField.delegate = self
    textField.addTarget(self, action: #selector(handleEditingChanged), for: .editingChanged)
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
    return textField
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let text = dict["text"] as? String, text != textField.text {
      textField.text = text
    }
    if let placeholder = dict["placeholder"] as? String { textField.placeholder = placeholder }
    if let obscure = dict["obscureText"] as? Bool { textField.isSecureTextEntry = obscure }
    if let enabled = dict["enabled"] as? Bool { textField.isEnabled = enabled }
  }

  @objc private func handleEditingChanged() {
    channel.invokeMethod("onChanged", arguments: textField.text ?? "")
  }

  func textFieldShouldReturn(_ textField: UITextField) -> Bool {
    channel.invokeMethod("onSubmitted", arguments: textField.text ?? "")
    textField.resignFirstResponder()
    return true
  }
}
