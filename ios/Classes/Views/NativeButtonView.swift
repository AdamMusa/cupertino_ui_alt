// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoButton` with a real `UIButton`.
///
/// Two code paths, because `UIButton.Configuration` is iOS 15. On 15 and later
/// the button is configured through it, which is what gets the authentic
/// tinted and filled backgrounds -- and, on iOS 26, the glass materials that
/// cannot be painted at all. On 13 and 14 the same properties are set the old
/// way; the result is a plainer background, but it is still a real UIButton
/// running the system's own touch handling and press feedback.
final class NativeButtonView: NativeControlPlatformView {
  private let button = UIButton(type: .system)
  private var longPress: UILongPressGestureRecognizer?

  override func build() {
    button.addTarget(self, action: #selector(handleTap), for: .touchUpInside)
    // The focus ring is drawn by the layer rather than by the configuration:
    // UIKit has no keyboard focus ring on iOS, while CupertinoButton draws one
    // whenever it holds focus, and dropping it would lose the only cue a
    // keyboard or Switch Control user has.
    button.layer.cornerCurve = .continuous
    container.install(button, fillsContainer: true)
  }

  override func apply(properties: [String: Any]) {
    // The label, the font and the style all feed the same configuration, so a
    // change to any of them rebuilds it once rather than in pieces.
    let rebuildsLabel = [
      "title", "symbol", "symbolLeading", "symbolSpacing", "fontSize", "fontWeight",
      "letterSpacing", "foregroundColor", "backgroundColor", "style", "cornerRadius",
      "contentInsets", "textScaleFactor",
    ].contains { properties.keys.contains($0) }
    if rebuildsLabel {
      configure()
    }
    if let enabled = properties.bool("enabled") {
      button.isEnabled = enabled
    }
    if properties.keys.contains("focused") || properties.keys.contains("focusColor") {
      applyFocusRing()
    }
    if let alignment = properties.string("alignment") {
      applyAlignment(alignment)
    }
    if let longPressable = properties.bool("longPressable") {
      applyLongPress(enabled: longPressable)
    }
    if properties.keys.contains("brightness") {
      container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
        properties["brightness"])
    }
    if properties.keys.contains("textDirection") {
      button.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
        properties["textDirection"])
    }
  }

  // MARK: - Appearance

  private var font: UIFont {
    UIFont.systemFont(
      ofSize: properties.double("fontSize") ?? UIFont.labelFontSize,
      weight: SymbolCodec.fontWeight(properties["fontWeight"])
    )
  }

  private var attributedTitle: NSAttributedString? {
    guard let title = properties.string("title") else { return nil }
    var attributes: [NSAttributedString.Key: Any] = [.font: font]
    if let foreground = properties.color("foregroundColor") {
      attributes[.foregroundColor] = foreground
    }
    // CupertinoButton's action text styles carry a negative letter spacing,
    // which is part of how the label is measured on the Dart side. Dropping it
    // here would make the native title wider than the box Flutter measured.
    if let letterSpacing = properties.double("letterSpacing") {
      attributes[.kern] = letterSpacing as NSNumber
    }
    return NSAttributedString(string: title, attributes: attributes)
  }

  private var symbolImage: UIImage? {
    guard let symbol = properties.string("symbol") else { return nil }
    let configuration = UIImage.SymbolConfiguration(
      pointSize: properties.double("fontSize") ?? UIFont.labelFontSize,
      weight: SymbolCodec.weight(nil)
    )
    return UIImage(systemName: symbol, withConfiguration: configuration)
  }

  private var contentInsets: UIEdgeInsets {
    guard let insets = properties["contentInsets"] as? [NSNumber], insets.count == 4 else {
      return .zero
    }
    return UIEdgeInsets(
      top: CGFloat(insets[1].doubleValue),
      left: CGFloat(insets[0].doubleValue),
      bottom: CGFloat(insets[3].doubleValue),
      right: CGFloat(insets[2].doubleValue)
    )
  }

  private func configure() {
    let cornerRadius = CGFloat(properties.double("cornerRadius") ?? 0)
    let insets = contentInsets

    if #available(iOS 15.0, *) {
      var configuration: UIButton.Configuration
      switch properties.string("style") {
      // .tinted() is deliberately not used for the tinted style. It derives
      // its background by reducing baseBackgroundColor's opacity, and the
      // Dart side has already multiplied the primary colour by
      // kCupertinoButtonTintedOpacity. Letting UIKit do it again gives a
      // button visibly paler than the one upstream paints, which was what the
      // side-by-side gallery showed. .filled() takes the colour as given, so
      // the native button ends up exactly the colour CupertinoButton computed.
      case "filled", "tinted": configuration = .filled()
      default: configuration = .plain()
      }
      configuration.attributedTitle = attributedTitle.map(AttributedString.init)
      configuration.image = symbolImage
      configuration.contentInsets = NSDirectionalEdgeInsets(
        top: insets.top, leading: insets.left, bottom: insets.bottom, trailing: insets.right
      )
      configuration.baseForegroundColor = properties.color("foregroundColor")
      // A plain CupertinoButton has no background at all, and a colour set on
      // it is the caller's own rather than the style's, so it overrides either
      // way. Leaving baseBackgroundColor nil on .plain is what keeps it clear.
      if let background = properties.color("backgroundColor") {
        configuration.baseBackgroundColor = background
      }
      // A button with both an image and a title: UIKit lays the pair out, so
      // the Row the Dart side matched never reaches layout. The side the icon
      // sits on follows the row's own order, and the gap is the SizedBox that
      // was between them.
      configuration.imagePlacement =
        (properties.bool("symbolLeading") ?? true) ? .leading : .trailing
      configuration.imagePadding = CGFloat(properties.double("symbolSpacing") ?? 0)
      configuration.background.cornerRadius = cornerRadius
      configuration.background.backgroundInsets = .zero
      configuration.titleAlignment = .center
      button.configuration = configuration
      // UIKit otherwise re-resolves the background colour on every state
      // change and loses the explicit one above.
      button.configurationUpdateHandler = nil
    } else {
      button.setAttributedTitle(attributedTitle, for: .normal)
      button.setImage(symbolImage, for: .normal)
      button.titleLabel?.font = font
      // iOS 13 and 14 have no imagePadding; the gap between the image and the
      // title is the edge insets' job there.
      let spacing = CGFloat(properties.double("symbolSpacing") ?? 0)
      if spacing > 0, symbolImage != nil, attributedTitle != nil {
        button.imageEdgeInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: spacing)
        button.titleEdgeInsets = UIEdgeInsets(top: 0, left: spacing, bottom: 0, right: 0)
      } else {
        button.imageEdgeInsets = .zero
        button.titleEdgeInsets = .zero
      }
      button.contentEdgeInsets = insets
      button.tintColor = properties.color("foregroundColor")
      button.backgroundColor = properties.color("backgroundColor")
      button.layer.cornerRadius = cornerRadius
      button.clipsToBounds = cornerRadius > 0
    }
  }

  private func applyFocusRing() {
    let focused = properties.bool("focused") ?? false
    guard focused, let color = properties.color("focusColor") else {
      button.layer.borderWidth = 0
      button.layer.borderColor = nil
      return
    }
    // CupertinoButton draws its focus outline 3.5pt wide, outside the border.
    // A layer border is drawn inside, so this sits on the edge rather than
    // around it; the alternative is a second platform view for one ring.
    button.layer.borderWidth = 3.5
    button.layer.borderColor = color.cgColor
  }

  private func applyAlignment(_ alignment: String) {
    switch alignment {
    case "topLeft", "centerLeft", "bottomLeft":
      button.contentHorizontalAlignment = .leading
    case "topRight", "centerRight", "bottomRight":
      button.contentHorizontalAlignment = .trailing
    default:
      button.contentHorizontalAlignment = .center
    }
    switch alignment {
    case "topLeft", "topCenter", "topRight":
      button.contentVerticalAlignment = .top
    case "bottomLeft", "bottomCenter", "bottomRight":
      button.contentVerticalAlignment = .bottom
    default:
      button.contentVerticalAlignment = .center
    }
  }

  private func applyLongPress(enabled: Bool) {
    if enabled, longPress == nil {
      let recognizer = UILongPressGestureRecognizer(
        target: self, action: #selector(handleLongPress))
      button.addGestureRecognizer(recognizer)
      longPress = recognizer
    } else if !enabled, let recognizer = longPress {
      button.removeGestureRecognizer(recognizer)
      longPress = nil
    }
  }

  // MARK: - Events

  @objc private func handleTap() {
    send("onPressed")
  }

  @objc private func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
    // UILongPressGestureRecognizer keeps reporting .changed as the finger
    // moves; CupertinoButton's onLongPress fires once.
    guard recognizer.state == .began else { return }
    send("onLongPress")
  }
}
