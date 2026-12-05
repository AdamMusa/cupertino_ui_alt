// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Flutter
import UIKit

/// Presents `CupertinoAlertDialog` and `CupertinoActionSheet` as real
/// `UIAlertController`s.
///
/// Not a platform view: an alert is presented by the application over
/// everything else, so there is nothing to embed and nothing for Flutter to
/// size. The Flutter route that asked for it stays in the widget tree with no
/// visible content of its own, which is what keeps the actions' callbacks —
/// and the `Navigator.pop` almost all of them make — working unchanged.
///
/// One instance handles every alert in the process, keyed by the id the Dart
/// side allocates, so a route that is popped from Dart can take its own alert
/// down without being able to see it.
final class NativeAlertPresenter: NSObject {
  private let channel: FlutterMethodChannel
  private var presented: [Int: UIAlertController] = [:]

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "cupertino_ui_alt/alert", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let arguments = call.arguments as? [String: Any],
      let id = arguments.int("id")
    else {
      result(
        FlutterError(code: "bad-arguments", message: "expected a map with an id", details: nil))
      return
    }
    switch call.method {
    case "present":
      present(id: id, arguments: arguments, result: result)
    case "dismiss":
      dismiss(id: id)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Presenting

  private func present(id: Int, arguments: [String: Any], result: @escaping FlutterResult) {
    guard let host = Self.topViewController() else {
      // No window to present from. Reporting nil rather than an error lets the
      // Dart side treat it as "dismissed without a choice", which is the same
      // thing the user would see.
      result(nil)
      return
    }
    let style: UIAlertController.Style =
      arguments.string("style") == "actionSheet" ? .actionSheet : .alert
    let controller = UIAlertController(
      title: arguments.string("title"),
      message: arguments.string("message"),
      preferredStyle: style
    )
    controller.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      arguments["brightness"])

    // The result is sent exactly once: on the first action tapped, or on nil
    // if the alert goes away another way. `answered` guards the double call
    // that would otherwise crash the engine.
    var answered = false
    let answer: (Int?) -> Void = { [weak self] index in
      guard !answered else { return }
      answered = true
      self?.presented.removeValue(forKey: id)
      result(index)
    }

    let actions = arguments["actions"] as? [[String: Any]] ?? []
    for (index, action) in actions.enumerated() {
      let alertAction = UIAlertAction(
        title: action.string("title") ?? "",
        style: Self.actionStyle(action.string("style"))
      ) { _ in
        answer(index)
      }
      alertAction.isEnabled = action.bool("enabled") ?? true
      controller.addAction(alertAction)
      if action.bool("preferred") == true, alertAction.isEnabled {
        controller.preferredAction = alertAction
      }
    }

    if style == .actionSheet, host.traitCollection.userInterfaceIdiom == .pad,
      let popover = controller.popoverPresentationController
    {
      // iPad only, and required there: an action sheet is a popover on iPad
      // and UIKit raises if it has nothing to point at. It is given the bottom
      // centre of the host view, where the sheet would have come from on a
      // phone.
      //
      // Deliberately not on iPhone. From iOS 26 a source makes the sheet
      // anchor itself over that view on every idiom, and drops the Cancel
      // button, because tapping outside is then the implicit cancel. With no
      // source the system centres the sheet and keeps Cancel — which is what
      // a CupertinoActionSheet has, cancelButton and all. Below iOS 26 the
      // same sourceless presentation is the bottom sheet it always was.
      //
      // So the centred card an iOS 26 phone shows is not this package losing
      // the bottom sheet: it is what UIKit now draws, and showCupertinoModalPopup
      // has no anchor to offer it even if we wanted the other one.
      popover.sourceView = host.view
      popover.sourceRect = CGRect(
        x: host.view.bounds.midX,
        y: host.view.bounds.maxY,
        width: 0,
        height: 0
      )
      popover.permittedArrowDirections = []
    }

    presented[id] = controller
    host.present(controller, animated: true) { [weak self, weak controller] in
      // Presentation can fail silently — another alert already going up, or
      // the host being torn down — and then no action will ever fire. If the
      // controller is not on screen by the time the animation is over, the
      // Dart side is told now rather than waiting forever.
      if controller?.presentingViewController == nil {
        self?.presented.removeValue(forKey: id)
        answer(nil)
      }
    }
  }

  private func dismiss(id: Int) {
    guard let controller = presented.removeValue(forKey: id) else { return }
    guard controller.presentingViewController != nil else { return }
    controller.dismiss(animated: true)
  }

  // MARK: - Lookup

  private static func actionStyle(_ raw: String?) -> UIAlertAction.Style {
    switch raw {
    case "cancel": return .cancel
    case "destructive": return .destructive
    default: return .default
    }
  }

  /// The view controller an alert should be presented from.
  ///
  /// Walks down from the key window's root through anything already presented,
  /// because presenting on a controller that is itself covered does nothing.
  private static func topViewController() -> UIViewController? {
    let scene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
      ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    var top = scene?.windows.first { $0.isKeyWindow }?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }
}
