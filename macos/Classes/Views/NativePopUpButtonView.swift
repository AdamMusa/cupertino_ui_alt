// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoPopUpButton` with a real `NSPopUpButton`.
///
/// AppKit runs the menu: the keyboard navigation, type-to-select, the
/// scrolling a long menu needs, the real menu material, and the way a pop-up
/// opens with the selected row under the pointer rather than below the
/// control. A painted imitation gets none of that, which is the same argument
/// `NativeMenuPresenter` makes for `CupertinoMenuAnchor`.
final class NativePopUpButtonView: TypedNativeControlPlatformView<PopUpButtonProperties>,
  PopUpButtonApi
{
  /// `pullsDown` is `NSPopUpButton`'s own default here; `apply` sets it from
  /// the pushed struct before the control is first composited.
  private let button = NSPopUpButton(frame: .zero, pullsDown: false)
  private let menu = NSMenu()

  /// Sends this button's events to the Dart widget that owns it.
  private lazy var events = PopUpButtonEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    // The menu object is installed once and refilled in place, as the combo
    // button does: NSPopUpButton reads it when the button is clicked, so
    // swapping the object on every push would be churn for no gain -- and
    // would drop a menu the user happened to be holding open.
    button.menu = menu
    // Both halves of AppKit's own enabling, because either one would override
    // the flags Dart sent: a pop-up button validates its items against
    // NSMenuValidation before it displays them, and an NSMenu does the same
    // for itself. An item whose action has no validator comes back disabled.
    button.autoenablesItems = false
    menu.autoenablesItems = false
    container.install(button, fillsContainer: true)
  }

  override func register() {
    PopUpButtonApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    PopUpButtonApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: PopUpButtonProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: PopUpButtonProperties) {
    let pullsDown = properties.pullsDown ?? false
    // Before the menu is refilled: `pullsDown` is what decides whether AppKit
    // reads the first item as the button's own label.
    button.pullsDown = pullsDown
    rebuildMenu(
      properties.items ?? [],
      title: properties.title,
      symbol: properties.symbol,
      pullsDown: pullsDown
    )
    applySelection(Int(properties.selectedIndex ?? -1), pullsDown: pullsDown)
    button.isEnabled = properties.enabled ?? true
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      button.userInterfaceLayoutDirection = direction
    }
  }

  // MARK: - Menu

  /// Refills the installed `NSMenu` from the pushed rows.
  ///
  /// The index a row reports rides on `NSMenuItem.tag`, which is its index in
  /// the list Dart sent, separators counted. That is what keeps the index
  /// honest through the one place the menu is not that list: a pull-down
  /// takes the button's own label from its first menu item and expects that
  /// item hidden (`NSPopUpButtonCell.usesItemFromMenu`, YES by default and
  /// only reachable from macOS 15), so the label is prepended as a row of its
  /// own and every row after it sits one place further down the menu than it
  /// does in the list. The label carries tag -1 and no action, so it can
  /// never report a choice.
  private func rebuildMenu(
    _ items: [NativeMenuItem], title: String?, symbol: String?, pullsDown: Bool
  ) {
    menu.removeAllItems()
    if pullsDown {
      let label = NSMenuItem(title: title ?? "", action: nil, keyEquivalent: "")
      label.tag = -1
      label.isHidden = true
      if let symbol {
        label.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
      }
      menu.addItem(label)
    }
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
        // the system's own menus follow. Same treatment as the combo button
        // and the menu presenter.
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

  /// Puts the pushed selection on the control.
  ///
  /// Only for a pop-up: AppKit ignores selection for a pull-down, which marks
  /// no row and shows a fixed label. That is also why this can index the menu
  /// directly -- without the label row in front, the menu and the list Dart
  /// sent are the same sequence.
  ///
  /// -1 is "no row", which the schema spells out. An index out of range, or
  /// one landing on a separator, is treated the same way rather than left to
  /// raise.
  private func applySelection(_ index: Int, pullsDown: Bool) {
    guard !pullsDown else { return }
    guard index >= 0, index < button.numberOfItems,
      let item = button.item(at: index), !item.isSeparatorItem
    else {
      button.select(nil)
      return
    }
    button.select(item)
  }

  // MARK: - Events

  @objc private func handleSelection(_ sender: NSMenuItem) {
    events.onItemSelected(index: Int64(sender.tag)) { _ in }
  }
}
