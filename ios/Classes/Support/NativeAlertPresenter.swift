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
/// down without being able to see it. That is also why `AlertApi` is set up
/// with no `messageChannelSuffix`: there is no platform view id to key a
/// channel by, so there is one channel for the whole plugin.
final class NativeAlertPresenter: NSObject, AlertApi {
  private var presented: [Int64: UIAlertController] = [:]

  init(messenger: FlutterBinaryMessenger) {
    super.init()
    AlertApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  // MARK: - AlertApi

  func present(
    request: NativeAlertRequest,
    completion: @escaping (Result<Int64?, Error>) -> Void
  ) {
    guard let id = request.id else {
      // The Dart side is the only one that allocates ids, and it always sends
      // one. Without it there would be no way to take this alert down again,
      // so there is nothing worth presenting.
      completion(.success(nil))
      return
    }
    guard let host = Self.topViewController() else {
      // No window to present from. Reporting nil rather than an error lets the
      // Dart side treat it as "dismissed without a choice", which is the same
      // thing the user would see.
      completion(.success(nil))
      return
    }
    let style: UIAlertController.Style = request.style == .actionSheet ? .actionSheet : .alert
    let controller = UIAlertController(
      title: request.title,
      message: request.message,
      preferredStyle: style
    )
    controller.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(request.brightness)

    // The result is sent exactly once: on the first action tapped, or on nil
    // if the alert goes away another way. `answered` guards the double call
    // that would otherwise crash the engine.
    var answered = false
    let answer: (Int64?) -> Void = { [weak self] index in
      guard !answered else { return }
      answered = true
      self?.presented.removeValue(forKey: id)
      completion(.success(index))
    }

    for (index, action) in (request.actions ?? []).enumerated() {
      let alertAction = UIAlertAction(
        title: action.title ?? "",
        style: Self.actionStyle(action.style)
      ) { _ in
        answer(Int64(index))
      }
      alertAction.isEnabled = action.enabled ?? true
      controller.addAction(alertAction)
      if action.preferred == true, alertAction.isEnabled {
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

  func dismiss(id: Int64) throws {
    guard let controller = presented.removeValue(forKey: id) else { return }
    guard controller.presentingViewController != nil else { return }
    controller.dismiss(animated: true)
  }

  // MARK: - Lookup

  private static func actionStyle(_ style: NativeAlertActionStyle?) -> UIAlertAction.Style {
    switch style {
    case .cancel: return .cancel
    case .destructive: return .destructive
    case .normal, nil: return .default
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
