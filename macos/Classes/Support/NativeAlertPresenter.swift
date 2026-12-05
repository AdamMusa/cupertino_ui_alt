// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit
import FlutterMacOS

/// Presents `CupertinoAlertDialog` and `CupertinoActionSheet` as real
/// `NSAlert`s, as a sheet on the app's window.
///
/// AppKit has no action sheet, so both arrive here: `NSAlert` is the modal a
/// Mac app has, and a Mac user asked to choose between a few titled options
/// expects exactly this sheet rather than something sliding up from the bottom
/// edge of the window.
///
/// `NSAlert` orders its buttons right to left from the trailing edge, which is
/// the opposite of a `UIAlertController` and of the Flutter-painted dialog. The
/// order sent from Dart is the logical one, so it is reversed here rather than
/// on the Dart side, where it would have been wrong for iOS.
final class NativeAlertPresenter: NSObject {
  private let channel: FlutterMethodChannel
  private let registrar: FlutterPluginRegistrar
  private var presented: [Int: NSAlert] = [:]

  init(messenger: FlutterBinaryMessenger, registrar: FlutterPluginRegistrar) {
    channel = FlutterMethodChannel(name: "cupertino_ui_alt/alert", binaryMessenger: messenger)
    self.registrar = registrar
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

  private func present(id: Int, arguments: [String: Any], result: @escaping FlutterResult) {
    let alert = NSAlert()
    alert.messageText = arguments.string("title") ?? ""
    alert.informativeText = arguments.string("message") ?? ""
    alert.alertStyle = .informational

    let actions = arguments["actions"] as? [[String: Any]] ?? []
    // An alert's buttons sit in a row, and NSAlert puts the first one it is
    // given at the trailing edge. A Mac alert reads with its default action
    // rightmost and Flutter lists that one first, so the row is reversed.
    //
    // An action sheet is not a row: it is a list of choices, which NSAlert
    // stacks, keeping the order it was given and moving the Escape-bound
    // cancel button to the bottom by itself. Reversing that one would put the
    // choices in the wrong order, so it is sent as it came.
    let isSheet = arguments.string("style") == "actionSheet"
    let numbered = Array(actions.enumerated())
    let ordered = isSheet ? numbered : numbered.reversed()
    var buttonIndices: [Int] = []
    var preferred: NSButton?
    for (index, action) in ordered {
      let button = alert.addButton(withTitle: action.string("title") ?? "")
      button.isEnabled = action.bool("enabled") ?? true
      if action.string("style") == "cancel" {
        // Binds Escape to it, which is what a cancel action means.
        button.keyEquivalent = "\u{1b}"
      }
      if action.bool("preferred") == true {
        button.keyEquivalent = "\r"
        preferred = button
      }
      if action.string("style") == "destructive" {
        button.hasDestructiveAction = true
      }
      buttonIndices.append(index)
    }

    // NSAlert makes the first button it is given the default one — bound to
    // Return and drawn filled. Upstream has a name for that, `isDefaultAction`
    // on a CupertinoDialogAction, and an action sheet has no such thing at
    // all. So a button is the default here only when Flutter said it was;
    // anything else would be this package inventing emphasis that the widget
    // it stands in for never had.
    if preferred == nil {
      for button in alert.buttons where button.keyEquivalent == "\r" {
        button.keyEquivalent = ""
      }
    }

    var answered = false
    let answer: (Int?) -> Void = { [weak self] index in
      guard !answered else { return }
      answered = true
      self?.presented.removeValue(forKey: id)
      result(index)
    }

    presented[id] = alert
    // The Flutter view's own window, not `keyWindow`: an app that is not
    // frontmost has no key window, and a sheet has to attach to the window the
    // Flutter content is in rather than to whichever window AppKit lists
    // first.
    guard
      let window = registrar.view?.window ?? NSApplication.shared.keyWindow
        ?? NSApplication.shared.windows.first(where: { $0.isVisible })
    else {
      answer(nil)
      return
    }
    // Before the sheet goes up, not after: setting it afterwards shows the
    // panel in the system's appearance for a frame and then repaints it, which
    // reads as a flash. Nil leaves the panel following the window, which is
    // what an app that never pinned a brightness should get.
    if let appearance = BrightnessCodec.appearance(arguments["brightness"]) {
      alert.window.appearance = appearance
    }
    alert.beginSheetModal(for: window) { response in
      // NSAlert numbers its buttons from .alertFirstButtonReturn in the order
      // they were added, which is the reversed order above.
      let position = response.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
      guard position >= 0, position < buttonIndices.count else {
        answer(nil)
        return
      }
      answer(buttonIndices[position])
    }
  }

  private func dismiss(id: Int) {
    guard let alert = presented.removeValue(forKey: id) else { return }
    guard let sheet = alert.window as NSWindow?, sheet.isVisible,
      let parent = sheet.sheetParent
    else { return }
    parent.endSheet(sheet, returnCode: .cancel)
  }
}
