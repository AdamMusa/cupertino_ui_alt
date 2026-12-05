// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit
import FlutterMacOS

/// Opens the Mac's own font panel for `CupertinoFontPicker`.
///
/// Not a platform view, and not a modal either. `NSFontPanel` is a floating
/// utility window that stays up beside the app's own window and reports the
/// user's changes as they happen, which is why `FontPickerApi.present` is void
/// and the answers come back over `FontPickerEvents` instead.
///
/// ## One panel for the whole application
///
/// `NSFontPanel.shared` is a single object per process, like `NSColorPanel`.
/// It is created lazily -- measured on macOS 27 in a fresh process,
/// `NSFontPanel.sharedFontPanelExists` is false and
/// `NSFontManager.shared.fontPanel(false)` is nil until something touches
/// `.shared` -- but from then on there is exactly one, and whoever asked last
/// owns it.
///
/// So this presenter holds at most one open picker, not a dictionary of them
/// keyed by id the way the alert presenter does. A second `present` takes the
/// panel over: the first request is reported closed and stops receiving
/// changes, and the second one owns the panel. Refusing the second call was
/// the alternative and is worse, because the caller would be holding a handle
/// to a picker that silently never reports. Nothing can be done about the
/// third case -- the application's own Format menu, or any other code in the
/// process, putting the panel up -- except to let the window's close
/// notification report it, which is the same path a user dismissal takes.
///
/// ## `changeFont(_:)` is not a delegate method
///
/// There is no `NSFontPanelDelegate`. The panel talks to `NSFontManager`, and
/// the manager sends its `action` -- measured as `changeFont:` by default --
/// to its `target`, falling back to the responder chain when there is none.
/// This presenter is not a view and is never a first responder, so the
/// responder chain would never reach it; it makes itself the manager's target
/// explicitly instead, and that is what delivers `changeFont(_:)`. Measured:
/// `NSApplication.sendAction` reaches a plain `NSObject` target that is in no
/// responder chain, and the `sender` it arrives with is the `NSFontManager`.
///
/// The target is held **weakly** -- measured: assigning a local object and
/// then releasing the local reference leaves `NSFontManager.shared.target`
/// nil -- so a deallocated presenter cannot be messaged. It is still cleared
/// on close, because a live presenter with no panel up must not go on
/// swallowing the rest of the application's `changeFont:`.
final class NativeFontPickerPresenter: NSObject, FontPickerApi {
  /// The one picker that can be open, and everything that has to be put back
  /// when it closes.
  private final class Open {
    let id: Int64
    let events: FontPickerEvents

    /// The font the panel's changes are applied to.
    ///
    /// Kept here rather than read back off the panel, because the panel has no
    /// getter for its own font: `NSFontPanel` publishes
    /// `setPanelFont(_:isMultiple:)` and `convert(_:)` and nothing that reads.
    /// `convert(_:)` applies the panel's selection to whatever font it is
    /// given, so the font it is given has to be the one this picker last
    /// reported -- see `changeFont(_:)`.
    var current: NSFont

    /// The appearance the shared panel had before this picker pinned one, so
    /// a pinned brightness does not outlive the picker that asked for it.
    let previousAppearance: NSAppearance?

    var observer: NSObjectProtocol?

    init(id: Int64, events: FontPickerEvents, current: NSFont, previousAppearance: NSAppearance?) {
      self.id = id
      self.events = events
      self.current = current
      self.previousAppearance = previousAppearance
    }
  }

  private let messenger: FlutterBinaryMessenger

  /// Held only because every macOS presenter is constructed with one. Unlike
  /// the alert's sheet and the menu's pop-up point, nothing here needs
  /// `registrar.view`: `NSFontPanel` is a free-floating window that AppKit
  /// positions itself, with no parent window and no anchor rect.
  private let registrar: FlutterPluginRegistrar

  private var open: Open?

  /// Guards `changeFont(_:)` against re-entering itself. See there.
  private var isChanging = false

  init(messenger: FlutterBinaryMessenger, registrar: FlutterPluginRegistrar) {
    self.messenger = messenger
    self.registrar = registrar
    super.init()
    FontPickerApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  deinit {
    // Not `close(reporting:)`: reporting from deinit would message a Flutter
    // channel on an engine that is going away. Only the application-wide state
    // has to be put back.
    if let observer = open?.observer {
      NotificationCenter.default.removeObserver(observer)
    }
    if (NSFontManager.shared.target as AnyObject?) === self {
      NSFontManager.shared.target = nil
    }
  }

  // MARK: - FontPickerApi

  func present(request: NativeFontPickerRequest) throws {
    guard let id = request.id else {
      // The Dart side is the only one that allocates ids and always sends one.
      // Without it there is no channel to report on and no way to close this
      // picker again, so there is nothing worth opening.
      return
    }

    // Hand the shared panel over before touching it, so the previous owner's
    // appearance is restored and its handle is told it is finished.
    close(reporting: true)

    let manager = NSFontManager.shared
    let panel = NSFontPanel.shared
    let font =
      Self.font(from: request.initialFont)
      ?? manager.selectedFont
      ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)

    let entry = Open(
      id: id,
      events: FontPickerEvents(binaryMessenger: messenger, messageChannelSuffix: "\(id)"),
      current: font,
      previousAppearance: panel.appearance
    )
    open = entry

    if let appearance = BrightnessCodec.appearance(request.brightness) {
      panel.appearance = appearance
    }

    // Both, and in this order. `setSelectedFont` is what the manager answers
    // `selectedFont` with and what the next `convert(_:)` starts from;
    // `setPanelFont` is what moves the panel's own three lists. Measured: a
    // `setSelectedFont` made *before* anything has touched `NSFontPanel.shared`
    // does not reach the panel at all -- `panel.convert(systemFont(12))` came
    // back as the system font at 12 -- so the panel has to exist first, which
    // is why `.shared` is read above and not inside an `if`.
    manager.setSelectedFont(font, isMultiple: false)
    panel.setPanelFont(font, isMultiple: false)

    // The panel is a window and closing is the only thing it reports. This is
    // also the path a `dismiss` takes: measured, `NSWindow.close()` posts
    // `willCloseNotification` even for a panel that was never ordered in.
    entry.observer = NotificationCenter.default.addObserver(
      forName: NSWindow.willCloseNotification,
      object: panel,
      queue: .main
    ) { [weak self] _ in
      self?.close(reporting: true)
    }

    // See the class documentation: this, not a delegate, is what delivers
    // `changeFont(_:)`.
    manager.target = self
    manager.orderFrontFontPanel(self)
    // The request's anchor is deliberately unused. `NSFontPanel` is a
    // free-floating window that AppKit positions and whose frame the user
    // moves and the system remembers; pointing it at a rect in the Flutter
    // view is not something the class offers, and moving it there by hand
    // would override a position the user chose.
  }

  func dismiss(id: Int64) throws {
    guard let entry = open, entry.id == id else { return }
    guard NSFontPanel.sharedFontPanelExists else {
      close(reporting: true)
      return
    }
    // Closing posts `willCloseNotification`, which is what reports it, so the
    // caller sees one close event whether the user or this method caused it.
    NSFontPanel.shared.close()
  }

  // MARK: - NSFontManager's action

  @objc func changeFont(_ sender: Any?) {
    guard let entry = open, !isChanging else { return }
    // `setSelectedFont` below moves the panel's own lists, and whether AppKit
    // can turn that into another `changeFont:` is not something a headless
    // probe can answer. The flag makes the question moot rather than leaving a
    // loop that only a user could find.
    isChanging = true
    defer { isChanging = false }
    let manager = (sender as? NSFontManager) ?? NSFontManager.shared
    // `convert(_:)` applies the manager's *pending* change to the font it is
    // given, which is why the running font is kept in `entry.current` rather
    // than re-derived. Measured, and more narrowly than it sounds: a pending
    // change is the only thing it applies. With the panel showing
    // Georgia-Bold 18, `NSFontManager.shared.convert(systemFont(13))` returns
    // the system font at 13 unchanged -- after `setPanelFont`, after
    // `setSelectedFont`, after both -- while `NSFontPanel.shared.convert` of
    // the same font returns Georgia at 18. So this line reads the panel only
    // because a real interaction with the panel's own controls leaves a
    // pending change behind, which is the contract `changeFont(_:)` is
    // dispatched under and what every AppKit client relies on. It follows that
    // a synthetic `sendAction` to this selector reports the running font back
    // unchanged rather than the panel's: that is the probe being unreal, not
    // this being wrong, and it is why the value this reports is verified only
    // against a user's own click.
    //
    // The rest, measured on the same panel: with it showing Helvetica Neue
    // Condensed Black at 17, `panel.convert(systemFont(12))` returns
    // `HelveticaNeue` at 17 -- the family and the size, with the condensed
    // black face lost, because the source font carried no condensed trait,
    // while `panel.convert(base)` returns `HelveticaNeue-CondensedBlack` at
    // 17. So converting anything other than the font this picker last
    // reported quietly drops the face.
    let next = manager.convert(entry.current)
    entry.current = next
    // Keeps the manager's own idea of the selection in step, which is what
    // every AppKit client of the font panel does from its own `changeFont(_:)`.
    manager.setSelectedFont(next, isMultiple: false)
    entry.events.onChanged(font: Self.selection(from: next)) { _ in }
  }

  // MARK: - Closing

  /// Gives up the shared panel and puts back everything this picker changed.
  private func close(reporting: Bool) {
    guard let entry = open else { return }
    open = nil
    if let observer = entry.observer {
      NotificationCenter.default.removeObserver(observer)
    }
    let manager = NSFontManager.shared
    if (manager.target as AnyObject?) === self {
      manager.target = nil
    }
    if NSFontPanel.sharedFontPanelExists {
      NSFontPanel.shared.appearance = entry.previousAppearance
    }
    if reporting {
      entry.events.onClosed { _ in }
    }
  }

  // MARK: - The conversion, both ways

  /// An `NSFont` for the selection the Dart side named, or nil if it named
  /// nothing usable.
  ///
  /// Lossy in one direction only, and on purpose. The PostScript name
  /// identifies a face exactly and is tried first; measured,
  /// `NSFont(name: "HelveticaNeue-CondensedBlack", size: 17)` resolves and
  /// `NSFont(name:)` returns nil for a name no font has, so the fallback below
  /// only runs when the face is genuinely not installed. Falling back to the
  /// family plus the two traits then loses the face: measured,
  /// `font(withFamily: "Helvetica Neue", traits: .boldFontMask, weight: 9)`
  /// gives `HelveticaNeue-Bold`, not the condensed black the caller may have
  /// started from. That is the documented cost of a selection that carries two
  /// booleans where `NSFontTraitMask` carries nine bits and a weight.
  private static func font(from selection: NativeFontSelection?) -> NSFont? {
    guard let selection else { return nil }
    let size = CGFloat(selection.size ?? Double(NSFont.systemFontSize))
    if let name = selection.postScriptName, let exact = NSFont(name: name, size: size) {
      return exact
    }
    guard let family = selection.familyName else { return nil }
    var traits: NSFontTraitMask = []
    if selection.bold == true { traits.insert(.boldFontMask) }
    if selection.italic == true { traits.insert(.italicFontMask) }
    // 5 and 9 on `NSFontManager`'s own 0...15 scale. Measured with
    // `NSFontManager.availableMembers(ofFontFamily: "Helvetica Neue")`:
    // `HelveticaNeue` is weight 5 and `HelveticaNeue-Bold` is 9.
    let weight = selection.bold == true ? 9 : 5
    if let matched = NSFontManager.shared.font(
      withFamily: family,
      traits: traits,
      weight: weight,
      size: size
    ) {
      return matched
    }
    // `NSFont(name:)` is lenient about what a name is: measured, it resolves
    // the family name "Helvetica Neue" to `HelveticaNeue` and the full display
    // name "Helvetica Neue Condensed Black" to `HelveticaNeue-CondensedBlack`.
    // Worth one more try before giving up on the caller's string.
    return NSFont(name: family, size: size)
  }

  /// The selection to report for a font the user picked.
  ///
  /// Also lossy, and the schema says which part: `NSFontTraitMask` carries
  /// condensed, expanded, narrow, monospace and a nine-step weight, and only
  /// bold and italic have a `TextStyle` field to land in. Measured on macOS 27,
  /// `HelveticaNeue-CondensedBlack` reports family "Helvetica Neue",
  /// PostScript name "HelveticaNeue-CondensedBlack", trait mask 66
  /// (bold | condensed) and weight 11 -- so what crosses is the family, the
  /// exact face name, the size, bold and italic, and what is dropped is the
  /// condensed bit and the distinction between weight 9 and weight 11.
  private static func selection(from font: NSFont) -> NativeFontSelection {
    let traits = NSFontManager.shared.traits(of: font)
    return NativeFontSelection(
      // `fontName` is the PostScript name for every installed face. The one
      // exception is the system font, whose name is the private
      // ".AppleSystemUIFont"; a caller cannot resolve that string either, which
      // is why `familyName` is what `toTextStyle` uses on the Dart side.
      familyName: font.familyName,
      postScriptName: font.fontName,
      size: Double(font.pointSize),
      bold: traits.contains(.boldFontMask),
      italic: traits.contains(.italicFontMask)
    )
  }
}
