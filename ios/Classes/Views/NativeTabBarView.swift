// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoTabBar` with a real `UITabBar`.
///
/// `UITabBar` normally belongs to a `UITabBarController`, which owns the
/// selection. Here Flutter owns it: the delegate reports the tap and does not
/// change `selectedItem` itself, so the bar only moves when Dart sends a new
/// `currentIndex` back down. That is `CupertinoTabBar.onTap`'s contract, and it
/// is what lets a `CupertinoTabScaffold` keep driving the tabs.
final class NativeTabBarView: TypedNativeControlPlatformView<TabBarProperties>, TabBarApi,
  UITabBarDelegate
{
  private let tabBar = UITabBar()

  /// Sends this bar's events to the Dart widget that owns it.
  private lazy var events = TabBarEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The struct last applied, kept only to answer whether the items
  /// themselves moved. See `apply(_:)`.
  private var applied: TabBarProperties?

  override func build() {
    tabBar.delegate = self
    // The bar is positioned by Flutter, so it must not add the window's safe
    // area on top of the padding Dart already measured in.
    tabBar.itemPositioning = .fill
    container.install(tabBar, fillsContainer: true)
  }

  override func register() {
    TabBarApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    TabBarApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: TabBarProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: TabBarProperties) {
    // The items carry the symbols, and the symbols are drawn at `iconSize`, so
    // either one changing rebuilds them. Replacing the items is the one part
    // of this that is not free — it throws away the bar's own selection and
    // press state — and the whole struct arrives on every push, a tap echoing
    // its own `currentIndex` included, so the rebuild is asked for only when
    // one of those two differs from the last push.
    let rebuild =
      applied == nil || properties.items != applied?.items
      || properties.iconSize != applied?.iconSize
    applied = properties
    if rebuild {
      rebuildItems(properties)
    } else {
      applySelection(properties)
    }
    if let color = ColorCodec.color(properties.activeColor) {
      tabBar.tintColor = color
    }
    tabBar.unselectedItemTintColor = ColorCodec.color(properties.inactiveColor)
    applyBackground(properties)
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    tabBar.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  // MARK: - Items

  private func symbolImage(_ name: String?, iconSize: Double?) -> UIImage? {
    guard let name else { return nil }
    let configuration = UIImage.SymbolConfiguration(pointSize: iconSize ?? 30.0)
    return UIImage(systemName: name, withConfiguration: configuration)
  }

  private func rebuildItems(_ properties: TabBarProperties) {
    guard let descriptions = properties.items else {
      tabBar.items = nil
      return
    }
    let iconSize = properties.iconSize
    let items: [UITabBarItem] = descriptions.enumerated().map { index, description in
      let item = UITabBarItem(
        title: description.label,
        image: symbolImage(description.symbol, iconSize: iconSize),
        tag: index
      )
      // selectedImage nil means UIKit reuses `image`, which is what
      // BottomNavigationBarItem does when activeIcon is not given.
      item.selectedImage = symbolImage(description.selectedSymbol, iconSize: iconSize)
      item.accessibilityHint = description.tooltip
      return item
    }
    tabBar.setItems(items, animated: false)
    applySelection(properties)
  }

  private func applySelection(_ properties: TabBarProperties) {
    guard let items = tabBar.items,
      let index = properties.currentIndex.map(Int.init),
      items.indices.contains(index)
    else { return }
    tabBar.selectedItem = items[index]
  }

  private func applyBackground(_ properties: TabBarProperties) {
    let translucent = properties.translucent ?? true
    let appearance = UITabBarAppearance()
    if translucent {
      // The system material, which is what makes a tab bar look like one. The
      // Dart side sends the colour it would have painted; UIKit's own material
      // already carries that tint, so applying both would double it.
      appearance.configureWithDefaultBackground()
    } else {
      appearance.configureWithOpaqueBackground()
      appearance.backgroundColor = ColorCodec.color(properties.backgroundColor)
    }
    tabBar.standardAppearance = appearance
    tabBar.scrollEdgeAppearance = appearance
  }

  // MARK: - UITabBarDelegate

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    // Report and let Dart decide. Putting the selection back is not enough on
    // its own -- UIKit has already moved it -- but the rebuild that follows
    // sends the authoritative index, and this keeps the bar from flickering to
    // a tab Dart may refuse.
    events.onTap(index: Int64(item.tag)) { _ in }
    if let applied {
      applySelection(applied)
    }
  }
}
