// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoPageControl` with a real `UIPageControl`.
///
/// There is no macOS twin: AppKit has no page control, and a Mac does not page
/// through content with dots, so the widget paints its own there. See
/// `CupertinoNativeControl.pageControl`.
///
/// `backgroundStyle` and `allowsContinuousInteraction` arrived in iOS 14 and
/// this plugin's floor is iOS 15, so neither needs an availability gate; the
/// indicator-image properties, `progress` and the iOS 16 `direction` are not
/// in the schema, and the reading direction arrives as a semantic content
/// attribute instead, which is what `UIPageControlDirectionNatural` resolves
/// against.
final class NativePageControlView:
  TypedNativeControlPlatformView<PageControlProperties>, PageControlApi
{
  private let control = UIPageControl()

  /// Sends this control's events to the Dart widget that owns it.
  private lazy var events = PageControlEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    control.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
    // Filling rather than centring at the intrinsic size: that size depends on
    // the page count and on the release, and the Dart side sized the box from
    // its own painted dots instead. `UIPageControl` centres its indicators in
    // whatever frame it is given, so the dots land where the painted ones
    // would have, and nothing overhangs the box on a release whose intrinsic
    // width is wider.
    container.install(control, fillsContainer: true)
  }

  override func register() {
    PageControlApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    PageControlApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: PageControlProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: PageControlProperties) {
    // The count goes first: `currentPage` is pinned to 0..numberOfPages-1 as
    // it is assigned, so setting the page against a stale count would clamp it
    // to the old last page.
    if let count = properties.numberOfPages, Int(count) != control.numberOfPages {
      control.numberOfPages = Int(count)
    }
    if let page = properties.currentPage, Int(page) != control.currentPage {
      // Guarded because assigning the page animates the indicator moving, and
      // the push that echoes a user's own tap back carries the value UIKit has
      // already moved to.
      control.currentPage = Int(page)
    }
    if let hidesForSinglePage = properties.hidesForSinglePage {
      control.hidesForSinglePage = hidesForSinglePage
    }
    if let allowsContinuousInteraction = properties.allowsContinuousInteraction {
      control.allowsContinuousInteraction = allowsContinuousInteraction
    }
    switch properties.backgroundStyle {
    case .prominent: control.backgroundStyle = .prominent
    case .minimal: control.backgroundStyle = .minimal
    case .automatic, nil: control.backgroundStyle = .automatic
    }
    control.pageIndicatorTintColor = ColorCodec.color(properties.pageIndicatorColor)
    control.currentPageIndicatorTintColor = ColorCodec.color(
      properties.currentPageIndicatorColor)
    if let enabled = properties.enabled {
      control.isEnabled = enabled
    }
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    control.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  @objc private func handleValueChanged() {
    events.onPageChanged(page: Int64(control.currentPage)) { _ in }
  }
}
