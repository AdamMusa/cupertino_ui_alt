// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoActivityIndicator` with a spinning `NSProgressIndicator`.
final class NativeActivityIndicatorView:
  TypedNativeControlPlatformView<ActivityIndicatorProperties>, ActivityIndicatorApi
{
  private let indicator = NSProgressIndicator()

  override func build() {
    indicator.style = .spinning
    indicator.isIndeterminate = true
    indicator.isDisplayedWhenStopped = true
    container.install(indicator)
  }

  override func register() {
    ActivityIndicatorApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    ActivityIndicatorApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: ActivityIndicatorProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: ActivityIndicatorProperties) {
    if let color = ColorCodec.color(properties.color) {
      // NSProgressIndicator has no tint property. A content filter is the
      // supported way to recolour it, and is what AppKit apps do.
      indicator.contentFilters = [tintFilter(color)]
    }
    if let radius = properties.radius,
      let defaultRadius = properties.defaultRadius, defaultRadius > 0
    {
      // The spinning style is 32pt at .regular and 16pt at .small; neither is
      // settable directly, so pick the closer one and let the container's
      // centring handle the rest.
      indicator.controlSize = radius / defaultRadius < 0.75 ? .small : .regular
    }
    if let animating = properties.animating {
      if animating {
        indicator.startAnimation(nil)
      } else {
        indicator.stopAnimation(nil)
      }
    }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
  }

  private func tintFilter(_ color: NSColor) -> CIFilter {
    let filter = CIFilter(name: "CIColorMonochrome")!
    filter.setDefaults()
    filter.setValue(CIColor(color: color), forKey: kCIInputColorKey)
    filter.setValue(1.0, forKey: kCIInputIntensityKey)
    return filter
  }
}

/// Backs `CupertinoLinearActivityIndicator` with a bar `NSProgressIndicator`.
final class NativeLinearActivityIndicatorView:
  TypedNativeControlPlatformView<LinearActivityIndicatorProperties>, LinearActivityIndicatorApi
{
  private let indicator = NSProgressIndicator()

  override func build() {
    indicator.style = .bar
    indicator.isIndeterminate = false
    indicator.minValue = 0.0
    indicator.maxValue = 1.0
    // As on iOS: the bar's height is fixed by the control, so fill the width
    // and centre vertically rather than stretching it.
    indicator.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(indicator)
    NSLayoutConstraint.activate([
      indicator.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      indicator.trailingAnchor.constraint(equalTo: container.trailingAnchor),
      indicator.centerYAnchor.constraint(equalTo: container.centerYAnchor),
    ])
  }

  override func register() {
    LinearActivityIndicatorApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    LinearActivityIndicatorApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: LinearActivityIndicatorProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: LinearActivityIndicatorProperties) {
    if let progress = properties.progress {
      indicator.doubleValue = progress
    }
    // No colour: the bar style of NSProgressIndicator takes its fill from the
    // user's accent colour and offers nothing to set, so `color` and
    // `trackColor` go unread here. They are in the schema for UIProgressView,
    // which does have both.
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
  }
}
