// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// The object a `UIPasteControl` is pointed at, and the whole reason this file
/// has a second class in it.
///
/// `UIPasteControl.target` is typed `id<UIPasteConfigurationSupporting>`, and
/// any `NSObject` can adopt that protocol -- but adopting it is not enough to
/// be pasted into. Measured on an iPhone 17 Pro simulator running iOS 26, in a
/// plain UIKit app with no Flutter in it, four controls side by side differing
/// only in what their `target` was, each tapped once:
///
/// | target                                        | `paste` ran |
/// | --------------------------------------------- | ----------- |
/// | the `UIViewController`                        | yes         |
/// | an `NSObject` adopting the protocol            | **no**      |
/// | a bare `UIResponder`, in no chain, in no view | yes         |
/// | the `UIView` holding the control              | yes         |
///
/// So the requirement is to *be a `UIResponder`*; being in the responder chain
/// or in the view hierarchy has nothing to do with it, since the loose
/// responder was in neither and was pasted into anyway. All four controls
/// reported `isEnabled == true`, which is what made this hard to see: UIKit
/// reads `pasteConfiguration` off a non-responder target perfectly well and
/// enables the control on the strength of it, then declines to deliver (#47).
///
/// A platform view is an `NSObject` -- `FlutterPlatformView` is a protocol, not
/// a view -- so the plugin cannot be its own paste target, and this exists to
/// be one. It is deliberately loose: it goes in no hierarchy and answers to no
/// chain, because the table above says it does not need to.
@available(iOS 16.0, *)
final class NativePasteResponder: UIResponder {
  /// Called with the providers a paste carried, on the main queue.
  var onPaste: (([NSItemProvider]) -> Void)?

  override func paste(itemProviders: [NSItemProvider]) {
    onPaste?(itemProviders)
  }
}

/// Backs `CupertinoPasteButton` with a real `UIPasteControl`.
///
/// This control is not an appearance: it is a permission. Reading
/// `UIPasteboard.general` puts the system's "Allow Paste?" banner in front of
/// the user, every time, and nothing an app draws can waive that. A tap on a
/// `UIPasteControl` *is* the consent, so the pasteboard arrives here with no
/// banner at all -- which is why this is the one control in this package whose
/// fallback differs from it in behaviour rather than only in looks.
///
/// `UIPasteControl` is iOS 16. The whole class is gated rather than the
/// property applications inside it, because there is no older control to
/// degrade to -- the Dart side asks `CupertinoNativeBackend.supportedControls`
/// first, which filters this control out below 16, and the widget falls back to
/// an ordinary button there.
///
/// ## Why the control is replaced rather than reconfigured
///
/// `UIPasteControl.configuration` is `readonly` and the class has no setter and
/// no `setConfiguration:`: `init(configuration:)` is the only way a
/// `UIPasteControlConfiguration` ever reaches a control. So the five fields
/// that live on that configuration cannot be pushed to a live control, and a
/// push that moves one builds another control instead. `Appearance` is what
/// keeps that to the pushes that actually moved one -- a control torn down and
/// rebuilt on every push would be a control rebuilt on every frame of whatever
/// animation its parent happens to be running.
@available(iOS 16.0, *)
final class NativePasteControlView: TypedNativeControlPlatformView<PasteControlProperties>,
  PasteControlApi
{
  /// The control, once a push has said what to build it from.
  ///
  /// Nil until the creation parameters arrive, which is one frame before the
  /// view is first composited: there is nothing to build a configuration from
  /// in `build()`, and a control built from an empty configuration would only
  /// be thrown away by the push that immediately follows.
  private var control: UIPasteControl?

  /// What the live control was built from, or nil if there is no control yet.
  private var appearance: Appearance?

  /// The object the control pastes into. See [NativePasteResponder].
  ///
  /// Held strongly, and held here: `UIPasteControl.target` is weak, so nothing
  /// else keeps this alive and a paste target that fell out from under the
  /// control would look exactly like the bug this replaced.
  private let pasteTarget = NativePasteResponder()

  /// Sends this control's events to the Dart widget that owns it.
  private lazy var events = PasteControlEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The subset of a push that lands on `UIPasteControlConfiguration`.
  ///
  /// Exactly the fields that cannot be written to a live control, and so
  /// exactly the fields whose movement means a new one. `theme`,
  /// `textDirection` and `enabled` are deliberately absent: they are
  /// `overrideUserInterfaceStyle`, `semanticContentAttribute` and
  /// `UIControl.isEnabled`, all writable on the control that is already there.
  private struct Appearance: Equatable {
    var displayMode: NativePasteControlDisplayMode?
    var symbolLeading: Bool?
    var cornerRadius: Double?
    var foregroundColor: Int64?
    var backgroundColor: Int64?

    init(_ properties: PasteControlProperties) {
      displayMode = properties.displayMode
      symbolLeading = properties.symbolLeading
      cornerRadius = properties.cornerRadius
      foregroundColor = properties.foregroundColor
      backgroundColor = properties.backgroundColor
    }
  }

  override func build() {
    // The control reads this off its target to decide whether the pasteboard
    // holds anything it can offer, so it has to be in place before the first
    // control is built. `forAccepting:` takes the type identifiers `NSString`
    // itself declares it can be read from, so what the control accepts and
    // what `handlePaste` below can actually load are the same set by
    // construction rather than by a hand-written list of identifiers.
    pasteTarget.pasteConfiguration = UIPasteConfiguration(forAccepting: NSString.self)
    // Weak, because the target is owned by this object and outlives nothing.
    pasteTarget.onPaste = { [weak self] itemProviders in
      self?.handlePaste(itemProviders)
    }
  }

  override func register() {
    PasteControlApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    PasteControlApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: PasteControlProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: PasteControlProperties) {
    let next = Appearance(properties)
    if appearance != next {
      appearance = next
      install(next)
    }
    // UIKit disables the control itself whenever the pasteboard holds nothing
    // the paste configuration accepts, and goes on doing so after this: the
    // Dart side's `enabled` can only take the control out of service, never
    // force it into one it has nothing to paste from.
    control?.isEnabled = properties.enabled ?? true
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    // The direction goes on the control and not just the container because
    // `imagePlacement` is an `NSDirectionalRectEdge`: leading and trailing are
    // resolved against the control's own layout direction, so a right-to-left
    // paste button with a leading symbol draws it on the right.
    control?.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  // MARK: - Building the control

  /// Builds a control from `appearance` and puts it where the old one was.
  ///
  /// `NativeControlContainerView.install` takes the previous control out of the
  /// hierarchy, so the replacement is the whole of the swap.
  private func install(_ appearance: Appearance) {
    let configuration = UIPasteControl.Configuration()
    // Each field is set only when the Dart widget had a value for it, so a
    // field the widget says nothing about keeps whatever a fresh
    // `UIPasteControlConfiguration` starts at rather than this package's guess
    // at it.
    if let displayMode = appearance.displayMode {
      configuration.displayMode = Self.displayMode(displayMode)
    }
    if let symbolLeading = appearance.symbolLeading {
      configuration.imagePlacement = symbolLeading ? .leading : .trailing
    }
    if let cornerRadius = appearance.cornerRadius {
      // `cornerRadius` is read only under `.fixed`: every other
      // `UIButtonConfigurationCornerStyle` either substitutes a system radius
      // or scales this one with Dynamic Type, so a radius asked for in points
      // would not be the radius drawn. The style is left alone when no radius
      // was given, which is how an unstyled paste button keeps UIKit's own
      // Dynamic-Type-aware corners.
      configuration.cornerStyle = .fixed
      configuration.cornerRadius = cornerRadius
    }
    // Nil here is UIKit's documented "cede full control to the configuration
    // to select a color appropriate to the style", which is what a widget that
    // named no colour wants.
    configuration.baseForegroundColor = ColorCodec.color(appearance.foregroundColor)
    configuration.baseBackgroundColor = ColorCodec.color(appearance.backgroundColor)

    let control = UIPasteControl(configuration: configuration)
    // `UIPasteControl.target` is weak, and this object owns the responder it
    // points at rather than the other way round, so there is no cycle here.
    control.target = pasteTarget
    self.control = control
    // At its intrinsic size, centred: a paste button's metrics are the
    // system's, and the box Flutter gave the platform view came from the
    // fallback button, which is not the same shape. Stretching the control to
    // that box would leave its corner radius and its glyph the wrong size.
    container.install(control)
  }

  private static func displayMode(
    _ value: NativePasteControlDisplayMode
  ) -> UIPasteControl.DisplayMode {
    switch value {
    case .iconAndLabel: return .iconAndLabel
    case .iconOnly: return .iconOnly
    case .labelOnly: return .labelOnly
    case .arrowAndLabel: return .arrowAndLabel
    }
  }

  // MARK: - Pasting

  /// Reads the strings out of a paste and reports them to Dart.
  private func handlePaste(_ itemProviders: [NSItemProvider]) {
    // The slot per provider, rather than appending as each resolves, so the
    // strings reach Dart in the pasteboard's own order no matter which
    // provider finishes first.
    var text: [String?] = Array(repeating: nil, count: itemProviders.count)
    let group = DispatchGroup()
    for (index, provider) in itemProviders.enumerated() {
      // A provider carrying no text is skipped rather than reported as an
      // empty string: `PasteControlEvents.onPasted` reports the text a paste
      // carried, and an image carried none.
      guard provider.canLoadObject(ofClass: String.self) else { continue }
      group.enter()
      _ = provider.loadObject(ofClass: String.self) { value, _ in
        // `loadObject` calls back on a queue of its own choosing and several
        // providers resolve at once, so the array is written on the main queue
        // only -- which is also the queue the notify below lands on, so every
        // write has happened by the time it runs.
        DispatchQueue.main.async {
          text[index] = value
          group.leave()
        }
      }
    }
    // Fires immediately when the paste carried nothing textual, with an empty
    // list: a report means a paste happened, which is what the Dart side
    // promises its callers.
    group.notify(queue: .main) { [weak self] in
      self?.events.onPasted(text: text.compactMap { $0 }) { _ in }
    }
  }
}
