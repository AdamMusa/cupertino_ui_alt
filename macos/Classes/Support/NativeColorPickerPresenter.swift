// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit
import FlutterMacOS

/// Opens `CupertinoColorPicker` on the shared `NSColorPanel`.
///
/// Not a platform view and not modal: `NSColorPanel` is a free-floating
/// modeless panel that stays up until something closes it, so `present`
/// returns as soon as it is on screen and every colour the user moves through
/// goes back up the `ColorPickerEvents` channel keyed by the request's id.
///
/// ## There is one panel, and it belongs to the application
///
/// `NSColorPanel.shared` is a single object for the whole process — the same
/// one the Format ▸ Show Colors menu item opens, the same one every
/// `NSColorWell` in the host app edits. Three consequences run through
/// everything below.
///
/// **Two pickers cannot both own it.** A second `present` while one of this
/// package's pickers is already up *supersedes* the first: the panel is
/// retargeted at the new request, and the old one is told `onClosed` because
/// nothing the user does from here on is on its behalf. That is a deliberate
/// choice of the two available ones — the alternative, refusing the second
/// request, would leave a caller holding a handle for a picker that never
/// opened and no way to learn it. It is also why there is one `open` here and
/// not a dictionary: the panel can only ever be driving one of them.
///
/// **`showsAlpha` leaks.** It is a property of the panel, not of a picker, and
/// the panel does not record who set it, so there is no previous value to put
/// back. A request that names `supportsAlpha` therefore changes the alpha
/// slider for every other part of the application until something changes it
/// back, and this presenter never does. A request that says nothing about
/// alpha leaves it alone, which is why the Dart side defaults it to null
/// rather than to false. The same goes for `appearance`, which is only
/// assigned when the caller named a brightness.
///
/// **Someone else can take it over without telling us.** `NSColorPanel`
/// declares `-setTarget:` and `-setAction:` and no getters at all (measured:
/// `NSColorPanel` has no `target` property in Swift, and it answers the
/// runtime `target` selector), so a presenter cannot ask whether it is still
/// the one being sent to, and there is no notification for a target change.
/// Measured: another object calling `setTarget:` neither closes the panel nor
/// hides it (`isVisible` stayed true, no `NSWindowWillCloseNotification`), so
/// a takeover is genuinely invisible from here. This is exactly the case
/// `ColorPickerEvents.onClosed` promises *not* to fire for, and the promise
/// holds: a superseded picker simply stops receiving colours.
final class NativeColorPickerPresenter: NSObject, ColorPickerApi {
  /// The picker this presenter has on the panel, if any.
  private struct OpenPicker {
    let id: Int64
    let events: ColorPickerEvents
    /// The last ARGB value sent to Dart. See `handlePanelColorChanged`.
    var lastReported: Int64
  }

  /// Which presenter instance last pointed the shared panel at itself.
  ///
  /// Static and weak because the panel is per-application while a presenter is
  /// per-engine: a host app running two Flutter engines has two of these, and
  /// the one that is giving the panel up must not clear a target the other has
  /// since installed. Weak so that a released presenter does not keep its
  /// successor from claiming ownership.
  private static weak var panelOwner: NativeColorPickerPresenter?

  private let messenger: FlutterBinaryMessenger
  private var open: OpenPicker?
  private var closeObserver: NSObjectProtocol?

  /// `registrar` is taken and not kept, which is the one asymmetry with
  /// `NativeMenuPresenter`: a menu needs `registrar.view` to pop up against,
  /// and the colour panel is a window of its own with nothing to point at. The
  /// parameter stays so that the initialiser the plugin calls is the same one
  /// every presenter here has.
  init(messenger: FlutterBinaryMessenger, registrar: FlutterPluginRegistrar) {
    self.messenger = messenger
    super.init()
    ColorPickerApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  deinit {
    if let closeObserver {
      NotificationCenter.default.removeObserver(closeObserver)
    }
    // The panel outlives this presenter -- it is the application's, and
    // nothing about an engine shutting down closes it -- so a presenter that
    // is going away has to stop the panel sending to it.
    //
    // Measured on macOS 27: it would survive anyway. A target released while
    // the panel still held it was deallocated at once (so the panel does not
    // retain it), the runtime `target` selector then answered nil, and driving
    // the panel afterwards neither crashed nor delivered anything -- AppKit is
    // holding a zeroing weak reference. That is not in the header and not a
    // contract, and classic AppKit target/action is unretained and *not*
    // zeroing, so the explicit hand-back stays.
    releasePanelIfOurs()
  }

  // MARK: - ColorPickerApi

  func present(request: NativeColorPickerRequest) throws {
    guard let id = request.id else {
      // The Dart side is the only allocator of ids and always sends one.
      // Without it there is no channel to report colours on and no way to
      // close this picker again, so there is nothing worth opening.
      return
    }
    let panel = NSColorPanel.shared

    // Supersede rather than stack. No `close()` here: the panel is about to go
    // on being used by the new picker, and closing it would make the window
    // flicker and fire the close notification the new picker is now watching.
    if let previous = open, previous.id != id {
      open = nil
      previous.events.onClosed { _ in }
    }

    panel.setTarget(self)
    panel.setAction(#selector(handlePanelColorChanged(_:)))
    Self.panelOwner = self
    if let supportsAlpha = request.supportsAlpha {
      panel.showsAlpha = supportsAlpha
    }
    if let title = request.title {
      // The panel is a window and its window title is the one place a title
      // can go -- the same lever `NativeColorWellView` already pulls for
      // `CupertinoColorWell.title`, which is why the schema carries this on
      // macOS rather than calling it iOS-only. Shared, so it stays until
      // something sets it again; a null title is left alone rather than
      // written through as an empty string, which would blank the panel for
      // whatever opens it next.
      panel.title = title
    }
    if let appearance = BrightnessCodec.appearance(request.brightness) {
      // Only when the caller named one. Assigning nil would not be a no-op: it
      // would reset a panel the whole application shares to follow the system,
      // clobbering an appearance some other part of the app had chosen.
      panel.appearance = appearance
    }

    let initial = ColorCodec.color(request.initialColor)
    // Seeded before the colour is assigned, and that order is the whole point.
    // Measured: assigning `NSColorPanel.shared.color` fires the panel's action
    // at its target, once per change, whether the panel is visible or not. The
    // seed makes that echo a repeat of a value already reported, which
    // `handlePanelColorChanged` drops -- so the colour the caller passed in
    // does not come straight back up as a user change. (Measured too: an equal
    // colour in a different `NSColor` instance fires nothing at all, and a
    // colour in a different colour space fires and lands on different
    // components -- `NSColor(calibratedRed: 1, green: 0, blue: 0, alpha: 1)`
    // read back as 0xFFFF2600, not 0xFFFF0000 -- which is why `ColorCodec`
    // builds its colours in sRGB.)
    //
    // With no initial colour the panel keeps whatever the application last
    // left in it, and the seed is that, so merely taking the panel over
    // reports nothing either.
    open = OpenPicker(
      id: id,
      events: ColorPickerEvents(binaryMessenger: messenger, messageChannelSuffix: "\(id)"),
      lastReported: Self.wireValue(initial ?? panel.color)
    )
    if let initial {
      panel.color = initial
    }

    observePanelClosing(panel)
    // Not `makeKeyAndOrderFront`: the Flutter view should keep the keyboard.
    // The panel is modeless and the user is expected to go on typing in the
    // app while it is up.
    panel.orderFront(nil)

    // `request.anchor` goes unread, as the schema says it will: the panel is a
    // free-floating window and has nothing to point at.
  }

  func dismiss(id: Int64) throws {
    guard let current = open, current.id == id else { return }
    // `close()` and not `orderOut(nil)`. Measured: `close()` sets `isVisible`
    // to false and posts `NSWindowWillCloseNotification` -- even for a panel
    // that was already hidden -- while `orderOut(nil)` hides it and posts
    // nothing. So `close()` is the one that reports itself, and the observer
    // installed below is what turns it into `onClosed`.
    NSColorPanel.shared.close()
    // Belt and braces, for the case where the notification did not reach us:
    // a caller that asked for this picker to go away must get its one
    // `onClosed` whatever the panel did.
    if let still = open, still.id == id {
      finish(still)
    }
  }

  // MARK: - The shared panel

  /// Starts watching for the panel's window closing, once.
  ///
  /// One observer for the presenter rather than one per picker: the panel is
  /// one window, and `handlePanelClosed` already ignores a close that arrives
  /// when this presenter has no picker open -- which happens, because the host
  /// application can close the shared panel at any time.
  private func observePanelClosing(_ panel: NSColorPanel) {
    guard closeObserver == nil else { return }
    closeObserver = NotificationCenter.default.addObserver(
      forName: NSWindow.willCloseNotification,
      object: panel,
      queue: nil
    ) { [weak self] _ in
      self?.handlePanelClosed()
    }
  }

  /// Hands the panel back, if this presenter is the one holding it.
  ///
  /// Checked rather than assumed: between opening a picker and closing it,
  /// another presenter may have claimed the panel, and clearing its target
  /// would silently stop its colours. There is no way to restore a *previous*
  /// target, because the panel will not say who it was.
  private func releasePanelIfOurs() {
    guard Self.panelOwner === self else { return }
    let panel = NSColorPanel.shared
    panel.setTarget(nil)
    panel.setAction(nil)
    Self.panelOwner = nil
  }

  /// Ends `picker` and tells Dart once.
  private func finish(_ picker: OpenPicker) {
    if open?.id == picker.id {
      open = nil
    }
    releasePanelIfOurs()
    picker.events.onClosed { _ in }
  }

  private func handlePanelClosed() {
    guard let current = open else { return }
    finish(current)
  }

  @objc private func handlePanelColorChanged(_ sender: Any?) {
    guard let current = open else { return }
    let value = Self.wireValue(NSColorPanel.shared.color)
    // The repeat is dropped, the intermediates are not. The panel fires its
    // action for every drag across the wheel and that is what a live preview
    // needs; what it also fires for is a programmatic assignment and a colour
    // that lands back where it started, neither of which is a change the Dart
    // side has anything to do about. This is the same guard
    // `NativeColorWellView` keeps, and for the same measured reason.
    guard value != current.lastReported else { return }
    open?.lastReported = value
    current.events.onChanged(color: value) { _ in }
  }

  /// `color` as the non-negative 32-bit ARGB the Dart side builds a `Color`
  /// from.
  ///
  /// `ColorCodec.argb` hands back the bit pattern in an `Int32`, which is
  /// negative for any colour at all opaque. Widening that straight to `Int64`
  /// would send a negative number; going through `UInt32` keeps the same 32
  /// bits inside the 0...0xFFFFFFFF range `Color(int)` expects.
  private static func wireValue(_ color: NSColor) -> Int64 {
    Int64(UInt32(bitPattern: ColorCodec.argb(color)))
  }
}
