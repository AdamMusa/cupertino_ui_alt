import AppKit
import FlutterMacOS

class NativeTextFieldViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    return NativeTextFieldView(viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeTextFieldView: NSView, NSTextFieldDelegate {
  private let textField: NSTextField
  private let channel: FlutterMethodChannel

  init(viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    textField = NSTextField()
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/textfield/\(viewId)",
      binaryMessenger: messenger
    )
    super.init(frame: .zero)

    addSubview(textField)
    textField.delegate = self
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
    textField.frame = bounds
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let text = dict["text"] as? String, text != textField.stringValue {
      textField.stringValue = text
    }
    if let placeholder = dict["placeholder"] as? String { textField.placeholderString = placeholder }
    if let enabled = dict["enabled"] as? Bool { textField.isEnabled = enabled }
    // obscureText isn't applied here -- true secure entry would require
    // swapping in an NSSecureTextField, left as a follow-up.
  }

  func controlTextDidChange(_ obj: Notification) {
    channel.invokeMethod("onChanged", arguments: textField.stringValue)
  }

  func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
    if commandSelector == #selector(NSResponder.insertNewline(_:)) {
      channel.invokeMethod("onSubmitted", arguments: textField.stringValue)
      return true
    }
    return false
  }
}
