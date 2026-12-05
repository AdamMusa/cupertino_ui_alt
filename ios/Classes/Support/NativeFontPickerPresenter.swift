// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Flutter
import UIKit

/// Presents the system font picker for `CupertinoFontPicker`.
///
/// Not a platform view: a `UIFontPickerViewController` is presented by the
/// application over whatever is on screen, so there is nothing to embed and
/// nothing for Flutter to size.
///
/// ## iOS reports once; the Mac reports continuously
///
/// This is the half of `FontPickerEvents` that behaves like an alert.
/// `UIFontPickerViewController` is **modal**: the user browses the families,
/// taps one face, and the controller tells its delegate about that one
/// selection. So `onChanged` is sent exactly once here -- immediately before
/// `onClosed`, and not at all if the user cancels -- where
/// `NativeFontPickerPresenter` on macOS sends it over and over for as long as
/// the panel is up. The Dart side documents the difference on the entry point,
/// because a caller who assumes either shape writes the wrong code for the
/// other platform.
///
/// ## No size
///
/// `UIFontPickerViewController` picks a family and a face. It has no size
/// control, and `UIFontDescriptor`s it hands back carry no point size. The
/// reported selection therefore carries back the size the *request* named, and
/// null when the request named none; the Dart side says so on
/// `CupertinoFontSelection.size`. Inventing a size here would be this package
/// making up a number the user never chose.
///
/// `FontPickerApi` is set up with no `messageChannelSuffix`: a picker is
/// presented rather than embedded, so there is no platform view id to key a
/// channel by. One instance handles every picker in the process, keyed by the
/// id the Dart side allocates, and the per-request `FontPickerEvents` channel
/// carries that id as its own suffix.
final class NativeFontPickerPresenter: NSObject, FontPickerApi,
  UIFontPickerViewControllerDelegate, UIAdaptivePresentationControllerDelegate
{
  /// One presented picker.
  private final class Open {
    let events: FontPickerEvents
    let controller: UIFontPickerViewController

    /// The size to report back, since the picker itself has none. Null when
    /// the request named none.
    let size: Double?

    init(events: FontPickerEvents, controller: UIFontPickerViewController, size: Double?) {
      self.events = events
      self.controller = controller
      self.size = size
    }
  }

  private let messenger: FlutterBinaryMessenger

  /// Keyed by request id, which is also what retains the controller: nothing
  /// else holds it once `present` has returned, and a controller that
  /// deallocates mid-presentation takes its own picker down with it.
  private var presented: [Int64: Open] = [:]

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
    FontPickerApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  // MARK: - FontPickerApi

  func present(request: NativeFontPickerRequest) throws {
    guard let id = request.id else {
      // The Dart side is the only one that allocates ids and always sends one.
      // Without it there is no channel to report on and no way to close this
      // picker again, so there is nothing worth presenting.
      return
    }
    let events = FontPickerEvents(binaryMessenger: messenger, messageChannelSuffix: "\(id)")
    guard let host = Self.topViewController() else {
      // No window to present from. The Dart side is holding a handle that
      // would otherwise wait forever, so it is told the picker closed -- which
      // is what the user sees: nothing.
      events.onClosed { _ in }
      return
    }

    // A class, not a struct, so `let` and still mutable.
    let configuration = UIFontPickerViewController.Configuration()
    // The faces, not just the families. Without this the picker offers
    // "Helvetica Neue" and nothing under it, and `NativeFontSelection`'s
    // PostScript name -- the only field that identifies a face exactly -- would
    // never be anything but the family's default member.
    configuration.includeFaces = true
    let controller = UIFontPickerViewController(configuration: configuration)
    controller.delegate = self
    controller.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(request.brightness)
    if let descriptor = Self.descriptor(from: request.initialFont) {
      controller.selectedFontDescriptor = descriptor
    }

    if host.traitCollection.userInterfaceIdiom == .pad, let anchor = request.anchor,
      let view = host.view
    {
      // iPad only, and only with an anchor. A font picker is a list, and on a
      // Mac-sized screen a list belongs in a popover beside the thing it is
      // changing rather than as a sheet over the whole window. With no anchor
      // the default presentation is kept: UIKit does not require a source for
      // a `.automatic` sheet, and guessing one would point the popover at a
      // corner.
      controller.modalPresentationStyle = .popover
      controller.popoverPresentationController?.sourceView = view
      controller.popoverPresentationController?.sourceRect = CGRect(
        x: CGFloat(anchor.x ?? 0),
        y: CGFloat(anchor.y ?? 0),
        width: CGFloat(anchor.width ?? 0),
        height: CGFloat(anchor.height ?? 0)
      )
    }
    presented[id] = Open(events: events, controller: controller, size: request.initialFont?.size)
    host.present(controller, animated: true) { [weak self, weak controller] in
      // Presentation can fail silently -- another modal already going up, or
      // the host being torn down -- and then no delegate method will ever
      // fire. If the picker is not on screen once the animation is over, the
      // Dart side is told now rather than waiting forever.
      if controller?.presentingViewController == nil {
        self?.close(id: id, reporting: true)
      }
    }
    // After `present`, not before. The presentation controller is created as
    // part of presenting, and reading `presentationController` on a controller
    // that has not been presented yet is not documented to return the one that
    // will end up carrying the presentation. This catches the dismissals the
    // picker's own delegate does not report: a sheet swiped down, or a tap
    // outside the iPad popover.
    controller.presentationController?.delegate = self
  }

  func dismiss(id: Int64) throws {
    guard let entry = presented[id] else { return }
    guard entry.controller.presentingViewController != nil else {
      close(id: id, reporting: true)
      return
    }
    entry.controller.dismiss(animated: true) { [weak self] in
      self?.close(id: id, reporting: true)
    }
  }

  // MARK: - UIFontPickerViewControllerDelegate

  func fontPickerViewControllerDidPickFont(_ viewController: UIFontPickerViewController) {
    guard let id = identifier(of: viewController), let entry = presented[id] else { return }
    if let descriptor = viewController.selectedFontDescriptor {
      entry.events.onChanged(font: Self.selection(from: descriptor, size: entry.size)) { _ in }
    }
    finish(id: id)
  }

  func fontPickerViewControllerDidCancel(_ viewController: UIFontPickerViewController) {
    guard let id = identifier(of: viewController) else { return }
    finish(id: id)
  }

  // MARK: - UIAdaptivePresentationControllerDelegate

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    guard
      let controller = presentationController.presentedViewController
        as? UIFontPickerViewController,
      let id = identifier(of: controller)
    else { return }
    // Only user-initiated dismissals arrive here; UIKit does not call this for
    // a programmatic `dismiss(animated:)`, so this cannot double-report.
    close(id: id, reporting: true)
  }

  // MARK: - Closing

  /// Takes the picker down after it has reported, then reports the close.
  private func finish(id: Int64) {
    guard let entry = presented[id] else { return }
    guard entry.controller.presentingViewController != nil else {
      // Already gone -- UIKit may have dismissed it as part of delivering the
      // selection. Nothing left to animate.
      close(id: id, reporting: true)
      return
    }
    entry.controller.dismiss(animated: true) { [weak self] in
      self?.close(id: id, reporting: true)
    }
  }

  private func close(id: Int64, reporting: Bool) {
    guard let entry = presented.removeValue(forKey: id) else { return }
    if reporting {
      entry.events.onClosed { _ in }
    }
  }

  private func identifier(of controller: UIFontPickerViewController) -> Int64? {
    return presented.first { $0.value.controller === controller }?.key
  }

  // MARK: - The conversion, both ways

  /// A descriptor for the selection the Dart side named, or nil if it named
  /// nothing usable.
  ///
  /// The PostScript name is tried first because it identifies a face exactly;
  /// `UIFont(name:size:)` returns nil for a name no installed font has, so the
  /// family fallback only runs when the face is genuinely absent. That
  /// fallback loses the face: a family plus bold and italic reaches the
  /// family's bold or italic member and nothing narrower. Measured through
  /// Core Text, which is what both `UIFontDescriptor` and `NSFontDescriptor`
  /// are: matching family "Helvetica Neue" with the bold symbolic trait
  /// resolves `HelveticaNeue-Bold`, never `HelveticaNeue-CondensedBlack`.
  private static func descriptor(from selection: NativeFontSelection?) -> UIFontDescriptor? {
    guard let selection else { return nil }
    let size = CGFloat(selection.size ?? Double(UIFont.labelFontSize))
    if let name = selection.postScriptName, let exact = UIFont(name: name, size: size) {
      return exact.fontDescriptor
    }
    guard let family = selection.familyName else { return nil }
    var traits: UIFontDescriptor.SymbolicTraits = []
    if selection.bold == true { traits.insert(.traitBold) }
    if selection.italic == true { traits.insert(.traitItalic) }
    let descriptor = UIFontDescriptor(fontAttributes: [.family: family])
    if traits.isEmpty {
      return descriptor
    }
    return descriptor.withSymbolicTraits(traits) ?? descriptor
  }

  /// The selection to report for the descriptor the picker came back with.
  ///
  /// Resolved through a real `UIFont` rather than read off the descriptor's
  /// attribute dictionary. The picker's descriptor carries the face's
  /// PostScript name and nothing else -- no family, no traits -- and
  /// instantiating it is what fills those in. Measured through Core Text, with
  /// a descriptor carrying only `kCTFontNameAttribute`:
  /// "HelveticaNeue-CondensedBlack" resolves to family "Helvetica Neue" with
  /// the bold and condensed symbolic traits set, and "Georgia-BoldItalic" to
  /// family "Georgia" with bold and italic set.
  ///
  /// What is dropped: the condensed, expanded, monospace and design bits of
  /// `UIFontDescriptor.SymbolicTraits`, and the nine-step weight, because none
  /// has a `TextStyle` field to land in. `postScriptName` is what names the
  /// face exactly, and the Dart side says so.
  private static func selection(
    from descriptor: UIFontDescriptor,
    size: Double?
  ) -> NativeFontSelection {
    // A concrete size, not 0: the picker's descriptor has no size of its own,
    // and `UIFont(descriptor:size:)` with 0 would resolve a zero-point font
    // whose traits are no longer worth reading.
    let points = CGFloat(size ?? Double(UIFont.labelFontSize))
    let font = UIFont(descriptor: descriptor, size: points)
    let traits = font.fontDescriptor.symbolicTraits
    return NativeFontSelection(
      familyName: font.familyName,
      postScriptName: font.fontName,
      // The request's size, echoed, or null. See the class documentation.
      size: size,
      bold: traits.contains(.traitBold),
      italic: traits.contains(.traitItalic)
    )
  }

  // MARK: - Lookup

  /// The view controller a picker should be presented from.
  ///
  /// Walks down from the key window's root through anything already presented,
  /// because presenting on a controller that is itself covered does nothing.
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
