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
///
/// `MenuApi` is set up with no `messageChannelSuffix` for the same reason:
/// there is no platform view id to key a per-instance channel by, so one
/// instance handles every menu in the process, keyed by the id the Dart side
/// allocates.
final class NativeMenuPresenter: NSObject, MenuApi, NSMenuDelegate {
  private let registrar: FlutterPluginRegistrar
  private var open: [Int64: NSMenu] = [:]
  private var answers: [Int64: (Int64?) -> Void] = [:]

  init(messenger: FlutterBinaryMessenger, registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    super.init()
    MenuApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  // MARK: - MenuApi

  func show(request: NativeMenuRequest, completion: @escaping (Result<Int64?, Error>) -> Void) {
    guard let id = request.id else {
      // The Dart side is the only one that allocates ids, and it always sends
      // one. Without it there would be no way to take this menu down again, so
      // there is nothing worth popping up.
      completion(.success(nil))
      return
    }
    guard let host = registrar.view else {
      completion(.success(nil))
      return
    }

    var answered = false
    let answer: (Int64?) -> Void = { [weak self] index in
      guard !answered else { return }
      answered = true
      self?.open.removeValue(forKey: id)
      self?.answers.removeValue(forKey: id)
      completion(.success(index))
    }
    answers[id] = answer

    let menu = NSMenu()
    menu.delegate = self
    menu.identifier = NSUserInterfaceItemIdentifier("cupertino_ui_alt/\(id)")
    menu.appearance = BrightnessCodec.appearance(request.brightness)
    // Flutter has already resolved the theme's font metrics; the menu keeps
    // AppKit's own, which is what every other menu on the Mac uses.
    menu.autoenablesItems = false

    for (index, raw) in (request.items ?? []).enumerated() {
      if raw.separator == true {
        menu.addItem(.separator())
        continue
      }
      let item = NSMenuItem(
        title: raw.title ?? "",
        action: #selector(handleSelection(_:)),
        keyEquivalent: ""
      )
      item.target = self
      item.tag = index
      item.isEnabled = raw.enabled ?? true
      item.representedObject = id
      if raw.destructive == true {
        // AppKit has no destructive menu item, and the convention the system's
        // own menus follow is a red title.
        item.attributedTitle = NSAttributedString(
          string: item.title,
          attributes: [.foregroundColor: NSColor.systemRed]
        )
      }
      if let subtitle = raw.subtitle {
        if #available(macOS 14.4, *) {
          item.subtitle = subtitle
        }
        // Before macOS 14.4 a menu row has nowhere to put a second line, so it
        // is dropped rather than crammed into the title.
      }
      if let symbol = raw.symbol {
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
      }
      menu.addItem(item)
    }

    open[id] = menu

    // Flutter's rect is in logical pixels from the top-left of its view;
    // AppKit wants a point in the view's own coordinates. The Flutter view is
    // flipped, so the two agree on the y axis — but the check stays, because a
    // view that is not flipped would otherwise place the menu at the far edge.
    var point = NSPoint.zero
    if let anchor = request.anchor {
      let x = CGFloat(anchor.x ?? 0)
      let top = CGFloat(anchor.y ?? 0)
      let height = CGFloat(anchor.height ?? 0)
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

  func dismiss(id: Int64) throws {
    guard let menu = open[id] else { return }
    menu.cancelTracking()
  }

  @objc private func handleSelection(_ sender: NSMenuItem) {
    guard let id = sender.representedObject as? Int64 else { return }
    answers[id]?(Int64(sender.tag))
  }

  // MARK: - NSMenuDelegate

  func menuDidClose(_ menu: NSMenu) {
    guard let identifier = menu.identifier?.rawValue,
      let id = Int64(identifier.split(separator: "/").last ?? "")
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
