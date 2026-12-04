import AppKit
import FlutterMacOS

class NativeSliderViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    return NativeSliderView(viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeSliderView: NSView {
  private let slider: NSSlider
  private let channel: FlutterMethodChannel

  init(viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    slider = NSSlider()
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/slider/\(viewId)",
      binaryMessenger: messenger
    )
    super.init(frame: .zero)

    addSubview(slider)
    slider.target = self
    slider.action = #selector(handleValueChanged)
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
    slider.frame = bounds
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let min = dict["min"] as? Double { slider.minValue = min }
    if let max = dict["max"] as? Double { slider.maxValue = max }
    if let value = dict["value"] as? Double { slider.doubleValue = value }
    if let enabled = dict["enabled"] as? Bool { slider.isEnabled = enabled }
  }

  @objc private func handleValueChanged() {
    channel.invokeMethod("onChanged", arguments: slider.doubleValue)
  }
}
