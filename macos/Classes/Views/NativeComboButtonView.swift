// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoComboButton` with a real `NSComboButton`.
///
/// A split button is a primary action *and* a menu, which is a different
/// control from `NSPopUpButton`, where every click opens the menu and there is
/// no primary action at all. AppKit draws the divider, the chevron segment and
/// the pressed state of each half; a `Row` of two buttons gets none of those
/// right.
///
/// `NSComboButton` is macOS 13. The whole class is gated rather than the
/// property applications inside it, because there is no older control to
/// degrade to -- the Dart side asks
/// `CupertinoNativeBackend.supportedControls` first, which filters this
/// control out below 13, and the widget composes its own fallback there.
@available(macOS 13.0, *)
final class NativeComboButtonView: TypedNativeControlPlatformView<ComboButtonProperties>,
  ComboButtonApi
{
  private let button = NSComboButton()
  private let menu = NSMenu()

  /// Sends this button's events to the Dart widget that owns it.
  private lazy var events = ComboButtonEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    button.target = self
    button.action = #selector(handlePrimaryAction)
    // The menu object is installed once and refilled in place. NSComboButton
    // reads `menu` when the chevron is clicked, so swapping the object on
    // every push would be churn for no gain -- and would drop a menu the user
    // happened to be holding open.
    button.menu = menu
    menu.autoenablesItems = false
    container.install(button, fillsContainer: true)
  }

  override func register() {
    ComboButtonApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    ComboButtonApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: ComboButtonProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: ComboButtonProperties) {
    button.title = properties.title ?? ""
    if let symbol = properties.symbol {
      button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
    } else {
      button.image = nil
    }
    switch properties.style {
    case .unified: button.style = .unified
    case .split, nil: button.style = .split
    }
    switch properties.imageScaling {
    case .proportionallyUpOrDown: button.imageScaling = .scaleProportionallyUpOrDown
    case .axesIndependently: button.imageScaling = .scaleAxesIndependently
    case .actualSize: button.imageScaling = .scaleNone
    case .proportionallyDown, nil: button.imageScaling = .scaleProportionallyDown
    }
    button.isEnabled = properties.enabled ?? true
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      button.userInterfaceLayoutDirection = direction
    }
    rebuildMenu(properties.items ?? [])
  }

  // MARK: - Menu

  /// Refills the installed `NSMenu` from the pushed rows.
  ///
  /// The index carried on each item is its index in the list Dart sent,
  /// separators counted, so the event the Dart side receives addresses the
  /// list it owns rather than AppKit's filtered view of it.
  private func rebuildMenu(_ items: [NativeMenuItem]) {
    menu.removeAllItems()
    for (index, raw) in items.enumerated() {
      if raw.separator == true {
        menu.addItem(.separator())
        continue
      }
      let item = NSMenuItem(
        title: raw.title ?? "",
        action: #selector(handleSelection(_:)),
        keyEquivalent: ""
      )
      item.target = self
      item.tag = index
      item.isEnabled = raw.enabled ?? true
      if raw.destructive == true {
        // AppKit has no destructive menu item; a red title is the convention
        // the system's own menus follow. Same treatment as the menu presenter.
        item.attributedTitle = NSAttributedString(
          string: item.title,
          attributes: [.foregroundColor: NSColor.systemRed]
        )
      }
      if let subtitle = raw.subtitle, #available(macOS 14.4, *) {
        item.subtitle = subtitle
      }
      if let symbol = raw.symbol {
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
      }
      menu.addItem(item)
    }
  }

  // MARK: - Events

  @objc private func handlePrimaryAction() {
    events.onPressed { _ in }
  }

  @objc private func handleSelection(_ sender: NSMenuItem) {
    events.onItemSelected(index: Int64(sender.tag)) { _ in }
  }
}
