// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoColorWell` with a real `UIColorWell`.
///
/// The well is all this view embeds. Tapping it presents
/// `UIColorPickerViewController`, which UIKit owns, presents from its own
/// window and dismisses itself; nothing here draws any part of it. That is also
/// why the picker is reachable at all from inside a platform view -- there is no
/// view controller of this package's in the hierarchy to present from.
///
/// `UIColorWell` is iOS 14 and every property used here arrived with it, so the
/// class needs no availability gate under this plugin's iOS 15 floor.
final class NativeColorWellView: TypedNativeControlPlatformView<ColorWellProperties>,
  ColorWellApi
{
  private let well = UIColorWell()

  /// The last colour reported to Dart, as the ARGB value that went over the
  /// wire. See `report(_:)`.
  private var lastReported: Int64?

  /// Sends this well's events to the Dart widget that owns it.
  private lazy var events = ColorWellEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    well.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
    // UIColorWell is a fixed-size circular control: it does not stretch, so it
    // is centred at its intrinsic size inside the box Flutter gave the platform
    // view rather than filling it.
    container.install(well)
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
    // this well just reported, and the picker is usually still open on top of
    // it. Assigning `selectedColor` moves the picker's own wheel and sliders,
    // so re-applying a colour the well already has would drag the UI out from
    // under the finger that chose it.
    if let color = ColorCodec.color(properties.color), !matchesSelection(color) {
      well.selectedColor = color
    }
    if let supportsAlpha = properties.supportsAlpha {
      well.supportsAlpha = supportsAlpha
    }
    well.title = properties.title
    if let enabled = properties.enabled {
      well.isEnabled = enabled
    }
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    well.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  /// Whether the well already shows `color`.
  ///
  /// Compared as ARGB rather than by `UIColor` equality, which is false for two
  /// equal colours that arrived in different colour spaces -- and the colour
  /// the picker produces is rarely in the same space as the one encoded from a
  /// Flutter `Color`.
  private func matchesSelection(_ color: UIColor) -> Bool {
    guard let selected = well.selectedColor else { return false }
    return ColorCodec.argb(selected) == ColorCodec.argb(color)
  }

  // MARK: - Events

  @objc private func handleValueChanged() {
    guard let selected = well.selectedColor else { return }
    report(selected)
  }

  private func report(_ color: UIColor) {
    let value = Self.wireValue(color)
    // UIControlEventValueChanged fires on every step the user takes through the
    // picker, and all of them are sent: a colour well exists so that something
    // previews the colour as it is chosen, and coalescing to the dismissal
    // would make the control useless for that. What is dropped is the repeat --
    // a picker re-presented on an unchanged colour, or a drag that lands back
    // where it started -- which is not a change the Dart side has anything to
    // do about.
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
  private static func wireValue(_ color: UIColor) -> Int64 {
    Int64(UInt32(bitPattern: ColorCodec.argb(color)))
  }
}
