// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// An `NSColorWell` that says when it takes the shared colour panel over, and
/// gives it up when it leaves the screen.
///
/// `NSColorPanel` is one window for the whole application. Which well it edits
/// is decided by `activate(_:)`, so that is the moment -- and the only moment --
/// at which it is safe for this well to set anything on it.
///
/// Not by target and action, though: measured on macOS 26, a well's
/// `activate(true)` leaves the panel's target exactly where it was, and a
/// separately installed target goes on receiving every colour the well is
/// being used to pick. The two mechanisms do not contend, so this well taking
/// the panel over does not take it away from anything else that asked the
/// panel to report to it. The counterpart
/// matters just as much: a well that is still active when its platform view
/// goes away would leave the panel editing a well the user cannot see, and the
/// panel's reference to it would keep the whole view alive.
private final class NativePanelOwningColorWell: NSColorWell {
  /// Called after this well has become the well the shared panel edits.
  var onActivate: (() -> Void)?

  override func activate(_ exclusive: Bool) {
    super.activate(exclusive)
    onActivate?()
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if window == nil {
      deactivate()
    }
  }
}

/// Backs `CupertinoColorWell` with a real `NSColorWell`.
///
/// The well is all this view embeds. Clicking it brings up the shared
/// `NSColorPanel`, which AppKit owns and which this package never draws.
///
/// `NSColorWell` itself predates every version this plugin supports, and the
/// default well -- the one that both accepts dropped colours and opens the
/// panel -- is `colorWellStyle`'s own default, so the class needs no
/// availability gate under the macOS 11 floor. The styles are another matter:
/// `colorWellWithStyle:`, `colorWellStyle`, and the minimal and expanded
/// presentations are all macOS 13, and none of them is used here. Two
/// properties below *are* gated, and each says why.
final class NativeColorWellView: TypedNativeControlPlatformView<ColorWellProperties>,
  ColorWellApi
{
  private let well = NativePanelOwningColorWell()

  /// The last colour reported to Dart, as the ARGB value that went over the
  /// wire. See `report(_:)`.
  private var lastReported: Int64?

  /// The panel settings this well applies when it takes the panel over, held
  /// because the push that carries them arrives long before the click does.
  private var pickerTitle: String?
  private var supportsAlpha: Bool?

  /// Sends this well's events to the Dart widget that owns it.
  private lazy var events = ColorWellEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    well.target = self
    well.action = #selector(handleColorChanged)
    well.onActivate = { [weak self] in
      self?.configurePanel()
    }
    // Unlike UIColorWell, a default NSColorWell takes whatever size it is
    // given, so it fills the box Flutter gave the platform view.
    container.install(well, fillsContainer: true)
  }

  override func register() {
    ColorWellApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    ColorWellApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: ColorWellProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: ColorWellProperties) {
    // Guarded, unlike the rest of this: the Dart side echoes back the colour
    // this well just reported, and the panel is usually still open on top of
    // it. Assigning `color` on an active well pushes that colour into the
    // panel, which moves its wheel and sliders -- so re-applying a colour the
    // well already has would drag the UI out from under the hand that chose it.
    if let color = ColorCodec.color(properties.color), !matchesSelection(color) {
      well.color = color
    }
    pickerTitle = properties.title
    supportsAlpha = properties.supportsAlpha
    if let supportsAlpha = properties.supportsAlpha, #available(macOS 14.0, *) {
      // NSColorWell.supportsAlpha is macOS 14, and from 14 on it is the well
      // that hides the panel's alpha slider. Below that the well has no such
      // property at all and the panel's own `showsAlpha` is the only place the
      // setting lives, which is why configurePanel() still handles it there.
      well.supportsAlpha = supportsAlpha
    }
    let enabled = properties.enabled ?? true
    well.isEnabled = enabled
    if !enabled {
      // A disabled control must not keep producing values. An active well goes
      // on receiving the panel's colours whether or not it is enabled, so the
      // panel has to be let go of explicitly.
      well.deactivate()
    }
    if well.isActive {
      // A push that changed the title or the alpha slider while the panel is
      // already up should be visible now rather than at the next activation.
      configurePanel()
    }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      well.userInterfaceLayoutDirection = direction
    }
  }

  /// Whether the well already shows `color`.
  ///
  /// Compared as ARGB rather than by `NSColor` equality, which is false for two
  /// equal colours that arrived in different colour spaces -- and the colour
  /// the panel produces is rarely in the same space as the one encoded from a
  /// Flutter `Color`.
  private func matchesSelection(_ color: NSColor) -> Bool {
    ColorCodec.argb(well.color) == ColorCodec.argb(color)
  }

  // MARK: - The shared panel

  /// Applies to `NSColorPanel` the two settings that have no home on the well.
  ///
  /// Only ever called while this well is the panel's target, because the panel
  /// is shared: doing this on every property push would retitle a panel some
  /// other well -- or some other part of the host app -- had open.
  private func configurePanel() {
    let panel = NSColorPanel.shared
    // NSColorWell has no title of its own. The panel is a window, and its
    // window title is the one place the string UIColorWell.title names can go.
    if let pickerTitle {
      panel.title = pickerTitle
    }
    if let supportsAlpha, !Self.wellOwnsAlphaSlider {
      panel.showsAlpha = supportsAlpha
    }
  }

  /// Whether the running macOS lets the well itself control the alpha slider.
  private static var wellOwnsAlphaSlider: Bool {
    if #available(macOS 14.0, *) {
      return true
    }
    return false
  }

  // MARK: - Events

  @objc private func handleColorChanged() {
    report(well.color)
  }

  private func report(_ color: NSColor) {
    let value = Self.wireValue(color)
    // An active NSColorWell reports continuously: every drag across the panel's
    // wheel arrives here, not just the one the user settles on. All of them are
    // sent. A colour well exists so that something previews the colour as it is
    // chosen, the panel has no "done" to coalesce to -- it stays open until the
    // user closes it -- and UIColorWell's picker reports continuously too, so
    // holding intermediates back would make the same gesture feel different on
    // a Mac. What is dropped instead is the repeat: the panel fires its action
    // for a drag that lands back where it started, and again when it is merely
    // ordered front, neither of which is a change the Dart side has anything to
    // do about. This also means a programmatic `color` assignment that AppKit
    // chose to echo as an action cannot bounce back up as a user change.
    guard value != lastReported else { return }
    lastReported = value
    events.onColorChanged(color: value) { _ in }
  }

  /// `color` as the non-negative 32-bit ARGB the Dart side decodes.
  ///
  /// `ColorCodec.argb` returns the bit pattern as an `Int32`, which is negative
  /// for any colour at all opaque. Widening that directly would send a negative
  /// `Int64`; routing it through `UInt32` keeps the same 32 bits and leaves the
  /// value in the 0...0xFFFFFFFF range a Flutter `Color` is built from.
  private static func wireValue(_ color: NSColor) -> Int64 {
    Int64(UInt32(bitPattern: ColorCodec.argb(color)))
  }
}
