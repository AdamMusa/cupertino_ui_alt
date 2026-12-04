import Flutter
import UIKit

class NativeRadioViewFactory: NSObject, FlutterPlatformViewFactory {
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
    return NativeRadioView(frame: frame, viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

// iOS has no native radio-button control; this approximates one with a
// UIButton toggling SF Symbols (largecircle.fill.circle / circle). Dart's
// Radio/groupValue pattern owns exclusivity -- tapping always reports
// "selected" and lets the caller update groupValue.
class NativeRadioView: NSObject, FlutterPlatformView {
  private let button: UIButton
  private let channel: FlutterMethodChannel
  private var isSelected = false
  private var tintColor: UIColor = .systemBlue

  init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    button = UIButton(type: .system)
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/radio/\(viewId)",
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
    if let value = dict["value"] as? Bool { isSelected = value }
    if let enabled = dict["enabled"] as? Bool { button.isEnabled = enabled }
    if let argb = dict["activeColorArgb"] as? Int { tintColor = UIColor(argb: argb) }
    updateImage()
  }

  private func updateImage() {
    let symbolName = isSelected ? "largecircle.fill.circle" : "circle"
    button.setImage(UIImage(systemName: symbolName), for: .normal)
    button.tintColor = isSelected ? tintColor : .systemGray
  }

  @objc private func handleTap() {
    channel.invokeMethod("onChanged", arguments: true)
  }
}
