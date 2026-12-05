// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoContentUnavailableView` with a real
/// `UIContentUnavailableView`.
///
/// The whole presentation is UIKit's: the symbol's size and weight, the two
/// fonts, the four paddings between the elements, the button's style, the
/// spinner `.loading()` carries, the localised wording `.search()` carries,
/// and how all of it reflows at the larger Dynamic Type sizes and under
/// `accessibilityLargeContentViewer`. None of that is published, which is why
/// a configuration always starts from one of the three factories rather than
/// from fields this package chose.
///
/// `UIContentUnavailableView` is iOS 17. The whole class is annotated rather
/// than the property applications inside it, because there is no older view to
/// degrade to -- the Dart side asks
/// `CupertinoNativeBackend.supportedControls` first, which filters this
/// control out below 17, and the widget paints its own empty state there.
@available(iOS 17.0, *)
final class NativeContentUnavailableView:
  TypedNativeControlPlatformView<ContentUnavailableProperties>, ContentUnavailableApi
{
  /// `UIContentUnavailableView` cannot exist without a configuration:
  /// `init(frame:)`, `init()` and `new` are all NS_UNAVAILABLE and
  /// `init(configuration:)` is the designated initialiser. `build()` runs
  /// before the creation parameters arrive, so the view is born on `.empty()`
  /// and the first `apply` -- which happens before the view is composited --
  /// replaces that with the configuration the Dart side asked for.
  ///
  /// Unlike `UIPasteControl`, whose configuration is fixed at init, this
  /// view's `configuration` is settable, so a later push reconfigures this
  /// same view instead of replacing it.
  private let unavailableView = UIContentUnavailableView(configuration: .empty())

  /// Sends this view's button presses to the Dart widget that owns it.
  private lazy var events = ContentUnavailableEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// What the configuration currently in the view was composed from.
  private var composedFrom: Content?

  override func build() {
    // This view *is* the empty state rather than a control sitting in one: it
    // lays its own content out inside the margins the configuration carries,
    // centred in whatever box it is given. So it takes the whole box Flutter
    // sized for the painted empty state, which is the same tree.
    container.install(unavailableView, fill: .both)
  }

  override func register() {
    ContentUnavailableApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    ContentUnavailableApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: ContentUnavailableProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: ContentUnavailableProperties) {
    let content = Content(properties)
    // Assigning `configuration` rebuilds the view's content, and for
    // `.loading()` that means a fresh `UIActivityIndicatorView` whose
    // rotation starts over. The Dart side already drops a push whose struct
    // has not moved, but a theme or layout-direction change is a push whose
    // struct *has* moved and must not restart the spinner, so only the fields
    // the configuration is composed from are compared here.
    if content != composedFrom {
      composedFrom = content
      // `UIContentUnavailableView.configuration` is the one UIKit property
      // this package writes whose Swift overlay declares it `@MainActor`
      // without `@preconcurrency` -- it comes from the `UIContentView`
      // conformance rather than from the ObjC header -- so a nonisolated
      // method cannot assign it and no override of `apply` can be isolated.
      // The isolation itself holds: platform views are created and their
      // Pigeon messages delivered on the platform thread, which is the main
      // thread, so only the proof is missing.
      MainActor.assumeIsolated {
        unavailableView.configuration = configuration(for: content)
      }
    }
    if let scrollEnabled = properties.scrollEnabled {
      unavailableView.isScrollEnabled = scrollEnabled
    }
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    // `UIContentUnavailableAlignment.natural` means "the leading edge", and
    // which edge that is comes off the view rather than the configuration.
    unavailableView.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  // MARK: - Configuration

  /// The fields a configuration is composed from.
  ///
  /// `UIContentUnavailableConfiguration` is `Hashable`, but comparing two of
  /// them would compare the `UIAction`s on their button properties, and those
  /// are fresh objects on every push -- so the comparison that decides whether
  /// to hand the view a new configuration is made over these fields instead.
  private struct Content: Equatable {
    init(_ properties: ContentUnavailableProperties) {
      preset = properties.preset
      symbol = properties.symbol
      text = properties.text
      secondaryText = properties.secondaryText
      buttonTitle = properties.buttonTitle
      secondaryButtonTitle = properties.secondaryButtonTitle
      alignment = properties.alignment
    }

    let preset: NativeContentUnavailablePreset?
    let symbol: String?
    let text: String?
    let secondaryText: String?
    let buttonTitle: String?
    let secondaryButtonTitle: String?
    let alignment: NativeContentUnavailableAlignment?
  }

  /// Composes a configuration from the preset's own factory.
  ///
  /// `UIContentUnavailableConfiguration` has no `init` at all -- it is
  /// NS_UNAVAILABLE -- and the three factories are not three styles over one
  /// set of defaults: `.loading()` carries a spinner where the others carry an
  /// image, and `.search()` carries the system's own localised "No Results"
  /// wording and its magnifying glass. Starting from the right one is how the
  /// view gets UIKit's metrics rather than this package's guess at them.
  ///
  /// So only the fields the Dart widget actually gave are written here. A null
  /// field leaves whatever the factory put there, and because the
  /// configuration is composed from scratch on each change rather than
  /// mutated, a field the widget *stops* giving goes back to the factory's
  /// value instead of keeping the last one it was pushed.
  private func configuration(for content: Content) -> UIContentUnavailableConfiguration {
    var configuration: UIContentUnavailableConfiguration
    switch content.preset {
    case .loading: configuration = .loading()
    case .search: configuration = .search()
    case .empty, nil: configuration = .empty()
    }
    if let symbol = content.symbol {
      configuration.image = UIImage(systemName: symbol)
    }
    if let text = content.text {
      configuration.text = text
    }
    if let secondaryText = content.secondaryText {
      configuration.secondaryText = secondaryText
    }
    applyButtons(content, to: &configuration)
    switch content.alignment {
    case .center: configuration.alignment = .center
    case .natural: configuration.alignment = .natural
    // The header does not say which alignment a factory configuration starts
    // on, so a widget that named none keeps the factory's rather than being
    // pushed onto a guess.
    case nil: break
    }
    return configuration
  }

  /// Titles the two buttons the configuration already owns, and gives each one
  /// its action.
  ///
  /// `button` and `secondaryButton` are non-optional `UIButtonConfiguration`s
  /// that the factory has already styled, so the title goes onto the one that
  /// is there rather than onto a configuration built here -- which would
  /// replace UIKit's styling with `.plain()` or whatever this file picked. A
  /// configuration with nothing to show draws no button, which is what a null
  /// title means.
  private func applyButtons(
    _ content: Content,
    to configuration: inout UIContentUnavailableConfiguration
  ) {
    if let title = content.buttonTitle {
      configuration.button.title = title
      configuration.buttonProperties.primaryAction = action(title) { [weak self] in
        self?.events.onButtonPressed { _ in }
      }
    }
    if let title = content.secondaryButtonTitle {
      configuration.secondaryButton.title = title
      configuration.secondaryButtonProperties.primaryAction = action(title) { [weak self] in
        self?.events.onSecondaryButtonPressed { _ in }
      }
    }
  }

  /// The one honest way a `UIContentUnavailableConfiguration`'s button gets an
  /// action.
  ///
  /// There is nothing to `addTarget(_:action:for:)` here: the `UIButton` is
  /// made by `UIContentUnavailableView` out of the configuration and is not
  /// exposed, and the `UIButtonConfiguration` the configuration holds carries
  /// no target or selector -- `UIButtonConfiguration` is a description of how
  /// a button looks, not of what it does. What it does lives on the
  /// configuration's `buttonProperties`, whose `primaryAction` is a `UIAction`
  /// UIKit installs on the button it builds. That is this.
  ///
  /// The action carries the button's own title because UIKit takes a button's
  /// title from its primary action when one is set; handing it the title that
  /// is already on the button configuration keeps the two from disagreeing.
  private func action(_ title: String, handler: @escaping () -> Void) -> UIAction {
    UIAction(title: title) { _ in handler() }
  }
}
