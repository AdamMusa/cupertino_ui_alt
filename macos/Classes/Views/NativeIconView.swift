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
final class NativeIconView: NativeControlPlatformView {
  private let imageView = NSImageView()

  override func build() {
    imageView.imageScaling = .scaleProportionallyUpOrDown
    imageView.contentTintColor = .labelColor
    container.install(imageView, fillsContainer: true)
  }

  override func apply(properties: [String: Any]) {
    if properties.keys.contains("color"), let color = properties.color("color") {
      imageView.contentTintColor = color
    }
    if properties.keys.contains("brightness") {
      container.appearance = BrightnessCodec.appearance(properties["brightness"])
    }
    if properties.keys.contains("textDirection"),
      let direction = TextDirectionCodec.userInterfaceLayoutDirection(
        properties["textDirection"])
    {
      imageView.userInterfaceLayoutDirection = direction
    }
    let affectsImage = ["symbol", "pointSize", "weight", "scale"].contains {
      properties.keys.contains($0)
    }
    if affectsImage {
      updateImage()
    }
  }

  private func updateImage() {
    guard let symbol = self.properties.string("symbol") else {
      imageView.image = nil
      return
    }
    guard let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) else {
      imageView.image = nil
      send("onSymbolUnavailable", symbol)
      return
    }
    let configuration = NSImage.SymbolConfiguration(
      pointSize: self.properties.double("pointSize") ?? 24.0,
      weight: SymbolCodec.weight(self.properties["weight"]),
      scale: SymbolCodec.scale(self.properties["scale"])
    )
    imageView.image = image.withSymbolConfiguration(configuration)
    imageView.image?.isTemplate = true
  }
}
