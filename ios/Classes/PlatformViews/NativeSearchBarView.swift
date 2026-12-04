import Flutter
import UIKit

class NativeSearchBarViewFactory: NSObject, FlutterPlatformViewFactory {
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
    return NativeSearchBarView(frame: frame, viewId: viewId, args: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

class NativeSearchBarView: NSObject, FlutterPlatformView, UISearchBarDelegate {
  private let searchBar: UISearchBar
  private let channel: FlutterMethodChannel

  init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    searchBar = UISearchBar(frame: frame)
    channel = FlutterMethodChannel(
      name: "cupertino_ui_alt/search_bar/\(viewId)",
      binaryMessenger: messenger
    )
    super.init()

    searchBar.delegate = self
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
    return searchBar
  }

  private func applyProperties(from args: Any?) {
    guard let dict = args as? [String: Any?] else { return }
    if let text = dict["text"] as? String, text != searchBar.text { searchBar.text = text }
    if let placeholder = dict["placeholder"] as? String { searchBar.placeholder = placeholder }
  }

  func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
    channel.invokeMethod("onChanged", arguments: searchText)
  }

  func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
    channel.invokeMethod("onSubmitted", arguments: searchBar.text ?? "")
    searchBar.resignFirstResponder()
  }
}
