import AppKit
import FlutterMacOS

class NativeButtonView: NSView {
  private let button: NSButton
  private let channel: FlutterMethodChannel

  init(viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    button = NSButton(title: "", target: nil, action: nil)
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/button/\(viewId)",
      binaryMessenger: messenger
    )
    super.init(frame: .zero)

    addSubview(button)
    button.target = self
    button.action = #selector(handleTap)
    applyProperties(from: args)

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      switch call.method {
      case "setProperties":
        self.applyProperties(from: call.arguments)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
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

    if let label = dict["label"] as? String {
      button.title = label
    }
    if let enabled = dict["enabled"] as? Bool {
      button.isEnabled = enabled
    }
    if let variant = dict["variant"] as? String {
      applyVariantStyle(variant)
    }
  }

  private func applyVariantStyle(_ variant: String) {
    switch variant {
    case "elevated":
      button.bezelStyle = .rounded
      button.isBordered = true
    case "outlined":
      button.bezelStyle = .regularSquare
      button.isBordered = true
    case "text", "icon":
      button.bezelStyle = .regularSquare
      button.isBordered = false
    case "fab":
      button.bezelStyle = .circular
      button.isBordered = true
    default:
      break
    }
  }

  @objc private func handleTap() {
    channel.invokeMethod("onPressed", arguments: nil)
  }
}
