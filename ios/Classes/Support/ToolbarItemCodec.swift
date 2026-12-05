// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Turns the `NativeToolbarItem`s the schema carries into `UIBarButtonItem`s.
///
/// Shared, because a toolbar item and a keyboard accessory item are the same
/// thing: `ToolbarProperties.items` fills a `UIToolbar` in the layout, and
/// `TextFieldProperties.inputAccessoryItems` fills the `UIToolbar` that sits
/// above the keyboard, from the same slots. Two copies of this would be two
/// answers to what an item is -- the SF Symbol handling and the iOS 16 gate
/// below most of all -- so there is one, and an accessory item behaves
/// identically to a bar item by construction rather than by agreement.
///
/// Every property here is iOS 15 or older, which is this plugin's floor:
/// `UIBarButtonItem` is iOS 2. The one exception is the initializer that takes
/// a title and an image at once, which is 16 and gated below.
enum ToolbarItemCodec {
  /// Builds one item per slot, each tagged with its index in `descriptions`.
  ///
  /// ## How the indices stay honest
  ///
  /// `ToolbarEvents.onItemPressed` and `TextFieldEvents.onAccessoryItemPressed`
  /// both promise the index of the tapped item in the list Dart sent, spacers
  /// counted. That index is written onto each item's `tag` here and read back
  /// off the sender, rather than looked up with
  /// `toolbar.items?.firstIndex(of:)`. The lookup would be the thing free to
  /// disagree: `UIToolbar.items` is a copy of what it was given, and a bar
  /// mid-rebuild, or one UIKit has inserted its own item into, no longer
  /// indexes the way the pushed list does. The tag travels with the item, so it
  /// cannot drift from the list it came from.
  ///
  /// Measured: `UIBarButtonItem.target` is weak -- an owner released while its
  /// items are still on a bar leaves `target` nil and is not kept alive -- so a
  /// view may pass itself here without the bar it fills retaining it. That
  /// matters for the accessory bar, where the chain runs the other way:
  /// platform view, field, toolbar, item.
  static func barButtonItems(
    _ descriptions: [NativeToolbarItem],
    target: AnyObject?,
    action: Selector
  ) -> [UIBarButtonItem] {
    descriptions.enumerated().map { index, description in
      let item = barButtonItem(description, target: target, action: action)
      item.tag = index
      return item
    }
  }

  /// Builds one item. Only a button is given the target and the action: a
  /// spacer has nothing to press, and is built exactly as a real toolbar's
  /// spacers are.
  static func barButtonItem(
    _ description: NativeToolbarItem,
    target: AnyObject?,
    action: Selector
  ) -> UIBarButtonItem {
    // The default arm names `.button` *and* nil: on an optional enum a bare
    // `case .none` binds to `Optional.none`, not to a case of this enum.
    switch description.kind {
    case .flexibleSpace:
      return UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
    case .fixedSpace:
      let item = UIBarButtonItem(barButtonSystemItem: .fixedSpace, target: nil, action: nil)
      // A fixed space has no content, so its `width` is the whole of it.
      // `UIBarButtonItem.width` defaults to 0, which is what a null means.
      item.width = description.width ?? 0.0
      return item
    case .button, nil:
      return button(description, target: target, action: action)
    }
  }

  private static func button(
    _ description: NativeToolbarItem,
    target: AnyObject?,
    action: Selector
  ) -> UIBarButtonItem {
    let image = description.symbol.flatMap { UIImage(systemName: $0) }
    let item: UIBarButtonItem
    if #available(iOS 16.0, *) {
      // The only initializer that takes a title and an image at once. Below
      // 16 a `UIBarButtonItem` holds one or the other -- setting `title` on an
      // item built from an image shows the image alone -- so an item given
      // both shows its icon there, with the title still carried for
      // VoiceOver. The Dart doc says so.
      item = UIBarButtonItem(
        title: description.title,
        image: image,
        target: target,
        action: action,
        menu: nil
      )
    } else if let image {
      item = UIBarButtonItem(image: image, style: .plain, target: target, action: action)
      item.title = description.title
    } else {
      item = UIBarButtonItem(
        title: description.title, style: .plain, target: target, action: action)
    }
    item.style = style(description.style)
    item.isEnabled = description.enabled ?? true
    return item
  }

  /// Maps the generated style onto UIKit's.
  ///
  /// `.done` rather than `.prominent`: iOS 26 renamed the case and left it the
  /// same value, so the new spelling would need an `#available` for a bar item
  /// that is already correct at this floor.
  private static func style(_ value: NativeToolbarItemStyle?) -> UIBarButtonItem.Style {
    switch value {
    case .done: return .done
    case .plain, nil: return .plain
    }
  }
}
