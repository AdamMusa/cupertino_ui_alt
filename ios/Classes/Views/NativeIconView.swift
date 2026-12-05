// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Draws an SF Symbol in a `UIImageView`, backing `CupertinoIcon`.
///
/// The Dart side resolves the symbol name from the code point of a
/// `CupertinoIcons` constant, using a table generated from the SF Symbols
/// catalogue on the machine that built the package. That machine can be newer
/// than the device, so a name that resolved at build time may not exist here.
/// `UIImage(systemName:)` returns nil in that case, and the only correct answer
/// is to tell Dart, which redraws the icon from the bundled font. Reporting it
/// rather than drawing nothing is the whole reason this view talks back.
final class NativeIconView: TypedNativeControlPlatformView<IconProperties>, IconApi {
  private let imageView = UIImageView()

  /// Reports an unavailable symbol to the Dart widget that owns this view.
  private lazy var events = IconEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    imageView.contentMode = .scaleAspectFit
    // The symbol is drawn in the tint colour, which is how a monochrome symbol
    // picks up the colour an Icon would have been painted in.
    imageView.tintColor = .label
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
      imageView.tintColor = color
    }
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    imageView.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
    updateImage(properties)
  }

  private func updateImage(_ properties: IconProperties) {
    guard let symbol = properties.symbol else {
      imageView.image = nil
      return
    }
    let configuration = UIImage.SymbolConfiguration(
      pointSize: properties.pointSize ?? 24.0,
      weight: SymbolCodec.weight(properties.weight),
      scale: SymbolCodec.scale(properties.scale)
    )
    guard let image = UIImage(systemName: symbol, withConfiguration: configuration) else {
      imageView.image = nil
      events.onSymbolUnavailable(symbol: symbol) { _ in }
      return
    }
    imageView.image = image.withRenderingMode(.alwaysTemplate)
  }
}
