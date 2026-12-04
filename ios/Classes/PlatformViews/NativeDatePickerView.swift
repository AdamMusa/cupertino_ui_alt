import Flutter
import UIKit

class NativeDatePickerViewFactory: NSObject, FlutterPlatformViewFactory {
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
    return NativeDatePickerView(frame: frame, viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeDatePickerView: NSObject, FlutterPlatformView {
  private let picker: UIDatePicker
  private let channel: FlutterMethodChannel

  init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    picker = UIDatePicker(frame: frame)
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/date_picker/\(viewId)",
      binaryMessenger: messenger
    )
    super.init()

    if #available(iOS 13.4, *) { picker.preferredDatePickerStyle = .wheels }
    picker.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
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
    return picker
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let mode = dict["mode"] as? String {
      switch mode {
      case "time": picker.datePickerMode = .time
      case "dateAndTime": picker.datePickerMode = .dateAndTime
      default: picker.datePickerMode = .date
      }
    }
    if let millis = dict["valueMillis"] as? Int {
      picker.date = Date(timeIntervalSince1970: Double(millis) / 1000)
    }
    if let millis = dict["minMillis"] as? Int {
      picker.minimumDate = Date(timeIntervalSince1970: Double(millis) / 1000)
    }
    if let millis = dict["maxMillis"] as? Int {
      picker.maximumDate = Date(timeIntervalSince1970: Double(millis) / 1000)
    }
  }

  @objc private func handleValueChanged() {
    channel.invokeMethod("onChanged", arguments: Int(picker.date.timeIntervalSince1970 * 1000))
  }
}
