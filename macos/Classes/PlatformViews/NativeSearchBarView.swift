import AppKit
import FlutterMacOS

class NativeSearchBarViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    return NativeSearchBarView(viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeSearchBarView: NSView, NSSearchFieldDelegate {
  private let searchField: NSSearchField
  private let channel: FlutterMethodChannel

  init(viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    searchField = NSSearchField()
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/search_bar/\(viewId)",
      binaryMessenger: messenger
    )
    super.init(frame: .zero)

    addSubview(searchField)
    searchField.delegate = self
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
    searchField.frame = bounds
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let text = dict["text"] as? String, text != searchField.stringValue {
      searchField.stringValue = text
    }
    if let placeholder = dict["placeholder"] as? String { searchField.placeholderString = placeholder }
  }

  func controlTextDidChange(_ obj: Notification) {
    channel.invokeMethod("onChanged", arguments: searchField.stringValue)
  }

  func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
    if commandSelector == #selector(NSResponder.insertNewline(_:)) {
      channel.invokeMethod("onSubmitted", arguments: searchField.stringValue)
      return true
    }
    return false
  }
}
