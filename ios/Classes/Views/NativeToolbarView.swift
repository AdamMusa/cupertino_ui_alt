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
/// title and an image at once, which is 16 and gated in `ToolbarItemCodec`,
/// where the items are built.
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
    // A bar fills the box Flutter measured for it, and the Dart side sized
    // that box by asking a `UIToolbar` its own intrinsic height through the
    // FFI bridge -- not from a constant. It used to say 44 here, which was a
    // standard toolbar's height through iOS 18 and is four points short of one
    // from iOS 26. See #78 and `cupertino_ui_alt_system_bar_height`.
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

  /// Fills the bar from the pushed slots.
  ///
  /// The items themselves are built by `ToolbarItemCodec`, which the keyboard
  /// accessory bar in `NativeTextFieldView` fills from too -- the index each
  /// item carries in its `tag`, the SF Symbol handling and the iOS 16 gate
  /// included. See that file; an accessory item is this item.
  private func rebuildItems(_ descriptions: [NativeToolbarItem]) {
    // Not animated: the Dart side pushes a settled list, and a fade here
    // would animate a rebuild the user did not ask for.
    toolbar.setItems(
      ToolbarItemCodec.barButtonItems(
        descriptions, target: self, action: #selector(handleItemPressed(_:))),
      animated: false
    )
  }

  @objc private func handleItemPressed(_ sender: UIBarButtonItem) {
    events.onItemPressed(index: Int64(sender.tag)) { _ in }
  }
}
