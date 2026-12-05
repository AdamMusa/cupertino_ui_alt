// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoPopUpButton` with a `UIButton` carrying a real `UIMenu`.
///
/// This is the one place UIKit will hand this package a system menu. #21
/// established that UIKit cannot pop a menu up at a *rectangle*, which is why
/// `CupertinoMenuAnchor` still paints its own on iOS -- but a menu belongs to
/// a *control*, and a `UIButton` whose `showsMenuAsPrimaryAction` is set
/// presents one on a single tap. Everything the painted menu has to imitate
/// is the system's here: the material, the highlight, the haptics, the
/// dismissal, the ordering when the menu has to open upwards, and
/// VoiceOver's own menu rotor.
///
/// Every property this uses is iOS 15 or older, which is this plugin's floor:
/// `UIButton.menu` and `UIControl.showsMenuAsPrimaryAction` are 14,
/// `UIButton.changesSelectionAsPrimaryAction`, `UIMenuElement.subtitle` and
/// `UIMenu.Options.singleSelection` are 15. There is nothing here to gate.
final class NativePopUpButtonView: TypedNativeControlPlatformView<PopUpButtonProperties>,
  PopUpButtonApi
{
  private let button = UIButton(type: .system)

  /// Sends this button's events to the Dart widget that owns it.
  private lazy var events = PopUpButtonEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    // A tap opens the menu instead of firing an action, which is what a
    // pop-up button is. UIKit offers exactly one switch for that.
    button.showsMenuAsPrimaryAction = true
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
    configure(properties, pullsDown: pullsDown)
    // The menu goes on before the selection flag: UIKit reads the menu's
    // selected elements when `changesSelectionAsPrimaryAction` is set, and
    // that is what puts the chosen row's title on the button.
    button.menu = menu(
      properties.items ?? [],
      selectedIndex: Int(properties.selectedIndex ?? -1),
      pullsDown: pullsDown
    )
    // A pull-down keeps the label it was given and tracks nothing; a pop-up
    // shows the row that is chosen.
    button.changesSelectionAsPrimaryAction = !pullsDown
    button.isEnabled = properties.enabled ?? true
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    button.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  // MARK: - Appearance

  private func configure(_ properties: PopUpButtonProperties, pullsDown: Bool) {
    var configuration = UIButton.Configuration.plain()
    if let symbol = properties.symbol {
      configuration.image = UIImage(systemName: symbol)
    }
    // The title is the button's own only when it pulls down. In the pop-up
    // presentation UIKit writes the chosen row into it, and a title set here
    // would be overwritten on the next selection and then put back by the
    // next push -- a label that flickers between two strings.
    if pullsDown {
      configuration.title = properties.title
    }
    // No indicator is set: `UIButton.Configuration.indicator` is iOS 16 and
    // its default already draws the pop-up chevron for a button whose menu is
    // its primary action. On 15 there is no chevron, which is what UIKit
    // gives any app that asks for this control there.
    button.configuration = configuration
  }

  // MARK: - Menu

  /// The prefix each row's action identifier carries.
  private static let identifierPrefix = "cupertino_ui_alt/pop_up_button/"

  /// Builds the `UIMenu` for the pushed rows.
  ///
  /// ## How the indices stay honest
  ///
  /// `NSMenu` is flat, so the macOS twin can carry each row's index on
  /// `NSMenuItem.tag` and read it back off the item that was clicked. A
  /// `UIMenu` is a tree and has no separator element at all: the way UIKit
  /// draws a rule is a nested `UIMenu` with `.displayInline`, so a run of
  /// rows between two separators becomes the children of a child and nothing
  /// about the tree's shape matches the flat list Dart sent.
  ///
  /// So the index is never read off the tree. It is the index of the
  /// enumeration over the list Dart sent -- separators counted, exactly as
  /// `PopUpButtonEvents.onItemSelected` promises -- captured by the row's own
  /// handler. The same index is written into the row's
  /// `UIAction.Identifier`, which is the other half of `tag`'s job: UIKit
  /// matches menu elements across rebuilds by identifier, and an
  /// auto-generated one changes every push, which would lose the selection
  /// state of an open menu.
  private func menu(
    _ items: [NativeMenuItem], selectedIndex: Int, pullsDown: Bool
  ) -> UIMenu {
    var children: [UIMenuElement] = []
    var group: [UIMenuElement] = []

    func closeGroup() {
      guard !group.isEmpty else { return }
      children.append(UIMenu(title: "", options: .displayInline, children: group))
      group = []
    }

    for (index, raw) in items.enumerated() {
      if raw.separator == true {
        closeGroup()
        continue
      }
      var attributes: UIMenuElement.Attributes = []
      if raw.enabled == false {
        attributes.insert(.disabled)
      }
      if raw.destructive == true {
        attributes.insert(.destructive)
      }
      // Everything goes through the initializer rather than onto the action
      // afterwards, because `subtitle` cannot be assigned at this floor:
      // `UIMenuElement.subtitle` is iOS 15, but `UIAction` also inherits it
      // from `UIMenuLeaf`, which is 16, and that is the member Swift resolves
      // `action.subtitle` to.
      let action = UIAction(
        title: raw.title ?? "",
        subtitle: raw.subtitle,
        image: raw.symbol.flatMap { UIImage(systemName: $0) },
        identifier: UIAction.Identifier("\(Self.identifierPrefix)\(index)"),
        attributes: attributes,
        // A pull-down marks nothing. A pop-up marks the chosen row, which is
        // also where UIKit takes the button's own label from.
        state: (!pullsDown && index == selectedIndex) ? .on : .off,
        handler: { [weak self] _ in
          self?.events.onItemSelected(index: Int64(index)) { _ in }
        }
      )
      group.append(action)
    }
    closeGroup()

    // `.singleSelection` is UIKit's answer to AppKit's
    // `altersStateOfSelectedItem`: one row at a time may be marked, so the
    // check mark does not double up in the moment between the user choosing
    // a second row and Dart pushing the new selection.
    return UIMenu(
      title: "",
      options: pullsDown ? [] : .singleSelection,
      children: children
    )
  }
}
