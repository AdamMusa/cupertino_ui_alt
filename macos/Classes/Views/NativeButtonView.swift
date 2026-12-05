// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoButton` with a real `NSButton`.
///
/// AppKit has no `UIButton.Configuration`, so the three Cupertino styles are
/// expressed the AppKit way: `plain` is a borderless button, and `tinted` and
/// `filled` are bordered buttons with an explicit `bezelColor`, which is how
/// AppKit tints a push button. The press feedback, the key-equivalent handling
/// and the accessibility tree are the system's.
final class NativeButtonView: TypedNativeControlPlatformView<ButtonProperties>, ButtonApi {
  private let button = NativeMouseDownButton()

  /// Sends this button's events to the Dart widget that owns it.
  private lazy var events = ButtonEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    button.target = self
    button.action = #selector(handleTap)
    button.bezelStyle = .rounded
    button.setButtonType(.momentaryPushIn)
    button.onLongPress = { [weak self] in self?.events.onLongPress { _ in } }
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
    // The label, the font and the style are all one appearance, rebuilt from
    // the whole struct. The Dart side pushes only when something in it moved,
    // so there is nothing to work out here.
    configure(properties)
    if let enabled = properties.enabled {
      button.isEnabled = enabled
    }
    // AppKit draws its own focus ring, and it draws it for the view that is
    // actually first responder. Flutter owns focus on this path, so the ring
    // has to follow Flutter's idea of it rather than AppKit's. Guarded against
    // the window's current first responder, not against which properties
    // arrived: taking first responder again on every push would redraw the
    // ring and interrupt whatever else the window was doing with focus.
    if properties.focused == true, button.window?.firstResponder !== button {
      button.window?.makeFirstResponder(button)
    }
    if let alignment = properties.alignment {
      button.alignment = Self.textAlignment(alignment)
    }
    if let longPressable = properties.longPressable {
      button.reportsLongPress = longPressable
    }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      button.userInterfaceLayoutDirection = direction
    }
  }

  // MARK: - Appearance

  private func font(_ properties: ButtonProperties) -> NSFont {
    NSFont.systemFont(
      ofSize: properties.fontSize ?? NSFont.systemFontSize,
      weight: SymbolCodec.fontWeight(properties.fontWeight)
    )
  }

  private func configure(_ properties: ButtonProperties) {
    if let title = properties.title {
      var attributes: [NSAttributedString.Key: Any] = [.font: font(properties)]
      if let foreground = ColorCodec.color(properties.foregroundColor) {
        attributes[.foregroundColor] = foreground
      }
      if let letterSpacing = properties.letterSpacing {
        attributes[.kern] = letterSpacing as NSNumber
      }
      button.attributedTitle = NSAttributedString(string: title, attributes: attributes)
    } else {
      button.title = ""
    }

    if let symbol = properties.symbol {
      let configuration = NSImage.SymbolConfiguration(
        pointSize: properties.fontSize ?? NSFont.systemFontSize,
        weight: SymbolCodec.weight(nil)
      )
      let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
      button.image = image?.withSymbolConfiguration(configuration)
      button.contentTintColor = ColorCodec.color(properties.foregroundColor)
    } else {
      button.image = nil
    }

    // Where the image sits relative to the title. AppKit lays the pair out
    // itself and spaces them the Mac way, so the Row the Dart side matched is
    // never laid out; only its order survives, as the side the icon is on.
    if button.image == nil {
      button.imagePosition = .noImage
    } else if properties.title == nil {
      button.imagePosition = .imageOnly
    } else {
      button.imagePosition = (properties.symbolLeading ?? true)
        ? .imageLeading : .imageTrailing
      button.imageHugsTitle = true
    }

    switch properties.style {
    case .filled, .tinted:
      button.isBordered = true
      button.bezelColor = ColorCodec.color(properties.backgroundColor)
    case .plain, nil:
      button.isBordered = false
      button.bezelColor = nil
    }
  }

  private static func textAlignment(_ alignment: NativeButtonAlignment) -> NSTextAlignment {
    switch alignment {
    case .topLeft, .centerLeft, .bottomLeft: return .left
    case .topRight, .centerRight, .bottomRight: return .right
    case .topCenter, .center, .bottomCenter: return .center
    }
  }

  @objc private func handleTap() {
    events.onPressed { _ in }
  }
}

/// An `NSButton` that also reports a long press.
///
/// AppKit has no long-press gesture on a button, and adding an
/// `NSPressGestureRecognizer` would compete with the button's own tracking, so
/// the press is timed from `mouseDown` and cancelled by `mouseUp`.
final class NativeMouseDownButton: NSButton {
  /// Called when the mouse has been held down for the long-press interval.
  var onLongPress: (() -> Void)?

  /// Whether to time long presses at all. False when the Dart widget has no
  /// `onLongPress`, so an ordinary click never schedules anything.
  var reportsLongPress = false

  private var pendingLongPress: DispatchWorkItem?

  override func mouseDown(with event: NSEvent) {
    if reportsLongPress {
      let work = DispatchWorkItem { [weak self] in
        guard let self, self.pendingLongPress != nil else { return }
        self.pendingLongPress = nil
        self.onLongPress?()
      }
      pendingLongPress = work
      // kLongPressTimeout on the Flutter side is 500ms, which is also AppKit's
      // own springloading delay.
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }
    // NSButton tracks the mouse inside mouseDown and does not return until the
    // button is released, so everything above has to be scheduled first.
    super.mouseDown(with: event)
    pendingLongPress?.cancel()
    pendingLongPress = nil
  }
}
