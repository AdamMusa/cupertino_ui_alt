// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit
import FlutterMacOS

/// Pops `CupertinoMenuAnchor`'s menu up as a real `NSMenu`.
///
/// Not a platform view: a menu is a window of its own that AppKit puts over
/// everything, positioned against a rectangle. The anchor — the button the
/// menu hangs off — stays the Flutter widget it was, and only the menu is
/// replaced, which is the part AppKit does that no painted menu can: keyboard
/// navigation, type-to-select, scrolling when the menu is taller than the
/// screen, and the real menu material.
final class NativeMenuPresenter: NSObject, NSMenuDelegate {
  private let channel: FlutterMethodChannel
  private let registrar: FlutterPluginRegistrar
  private var open: [Int: NSMenu] = [:]
  private var answers: [Int: (Int?) -> Void] = [:]

  init(messenger: FlutterBinaryMessenger, registrar: FlutterPluginRegistrar) {
    channel = FlutterMethodChannel(name: "cupertino_ui_alt/menu", binaryMessenger: messenger)
    self.registrar = registrar
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let arguments = call.arguments as? [String: Any], let id = arguments.int("id") else {
      result(
        FlutterError(code: "bad-arguments", message: "expected a map with an id", details: nil))
      return
    }
    switch call.method {
    case "show":
      show(id: id, arguments: arguments, result: result)
    case "dismiss":
      dismiss(id: id)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func show(id: Int, arguments: [String: Any], result: @escaping FlutterResult) {
    guard let host = registrar.view else {
      result(nil)
      return
    }

    var answered = false
    let answer: (Int?) -> Void = { [weak self] index in
      guard !answered else { return }
      answered = true
      self?.open.removeValue(forKey: id)
      self?.answers.removeValue(forKey: id)
      result(index)
    }
    answers[id] = answer

    let menu = NSMenu()
    menu.delegate = self
    menu.identifier = NSUserInterfaceItemIdentifier("cupertino_ui_alt/\(id)")
    menu.appearance = BrightnessCodec.appearance(arguments["brightness"])
    // Flutter has already resolved the theme's font metrics; the menu keeps
    // AppKit's own, which is what every other menu on the Mac uses.
    menu.autoenablesItems = false

    let items = arguments["items"] as? [[String: Any]] ?? []
    for (index, raw) in items.enumerated() {
      if raw.bool("separator") == true {
        menu.addItem(.separator())
        continue
      }
      let item = NSMenuItem(
        title: raw.string("title") ?? "",
        action: #selector(handleSelection(_:)),
        keyEquivalent: ""
      )
      item.target = self
      item.tag = index
      item.isEnabled = raw.bool("enabled") ?? true
      item.representedObject = id
      if raw.bool("destructive") == true {
        // AppKit has no destructive menu item, and the convention the system's
        // own menus follow is a red title.
        item.attributedTitle = NSAttributedString(
          string: item.title,
          attributes: [.foregroundColor: NSColor.systemRed]
        )
      }
      if let subtitle = raw.string("subtitle") {
        if #available(macOS 14.4, *) {
          item.subtitle = subtitle
        }
        // Before macOS 14.4 a menu row has nowhere to put a second line, so it
        // is dropped rather than crammed into the title.
      }
      if let symbol = raw.string("symbol") {
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
      }
      menu.addItem(item)
    }

    open[id] = menu

    // Flutter's rect is in logical pixels from the top-left of its view;
    // AppKit wants a point in the view's own coordinates. The Flutter view is
    // flipped, so the two agree on the y axis — but the check stays, because a
    // view that is not flipped would otherwise place the menu at the far edge.
    let anchor = arguments["anchor"] as? [NSNumber] ?? []
    var point = NSPoint.zero
    if anchor.count == 4 {
      let x = CGFloat(anchor[0].doubleValue)
      let top = CGFloat(anchor[1].doubleValue)
      let height = CGFloat(anchor[3].doubleValue)
      point =
        host.isFlipped
        ? NSPoint(x: x, y: top + height)
        : NSPoint(x: x, y: host.bounds.height - (top + height))
    }
    menu.popUp(positioning: nil, at: point, in: host)
    // popUp runs the menu's own event loop and returns once it has closed. If
    // no item was chosen, menuDidClose has already fired and answered; this is
    // the belt-and-braces case where it did not.
    answer(nil)
  }

  private func dismiss(id: Int) {
    guard let menu = open[id] else { return }
    menu.cancelTracking()
  }

  @objc private func handleSelection(_ sender: NSMenuItem) {
    guard let id = sender.representedObject as? Int else { return }
    answers[id]?(sender.tag)
  }

  // MARK: - NSMenuDelegate

  func menuDidClose(_ menu: NSMenu) {
    guard let identifier = menu.identifier?.rawValue,
      let id = Int(identifier.split(separator: "/").last ?? "")
    else { return }
    // Deferred, because an item's action fires after menuDidClose. Answering
    // here immediately would report "dismissed" for a menu the user did pick
    // from; by the next turn of the run loop the action has run and `answered`
    // is set, so this only lands for a genuine dismissal.
    DispatchQueue.main.async { [weak self] in
      self?.answers[id]?(nil)
    }
  }
}
