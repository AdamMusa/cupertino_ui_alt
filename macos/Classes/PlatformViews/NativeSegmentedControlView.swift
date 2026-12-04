import AppKit
import FlutterMacOS

class NativeSegmentedControlViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    return NativeSegmentedControlView(viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeSegmentedControlView: NSView {
  private let segmentedControl: NSSegmentedControl
  private let channel: FlutterMethodChannel

  init(viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    segmentedControl = NSSegmentedControl()
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/segmented_control/\(viewId)",
      binaryMessenger: messenger
    )
    super.init(frame: .zero)

    segmentedControl.segmentStyle = .rounded
    segmentedControl.target = self
    segmentedControl.action = #selector(handleValueChanged)
    addSubview(segmentedControl)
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
    segmentedControl.frame = bounds
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let labels = dict["labels"] as? [String] {
      segmentedControl.segmentCount = labels.count
      for (i, label) in labels.enumerated() {
        segmentedControl.setLabel(label, forSegment: i)
      }
    }
    if let selectedIndex = dict["selectedIndex"] as? Int, selectedIndex >= 0 {
      segmentedControl.selectedSegment = selectedIndex
    }
    if let enabled = dict["enabled"] as? Bool { segmentedControl.isEnabled = enabled }
  }

  @objc private func handleValueChanged() {
    channel.invokeMethod("onChanged", arguments: segmentedControl.selectedSegment)
  }
}
