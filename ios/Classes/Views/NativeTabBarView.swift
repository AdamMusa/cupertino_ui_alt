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
final class NativeTabBarView: NativeControlPlatformView, UITabBarDelegate {
  private let tabBar = UITabBar()

  override func build() {
    tabBar.delegate = self
    // The bar is positioned by Flutter, so it must not add the window's safe
    // area on top of the padding Dart already measured in.
    tabBar.itemPositioning = .fill
    container.install(tabBar, fillsContainer: true)
  }

  override func apply(properties: [String: Any]) {
    // The items carry the symbols, and the symbols are drawn at `iconSize`, so
    // either one changing rebuilds them.
    if properties.keys.contains("items") || properties.keys.contains("iconSize") {
      rebuildItems()
    }
    if properties.keys.contains("currentIndex") {
      applySelection()
    }
    if properties.keys.contains("activeColor"), let color = properties.color("activeColor") {
      tabBar.tintColor = color
    }
    if properties.keys.contains("inactiveColor") {
      tabBar.unselectedItemTintColor = properties.color("inactiveColor")
    }
    if properties.keys.contains("backgroundColor") || properties.keys.contains("translucent") {
      applyBackground()
    }
    if properties.keys.contains("brightness") {
      container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
        properties["brightness"])
    }
    if properties.keys.contains("textDirection") {
      tabBar.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
        properties["textDirection"])
    }
  }

  // MARK: - Items

  private func symbolImage(_ name: String?) -> UIImage? {
    guard let name else { return nil }
    let configuration = UIImage.SymbolConfiguration(
      pointSize: properties.double("iconSize") ?? 30.0
    )
    return UIImage(systemName: name, withConfiguration: configuration)
  }

  private func rebuildItems() {
    guard let descriptions = properties["items"] as? [[String: Any]] else {
      tabBar.items = nil
      return
    }
    let items: [UITabBarItem] = descriptions.enumerated().map { index, description in
      let item = UITabBarItem(
        title: description.string("label"),
        image: symbolImage(description.string("symbol")),
        tag: index
      )
      // selectedImage nil means UIKit reuses `image`, which is what
      // BottomNavigationBarItem does when activeIcon is not given.
      item.selectedImage = symbolImage(description.string("selectedSymbol"))
      item.accessibilityHint = description.string("tooltip")
      return item
    }
    tabBar.setItems(items, animated: false)
    applySelection()
  }

  private func applySelection() {
    guard let items = tabBar.items,
      let index = properties.int("currentIndex"),
      items.indices.contains(index)
    else { return }
    tabBar.selectedItem = items[index]
  }

  private func applyBackground() {
    let translucent = properties.bool("translucent") ?? true
    let appearance = UITabBarAppearance()
    if translucent {
      // The system material, which is what makes a tab bar look like one. The
      // Dart side sends the colour it would have painted; UIKit's own material
      // already carries that tint, so applying both would double it.
      appearance.configureWithDefaultBackground()
    } else {
      appearance.configureWithOpaqueBackground()
      appearance.backgroundColor = properties.color("backgroundColor")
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
    send("onTap", item.tag)
    applySelection()
  }
}
