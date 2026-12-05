// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Flutter
import UIKit

/// Opens `CupertinoColorPicker` as a real `UIColorPickerViewController`.
///
/// Not a platform view: the picker is presented over whatever is on screen, so
/// there is nothing to embed and nothing for Flutter to size. `present`
/// returns as soon as the controller is on its way up rather than when it
/// closes, because the controller reports *every* colour the user moves
/// through — `colorPickerViewController(_:didSelectColor:continuously:)` fires
/// continuously while a finger drags the spectrum — and a caller painting a
/// live preview wants those, not just the last one. They go back up the
/// `ColorPickerEvents` channel keyed by the request's id.
///
/// Unlike macOS, where the picker is the one `NSColorPanel` the whole
/// application shares, each request here gets a controller of its own, so two
/// pickers can be up at once and the one presented second sits over the first.
/// Nothing is shared and nothing leaks: `supportsAlpha` and the title are
/// properties of this controller.
///
/// One instance handles every picker in the process, keyed by the id the Dart
/// side allocates, so a caller can close a picker it can no longer see. That
/// is also why `ColorPickerApi` is set up with no `messageChannelSuffix`:
/// `present` and `dismiss` both carry the id, and only the events channel —
/// the one the native side calls on — needs to reach a single picker.
final class NativeColorPickerPresenter: NSObject, ColorPickerApi,
  UIColorPickerViewControllerDelegate
{
  /// One picker that is up.
  private final class OpenPicker {
    let controller: IdentifiedColorPicker
    let events: ColorPickerEvents
    /// The last ARGB value sent to Dart. See `report(_:for:)`.
    var lastReported: Int64
    /// Whether `onClosed` has gone out. The closure is reported from two
    /// places and must be reported once.
    var finished = false

    init(controller: IdentifiedColorPicker, events: ColorPickerEvents, lastReported: Int64) {
      self.controller = controller
      self.events = events
      self.lastReported = lastReported
    }
  }

  /// A picker that knows its own id and says when it has actually gone away.
  ///
  /// The id, because the delegate methods are handed the controller and the
  /// presenter has to get from one to the other. The disappearance, because
  /// `colorPickerViewControllerDidFinish(_:)` is documented only for the close
  /// button — "In presentations (except popovers) the color picker shows a
  /// close button. If the close button is tapped, the view controller is
  /// dismissed and `colorPickerViewControllerDidFinish:` is called" — and a
  /// sheet can also be swiped down and a popover tapped away from. Overriding
  /// `viewDidDisappear` rather than taking over the presentation
  /// controller's delegate, which is how the picker itself notices its own
  /// dismissal and is not this package's to claim.
  private final class IdentifiedColorPicker: UIColorPickerViewController {
    var id: Int64 = 0
    var onDismissed: (() -> Void)?

    override func viewDidDisappear(_ animated: Bool) {
      super.viewDidDisappear(animated)
      // Both conditions, because neither alone is the question being asked.
      // A picker that is merely covered by another sheet also disappears and
      // is still open; one that has been dismissed has no presenting
      // controller left, and is marked as being dismissed while the
      // transition runs.
      guard presentingViewController == nil || isBeingDismissed else { return }
      onDismissed?()
    }
  }

  private let messenger: FlutterBinaryMessenger
  private var open: [Int64: OpenPicker] = [:]

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
    ColorPickerApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  // MARK: - ColorPickerApi

  func present(request: NativeColorPickerRequest) throws {
    guard let id = request.id else {
      // The Dart side is the only allocator of ids and always sends one.
      // Without it there is no channel to report colours on and no way to
      // close this picker again, so there is nothing worth presenting.
      return
    }
    guard let host = Self.topViewController() else {
      // No window to present from. The picker is reported closed rather than
      // left pending, so the caller's handle reaches its one terminal event.
      ColorPickerEvents(binaryMessenger: messenger, messageChannelSuffix: "\(id)")
        .onClosed { _ in }
      return
    }

    let controller = IdentifiedColorPicker()
    controller.id = id
    controller.delegate = self
    controller.title = request.title
    controller.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(request.brightness)
    if let supportsAlpha = request.supportsAlpha {
      // Only when the caller named it. `UIColorPickerViewController` has its
      // own default and a picker that says nothing about alpha should get
      // whatever UIKit does, not a value this package invented.
      controller.supportsAlpha = supportsAlpha
    }
    // Set before presenting, so the first colour the user moves to is a change
    // from what they were shown rather than from UIKit's own starting colour.
    if let initial = ColorCodec.color(request.initialColor) {
      controller.selectedColor = initial
    }

    let picker = OpenPicker(
      controller: controller,
      events: ColorPickerEvents(binaryMessenger: messenger, messageChannelSuffix: "\(id)"),
      // Seeded with what the picker opens on, so that an echo of the
      // assignment above -- `selectedColor` "is updated when the user changes
      // the selection" and UIKit is free to report the assignment as a
      // selection -- is a repeat and is dropped. The colour the caller passed
      // in is never reported back as a user change.
      lastReported: Self.wireValue(controller.selectedColor)
    )
    controller.onDismissed = { [weak self] in
      self?.finish(id)
    }

    if let popover = controller.popoverPresentationController {
      // iPad, where UIKit presents the picker as a popover and raises rather
      // than guessing when it has nothing to point at. The anchor is in
      // logical pixels from the top-left of the Flutter view, which is the
      // host's own coordinate space; with no anchor the popover comes from the
      // bottom centre, where a phone's sheet comes from anyway.
      popover.sourceView = host.view
      if let anchor = request.anchor {
        popover.sourceRect = CGRect(
          x: CGFloat(anchor.x ?? 0),
          y: CGFloat(anchor.y ?? 0),
          width: CGFloat(anchor.width ?? 0),
          height: CGFloat(anchor.height ?? 0)
        )
      } else {
        popover.sourceRect = CGRect(
          x: host.view.bounds.midX,
          y: host.view.bounds.maxY,
          width: 0,
          height: 0
        )
        popover.permittedArrowDirections = []
      }
    }

    open[id] = picker
    host.present(controller, animated: true) { [weak self, weak controller] in
      // Presentation can fail silently -- something else already going up, or
      // the host being torn down -- and then no delegate method will ever
      // fire. If the controller is not on screen once the animation is over,
      // the picker is reported closed now rather than never.
      if controller?.presentingViewController == nil {
        self?.finish(id)
      }
    }
  }

  func dismiss(id: Int64) throws {
    guard let picker = open[id] else { return }
    guard picker.controller.presentingViewController != nil else {
      // Never presented, or already gone without the dismissal being noticed.
      finish(id)
      return
    }
    // `viewDidDisappear` reports the closure once the dismissal completes, so
    // nothing is reported from here.
    picker.controller.dismiss(animated: true)
  }

  // MARK: - UIColorPickerViewControllerDelegate

  // `didSelect`, not `didSelectColor`: the selector is
  // `-colorPickerViewController:didSelectColor:continuously:` but Swift drops
  // the type name from the first argument label, and the spelling the header
  // uses is a hard error here rather than a missed override.
  func colorPickerViewController(
    _ viewController: UIColorPickerViewController,
    didSelect color: UIColor,
    continuously: Bool
  ) {
    guard let id = (viewController as? IdentifiedColorPicker)?.id else { return }
    // `continuously` is deliberately not forwarded. It says whether this
    // colour arrived mid-drag, which matters to a caller keeping an undo
    // stack and has nowhere to go in a `ValueChanged<Color>`; the schema
    // carries a colour and nothing else. Every update is sent, continuous or
    // not, which is what makes a live preview possible and what the macOS
    // panel does anyway.
    report(color, for: id)
  }

  func colorPickerViewControllerDidFinish(_ viewController: UIColorPickerViewController) {
    guard let id = (viewController as? IdentifiedColorPicker)?.id else { return }
    finish(id)
  }

  // MARK: - Events

  private func report(_ color: UIColor, for id: Int64) {
    guard let picker = open[id], !picker.finished else { return }
    let value = Self.wireValue(color)
    // The repeat is dropped, the intermediates are not: a drag that lands back
    // on the colour already reported, and an echo of a programmatic
    // `selectedColor`, are not changes the Dart side has anything to do about.
    // This is the guard `NativeColorWellView` keeps, for the same reason.
    guard value != picker.lastReported else { return }
    picker.lastReported = value
    picker.events.onChanged(color: value) { _ in }
  }

  /// Ends the picker under `id` and reports `onClosed` once.
  private func finish(_ id: Int64) {
    guard let picker = open[id], !picker.finished else { return }
    picker.finished = true
    // Dropped from `open` here and not before: `report(_:for:)` reads this
    // table, and a colour that crosses with the dismissal should be dropped by
    // the `finished` flag rather than silently matched against a missing
    // entry.
    open.removeValue(forKey: id)
    picker.controller.delegate = nil
    picker.controller.onDismissed = nil
    picker.events.onClosed { _ in }
  }

  /// `color` as the non-negative 32-bit ARGB the Dart side builds a `Color`
  /// from.
  ///
  /// `ColorCodec.argb` hands back the bit pattern in an `Int32`, which is
  /// negative for any colour at all opaque. Widening that straight to `Int64`
  /// would send a negative number; going through `UInt32` keeps the same 32
  /// bits inside the 0...0xFFFFFFFF range `Color(int)` expects.
  private static func wireValue(_ color: UIColor) -> Int64 {
    Int64(UInt32(bitPattern: ColorCodec.argb(color)))
  }

  // MARK: - Lookup

  /// The view controller a picker should be presented from.
  ///
  /// Walks down from the key window's root through anything already presented,
  /// because presenting on a controller that is itself covered does nothing.
  /// The same walk `NativeAlertPresenter` makes, and for the same reason.
  private static func topViewController() -> UIViewController? {
    let scene =
      UIApplication.shared.connectedScenes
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
