import Flutter
import UIKit

class NativeSliderViewFactory: NSObject, FlutterPlatformViewFactory {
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
    return NativeSliderView(frame: frame, viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeSliderView: NSObject, FlutterPlatformView {
  private let slider: UISlider
  private let channel: FlutterMethodChannel

  init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    slider = UISlider(frame: frame)
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/slider/\(viewId)",
      binaryMessenger: messenger
    )
    super.init()

    slider.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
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
    return slider
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let min = dict["min"] as? Double { slider.minimumValue = Float(min) }
    if let max = dict["max"] as? Double { slider.maximumValue = Float(max) }
    if let value = dict["value"] as? Double { slider.value = Float(value) }
    if let enabled = dict["enabled"] as? Bool { slider.isEnabled = enabled }
  }

  @objc private func handleValueChanged() {
    channel.invokeMethod("onChanged", arguments: Double(slider.value))
  }
}
