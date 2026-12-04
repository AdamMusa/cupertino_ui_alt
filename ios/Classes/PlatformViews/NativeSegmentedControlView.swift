import Flutter
import UIKit

class NativeSegmentedControlViewFactory: NSObject, FlutterPlatformViewFactory {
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
    return NativeSegmentedControlView(frame: frame, viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeSegmentedControlView: NSObject, FlutterPlatformView {
  private let segmentedControl: UISegmentedControl
  private let channel: FlutterMethodChannel

  init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    segmentedControl = UISegmentedControl()
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/segmented_control/\(viewId)",
      binaryMessenger: messenger
    )
    super.init()

    segmentedControl.frame = frame
    segmentedControl.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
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
    return segmentedControl
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let labels = dict["labels"] as? [String] {
      segmentedControl.removeAllSegments()
      for (i, label) in labels.enumerated() {
        segmentedControl.insertSegment(withTitle: label, at: i, animated: false)
      }
    }
    if let selectedIndex = dict["selectedIndex"] as? Int {
      segmentedControl.selectedSegmentIndex = selectedIndex >= 0 ? selectedIndex : UISegmentedControl.noSegment
    }
    if let enabled = dict["enabled"] as? Bool { segmentedControl.isEnabled = enabled }
  }

  @objc private func handleValueChanged() {
    channel.invokeMethod("onChanged", arguments: segmentedControl.selectedSegmentIndex)
  }
}
