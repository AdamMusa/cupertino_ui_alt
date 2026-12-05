// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Draws an SF Symbol in an `NSImageView`, backing `CupertinoIcon`.
///
/// The AppKit twin of `NativeIconView` on iOS, including the
/// `onSymbolUnavailable` report: `NSImage(systemSymbolName:accessibilityDescription:)`
/// returns nil for a symbol this macOS does not have, and Dart answers by
/// drawing the bundled font glyph instead.
final class NativeIconView: TypedNativeControlPlatformView<IconProperties>, IconApi {
  private let imageView = NSImageView()

  /// Reports an unavailable symbol to the Dart widget that owns this view.
  private lazy var events = IconEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    imageView.imageScaling = .scaleProportionallyUpOrDown
    imageView.contentTintColor = .labelColor
    container.install(imageView, fillsContainer: true)
  }

  override func register() {
    IconApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    IconApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: IconProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: IconProperties) {
    // Only when the Dart side named a colour: without one the tint stays the
    // label colour `build()` set, which is what an Icon with no colour of its
    // own would have been painted in.
    if let color = ColorCodec.color(properties.color) {
      imageView.contentTintColor = color
    }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      imageView.userInterfaceLayoutDirection = direction
    }
    updateImage(properties)
  }

  private func updateImage(_ properties: IconProperties) {
    guard let symbol = properties.symbol else {
      imageView.image = nil
      return
    }
    guard let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) else {
      imageView.image = nil
      events.onSymbolUnavailable(symbol: symbol) { _ in }
      return
    }
    let configuration = NSImage.SymbolConfiguration(
      pointSize: properties.pointSize ?? 24.0,
      weight: SymbolCodec.weight(properties.weight),
      scale: SymbolCodec.scale(properties.scale)
    )
    imageView.image = image.withSymbolConfiguration(configuration)
    imageView.image?.isTemplate = true
  }
}
