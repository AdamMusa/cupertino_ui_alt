// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoActivityIndicator` with a real `UIActivityIndicatorView`.
final class NativeActivityIndicatorView:
  TypedNativeControlPlatformView<ActivityIndicatorProperties>, ActivityIndicatorApi
{
  private let indicator = UIActivityIndicatorView(style: .medium)

  override func build() {
    // Upstream's indicator keeps drawing its (dimmed) ticks when
    // animating is false, so the native one must stay visible too.
    indicator.hidesWhenStopped = false
    indicator.isUserInteractionEnabled = false
    container.isUserInteractionEnabled = false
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
    indicator.color = ColorCodec.color(properties.color)
    if let radius = properties.radius,
      let defaultRadius = properties.defaultRadius, defaultRadius > 0
    {
      // UIActivityIndicatorView has fixed styles (.medium is 20pt across, the
      // same as CupertinoActivityIndicator's default radius of 10) rather than
      // a settable size, so any other radius is reached by scaling the view.
      let scale = CGFloat(radius / defaultRadius)
      indicator.transform =
        scale == 1.0 ? .identity : CGAffineTransform(scaleX: scale, y: scale)
    }
    if let animating = properties.animating {
      if animating {
        if !indicator.isAnimating { indicator.startAnimating() }
      } else if indicator.isAnimating {
        indicator.stopAnimating()
      }
    }
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
  }
}

/// Backs `CupertinoLinearActivityIndicator` with a real `UIProgressView`.
final class NativeLinearActivityIndicatorView:
  TypedNativeControlPlatformView<LinearActivityIndicatorProperties>, LinearActivityIndicatorApi
{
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
      progressView.setProgress(Float(progress), animated: false)
    }
    progressView.progressTintColor = ColorCodec.color(properties.color)
    progressView.trackTintColor = ColorCodec.color(properties.trackColor)
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
  }
}
