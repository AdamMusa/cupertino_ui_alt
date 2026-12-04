// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoActivityIndicator` with a real `UIActivityIndicatorView`.
final class NativeActivityIndicatorView: NativeControlPlatformView {
  private let indicator = UIActivityIndicatorView(style: .medium)

  override func build() {
    // Upstream's indicator keeps drawing its (dimmed) ticks when
    // animating is false, so the native one must stay visible too.
    indicator.hidesWhenStopped = false
    indicator.isUserInteractionEnabled = false
    container.isUserInteractionEnabled = false
    container.install(indicator)
  }

  override func apply(properties: [String: Any]) {
    if properties.keys.contains("color") {
      indicator.color = properties.color("color")
    }
    if let radius = properties.double("radius"),
      let defaultRadius = properties.double("defaultRadius"), defaultRadius > 0
    {
      // UIActivityIndicatorView has fixed styles (.medium is 20pt across, the
      // same as CupertinoActivityIndicator's default radius of 10) rather than
      // a settable size, so any other radius is reached by scaling the view.
      let scale = CGFloat(radius / defaultRadius)
      indicator.transform =
        scale == 1.0 ? .identity : CGAffineTransform(scaleX: scale, y: scale)
    }
    if let animating = properties.bool("animating") {
      if animating {
        if !indicator.isAnimating { indicator.startAnimating() }
      } else if indicator.isAnimating {
        indicator.stopAnimating()
      }
    }
    if properties.keys.contains("brightness") {
      container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
        properties["brightness"])
    }
  }
}

/// Backs `CupertinoLinearActivityIndicator` with a real `UIProgressView`.
final class NativeLinearActivityIndicatorView: NativeControlPlatformView {
  private let progressView = UIProgressView(progressViewStyle: .bar)

  override func build() {
    progressView.isUserInteractionEnabled = false
    container.isUserInteractionEnabled = false
    // Width fills, height does not: UIProgressView's bar is a fixed 4pt and
    // stretching it with a CGAffineTransform fights the very constraints that
    // make it fill, which leaves the bar at its intrinsic width with no track.
    // The Dart side only routes heights near 4pt here, so centring the bar at
    // its natural height is the faithful result rather than a compromise.
    progressView.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(progressView)
    NSLayoutConstraint.activate([
      progressView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      progressView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
      progressView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
    ])
  }

  override func apply(properties: [String: Any]) {
    if let progress = properties.double("progress") {
      progressView.setProgress(Float(progress), animated: false)
    }
    if properties.keys.contains("color") {
      progressView.progressTintColor = properties.color("color")
    }
    if properties.keys.contains("trackColor") {
      progressView.trackTintColor = properties.color("trackColor")
    }
    if properties.keys.contains("brightness") {
      container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
        properties["brightness"])
    }
  }
}
