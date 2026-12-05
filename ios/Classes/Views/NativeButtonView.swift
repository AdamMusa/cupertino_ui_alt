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
final class NativeButtonView: TypedNativeControlPlatformView<ButtonProperties>, ButtonApi {
  private let button = UIButton(type: .system)
  private var longPress: UILongPressGestureRecognizer?

  /// Sends this button's events to the Dart widget that owns it.
  private lazy var events = ButtonEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    button.addTarget(self, action: #selector(handleTap), for: .touchUpInside)
    // The focus ring is drawn by the layer rather than by the configuration:
    // UIKit has no keyboard focus ring on iOS, while CupertinoButton draws one
    // whenever it holds focus, and dropping it would lose the only cue a
    // keyboard or Switch Control user has.
    button.layer.cornerCurve = .continuous
    container.install(button, fillsContainer: true)
  }

  override func register() {
    ButtonApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    ButtonApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: ButtonProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: ButtonProperties) {
    // The label, the font and the style all feed one `UIButton.Configuration`,
    // which is rebuilt from the whole struct. There is nothing to work out
    // here: the Dart side pushes only when something in the struct moved, and
    // a configuration is cheap to assemble.
    configure(properties)
    if let enabled = properties.enabled {
      button.isEnabled = enabled
    }
    applyFocusRing(properties)
    if let alignment = properties.alignment {
      applyAlignment(alignment)
    }
    if let longPressable = properties.longPressable {
      applyLongPress(enabled: longPressable)
    }
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    button.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  // MARK: - Appearance

  private func font(_ properties: ButtonProperties) -> UIFont {
    UIFont.systemFont(
      ofSize: properties.fontSize ?? UIFont.labelFontSize,
      weight: SymbolCodec.fontWeight(properties.fontWeight)
    )
  }

  private func attributedTitle(_ properties: ButtonProperties) -> NSAttributedString? {
    guard let title = properties.title else { return nil }
    var attributes: [NSAttributedString.Key: Any] = [.font: font(properties)]
    if let foreground = ColorCodec.color(properties.foregroundColor) {
      attributes[.foregroundColor] = foreground
    }
    // CupertinoButton's action text styles carry a negative letter spacing,
    // which is part of how the label is measured on the Dart side. Dropping it
    // here would make the native title wider than the box Flutter measured.
    if let letterSpacing = properties.letterSpacing {
      attributes[.kern] = letterSpacing as NSNumber
    }
    return NSAttributedString(string: title, attributes: attributes)
  }

  private func symbolImage(_ properties: ButtonProperties) -> UIImage? {
    guard let symbol = properties.symbol else { return nil }
    let configuration = UIImage.SymbolConfiguration(
      pointSize: properties.fontSize ?? UIFont.labelFontSize,
      weight: SymbolCodec.weight(nil)
    )
    return UIImage(systemName: symbol, withConfiguration: configuration)
  }

  private func configure(_ properties: ButtonProperties) {
    let cornerRadius = CGFloat(properties.cornerRadius ?? 0)
    let title = attributedTitle(properties)
    let image = symbolImage(properties)

    if #available(iOS 15.0, *) {
      var configuration: UIButton.Configuration
      switch properties.style {
      // .tinted() is deliberately not used for the tinted style. It derives
      // its background by reducing baseBackgroundColor's opacity, and the
      // Dart side has already multiplied the primary colour by
      // kCupertinoButtonTintedOpacity. Letting UIKit do it again gives a
      // button visibly paler than the one upstream paints, which was what the
      // side-by-side gallery showed. .filled() takes the colour as given, so
      // the native button ends up exactly the colour CupertinoButton computed.
      case .filled, .tinted: configuration = .filled()
      case .plain, nil: configuration = .plain()
      }
      configuration.attributedTitle = title.map(AttributedString.init)
      configuration.image = image
      configuration.contentInsets = properties.contentInsets?.directionalEdgeInsets ?? .zero
      configuration.baseForegroundColor = ColorCodec.color(properties.foregroundColor)
      // A plain CupertinoButton has no background at all, and a colour set on
      // it is the caller's own rather than the style's, so it overrides either
      // way. Leaving baseBackgroundColor nil on .plain is what keeps it clear.
      if let background = ColorCodec.color(properties.backgroundColor) {
        configuration.baseBackgroundColor = background
      }
      // A button with both an image and a title: UIKit lays the pair out, so
      // the Row the Dart side matched never reaches layout. The side the icon
      // sits on follows the row's own order, and the gap is the SizedBox that
      // was between them.
      configuration.imagePlacement = (properties.symbolLeading ?? true) ? .leading : .trailing
      configuration.imagePadding = CGFloat(properties.symbolSpacing ?? 0)
      configuration.background.cornerRadius = cornerRadius
      configuration.background.backgroundInsets = .zero
      configuration.titleAlignment = .center
      button.configuration = configuration
      // UIKit otherwise re-resolves the background colour on every state
      // change and loses the explicit one above.
      button.configurationUpdateHandler = nil
    } else {
      button.setAttributedTitle(title, for: .normal)
      button.setImage(image, for: .normal)
      button.titleLabel?.font = font(properties)
      // iOS 13 and 14 have no imagePadding; the gap between the image and the
      // title is the edge insets' job there.
      let spacing = CGFloat(properties.symbolSpacing ?? 0)
      if spacing > 0, image != nil, title != nil {
        button.imageEdgeInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: spacing)
        button.titleEdgeInsets = UIEdgeInsets(top: 0, left: spacing, bottom: 0, right: 0)
      } else {
        button.imageEdgeInsets = .zero
        button.titleEdgeInsets = .zero
      }
      button.contentEdgeInsets = properties.contentInsets?.uiEdgeInsets ?? .zero
      button.tintColor = ColorCodec.color(properties.foregroundColor)
      button.backgroundColor = ColorCodec.color(properties.backgroundColor)
      button.layer.cornerRadius = cornerRadius
      button.clipsToBounds = cornerRadius > 0
    }
  }

  private func applyFocusRing(_ properties: ButtonProperties) {
    let focused = properties.focused ?? false
    guard focused, let color = ColorCodec.color(properties.focusColor) else {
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

  private func applyAlignment(_ alignment: NativeButtonAlignment) {
    switch alignment {
    case .topLeft, .centerLeft, .bottomLeft:
      button.contentHorizontalAlignment = .leading
    case .topRight, .centerRight, .bottomRight:
      button.contentHorizontalAlignment = .trailing
    case .topCenter, .center, .bottomCenter:
      button.contentHorizontalAlignment = .center
    }
    switch alignment {
    case .topLeft, .topCenter, .topRight:
      button.contentVerticalAlignment = .top
    case .bottomLeft, .bottomCenter, .bottomRight:
      button.contentVerticalAlignment = .bottom
    case .centerLeft, .center, .centerRight:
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
    events.onPressed { _ in }
  }

  @objc private func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
    // UILongPressGestureRecognizer keeps reporting .changed as the finger
    // moves; CupertinoButton's onLongPress fires once.
    guard recognizer.state == .began else { return }
    events.onLongPress { _ in }
  }
}
