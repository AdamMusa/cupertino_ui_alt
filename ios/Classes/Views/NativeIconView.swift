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
final class NativeIconView: NativeControlPlatformView {
  private let imageView = UIImageView()

  override func build() {
    imageView.contentMode = .scaleAspectFit
    // The symbol is drawn in the tint colour, which is how a monochrome symbol
    // picks up the colour an Icon would have been painted in.
    imageView.tintColor = .label
    container.install(imageView, fillsContainer: true)
  }

  override func apply(properties: [String: Any]) {
    if properties.keys.contains("color"), let color = properties.color("color") {
      imageView.tintColor = color
    }
    if properties.keys.contains("brightness") {
      container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
        properties["brightness"])
    }
    if properties.keys.contains("textDirection") {
      imageView.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
        properties["textDirection"])
    }
    // Any of these three changes the image itself rather than just the view, so
    // they share one rebuild.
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
    let configuration = UIImage.SymbolConfiguration(
      pointSize: self.properties.double("pointSize") ?? 24.0,
      weight: SymbolCodec.weight(self.properties["weight"]),
      scale: SymbolCodec.scale(self.properties["scale"])
    )
    guard let image = UIImage(systemName: symbol, withConfiguration: configuration) else {
      imageView.image = nil
      send("onSymbolUnavailable", symbol)
      return
    }
    imageView.image = image.withRenderingMode(.alwaysTemplate)
  }
}
