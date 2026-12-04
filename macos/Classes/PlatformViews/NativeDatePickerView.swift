import AppKit
import FlutterMacOS

class NativeDatePickerViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    return NativeDatePickerView(viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeDatePickerView: NSView {
  private let picker: NSDatePicker
  private let channel: FlutterMethodChannel

  init(viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    picker = NSDatePicker()
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/date_picker/\(viewId)",
      binaryMessenger: messenger
    )
    super.init(frame: .zero)

    picker.datePickerStyle = .clockAndCalendar
    picker.target = self
    picker.action = #selector(handleValueChanged)
    addSubview(picker)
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
    picker.frame = bounds
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let mode = dict["mode"] as? String {
      switch mode {
      case "time": picker.datePickerElements = .hourMinute
      case "dateAndTime": picker.datePickerElements = [.yearMonthDay, .hourMinute]
      default: picker.datePickerElements = .yearMonthDay
      }
    }
    if let millis = dict["valueMillis"] as? Int {
      picker.dateValue = Date(timeIntervalSince1970: Double(millis) / 1000)
    }
    if let millis = dict["minMillis"] as? Int {
      picker.minDate = Date(timeIntervalSince1970: Double(millis) / 1000)
    }
    if let millis = dict["maxMillis"] as? Int {
      picker.maxDate = Date(timeIntervalSince1970: Double(millis) / 1000)
    }
  }

  @objc private func handleValueChanged() {
    channel.invokeMethod("onChanged", arguments: Int(picker.dateValue.timeIntervalSince1970 * 1000))
  }
}
