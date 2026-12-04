import Flutter
import UIKit

class NativeButtonView: NSObject, FlutterPlatformView {
  private let button: UIButton
  private let channel: FlutterMethodChannel

  init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    button = UIButton(type: .system)
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/button/\(viewId)",
      binaryMessenger: messenger
    )
    super.init()

    button.frame = frame
    button.addTarget(self, action: #selector(handleTap), for: .touchUpInside)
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

  func view() -> UIView {
    return button
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }

    if let label = dict["label"] as? String {
      button.setTitle(label, for: .normal)
    }
    if let enabled = dict["enabled"] as? Bool {
      button.isEnabled = enabled
      button.alpha = enabled ? 1.0 : 0.4
    }
    if let variant = dict["variant"] as? String {
      applyVariantStyle(variant)
    }
    if let codePoint = dict["iconCodePoint"] as? Int,
       let scalar = Unicode.Scalar(codePoint) {
      button.setTitle(String(Character(scalar)), for: .normal)
    }
  }

  // contentEdgeInsets is deprecated in favor of UIButton.Configuration
  // (iOS 15+) but still functions; revisit when raising the deployment
  // target past the current iOS 12 floor.
  private func applyVariantStyle(_ variant: String) {
    switch variant {
    case "elevated":
      button.backgroundColor = .systemBlue
      button.setTitleColor(.white, for: .normal)
      button.layer.cornerRadius = 8
      button.layer.masksToBounds = true
      button.contentEdgeInsets = UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16)
    case "outlined":
      button.backgroundColor = .clear
      button.setTitleColor(.systemBlue, for: .normal)
      button.layer.borderColor = UIColor.systemBlue.cgColor
      button.layer.borderWidth = 1
      button.layer.cornerRadius = 8
      button.contentEdgeInsets = UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16)
    case "text", "icon":
      button.backgroundColor = .clear
      button.setTitleColor(.systemBlue, for: .normal)
    case "fab":
      button.backgroundColor = .systemBlue
      button.setTitleColor(.white, for: .normal)
      button.layer.cornerRadius = 28
      button.layer.masksToBounds = true
    default:
      break
    }
  }

  @objc private func handleTap() {
    channel.invokeMethod("onPressed", arguments: nil)
  }
}
