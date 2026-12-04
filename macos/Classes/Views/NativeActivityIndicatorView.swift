// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoActivityIndicator` with a spinning `NSProgressIndicator`.
final class NativeActivityIndicatorView: NativeControlPlatformView {
  private let indicator = NSProgressIndicator()

  override func build() {
    indicator.style = .spinning
    indicator.isIndeterminate = true
    indicator.isDisplayedWhenStopped = true
    container.install(indicator)
  }

  override func apply(properties: [String: Any]) {
    if properties.keys.contains("color"), let color = properties.color("color") {
      // NSProgressIndicator has no tint property. A content filter is the
      // supported way to recolour it, and is what AppKit apps do.
      indicator.contentFilters = [tintFilter(color)]
    }
    if let radius = properties.double("radius"),
      let defaultRadius = properties.double("defaultRadius"), defaultRadius > 0
    {
      // The spinning style is 32pt at .regular and 16pt at .small; neither is
      // settable directly, so pick the closer one and let the container's
      // centring handle the rest.
      indicator.controlSize = radius / defaultRadius < 0.75 ? .small : .regular
    }
    if let animating = properties.bool("animating") {
      if animating {
        indicator.startAnimation(nil)
      } else {
        indicator.stopAnimation(nil)
      }
    }
    if properties.keys.contains("brightness") {
      container.appearance = BrightnessCodec.appearance(properties["brightness"])
    }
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
final class NativeLinearActivityIndicatorView: NativeControlPlatformView {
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

  override func apply(properties: [String: Any]) {
    if let progress = properties.double("progress") {
      indicator.doubleValue = progress
    }
    if properties.keys.contains("brightness") {
      container.appearance = BrightnessCodec.appearance(properties["brightness"])
    }
  }
}
