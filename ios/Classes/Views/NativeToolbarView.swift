// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoToolbar` with a real `UIToolbar`.
///
/// `UIToolbar` is a plain `UIView` -- it does not need a view controller the
/// way `UITabBar` wants a `UITabBarController` -- so it embeds without any of
/// the ownership games the tab bar plays. It also has no selection and no
/// enabled state of its own: `UIToolbar` carries `items`, `tintColor`,
/// `barTintColor` and `isTranslucent`, and `isEnabled` belongs to each
/// `UIBarButtonItem`, which is where the schema puts it.
///
/// `barStyle` is deliberately not read. The Dart side already pins the
/// appearance through `theme.brightness`, and a bar style pushed alongside it
/// would be a second, independent answer to the same question.
///
/// Every property here is iOS 15 or older, which is this plugin's floor:
/// `UIToolbar` and `UIBarButtonItem` are iOS 2, `isTranslucent` is 3 and
/// `barTintColor` is 7. The one exception is the initializer that takes a
/// title and an image at once, which is 16 and gated below.
final class NativeToolbarView: TypedNativeControlPlatformView<ToolbarProperties>, ToolbarApi {
  private let toolbar = UIToolbar()

  /// Sends this bar's events to the Dart widget that owns it.
  private lazy var events = ToolbarEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The struct last applied, kept only to answer whether the items
  /// themselves moved. See `apply(_:)`.
  private var applied: ToolbarProperties?

  override func build() {
    // A bar fills the box Flutter measured for it; the Dart side sized that
    // box from the same 44-point metric UIKit uses for a standard toolbar.
    container.install(toolbar, fillsContainer: true)
  }

  override func register() {
    ToolbarApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    ToolbarApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: ToolbarProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: ToolbarProperties) {
    // Replacing the items is the one part of this that is not free: it throws
    // away the press state of whatever is under a finger and, from iOS 26, the
    // shared background UIKit draws behind a run of items. The whole struct
    // arrives on every push -- a tint change, a theme change -- so the rebuild
    // is asked for only when the items themselves differ from the last one.
    let rebuild = applied == nil || properties.items != applied?.items
    applied = properties
    if rebuild {
      rebuildItems(properties.items ?? [])
    }
    // `tintColor` is null_resettable, so assigning nil is how UIKit is told to
    // go back to its own default rather than keep the last colour we sent.
    toolbar.tintColor = ColorCodec.color(properties.tintColor)
    // Order matters, and the header says why: `setTranslucent:` reads
    // `barTintColor` to decide what an opaque bar is filled with.
    toolbar.barTintColor = ColorCodec.color(properties.barTintColor)
    toolbar.isTranslucent = properties.translucent ?? true
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    // A toolbar is a horizontal bar: UIKit lays its items out from the
    // trailing side in a right-to-left layout.
    toolbar.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  // MARK: - Items

  /// Builds the bar's `UIBarButtonItem`s from the pushed slots.
  ///
  /// ## How the indices stay honest
  ///
  /// `ToolbarEvents.onItemPressed` promises the index of the tapped item in
  /// the list Dart sent, spacers counted. That index is written onto each
  /// item's `tag` here and read back off the sender, rather than looked up
  /// with `toolbar.items?.firstIndex(of:)`. The lookup would be the thing
  /// free to disagree: `UIToolbar.items` is a copy of what it was given, and
  /// a bar mid-rebuild, or one UIKit has inserted its own item into, no
  /// longer indexes the way the pushed list does. The tag travels with the
  /// item, so it cannot drift from the list it came from.
  private func rebuildItems(_ descriptions: [NativeToolbarItem]) {
    let items: [UIBarButtonItem] = descriptions.enumerated().map { index, description in
      let item = barButtonItem(description)
      item.tag = index
      return item
    }
    // Not animated: the Dart side pushes a settled list, and a fade here
    // would animate a rebuild the user did not ask for.
    toolbar.setItems(items, animated: false)
  }

  private func barButtonItem(_ description: NativeToolbarItem) -> UIBarButtonItem {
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
      return button(description)
    }
  }

  private func button(_ description: NativeToolbarItem) -> UIBarButtonItem {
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
        target: self,
        action: #selector(handleItemPressed(_:)),
        menu: nil
      )
    } else if let image {
      item = UIBarButtonItem(
        image: image, style: .plain, target: self, action: #selector(handleItemPressed(_:)))
      item.title = description.title
    } else {
      item = UIBarButtonItem(
        title: description.title, style: .plain, target: self,
        action: #selector(handleItemPressed(_:)))
    }
    item.style = Self.style(description.style)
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

  @objc private func handleItemPressed(_ sender: UIBarButtonItem) {
    events.onItemPressed(index: Int64(sender.tag)) { _ in }
  }
}
