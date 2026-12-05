// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoSlider` with a real `UISlider`.
final class NativeSliderView: NativeControlPlatformView {
  private let slider = UISlider()

  /// The last value reported up, used to suppress duplicate `onChanged` events
  /// when snapping to a division maps several touch positions to one value.
  private var lastReportedValue: Float?

  override func build() {
    slider.isContinuous = true
    slider.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
    slider.addTarget(self, action: #selector(handleTouchDown), for: [.touchDown])
    slider.addTarget(
      self,
      action: #selector(handleTouchUp),
      for: [.touchUpInside, .touchUpOutside, .touchCancel]
    )
    container.install(slider, fillsContainer: true)
  }

  override func apply(properties: [String: Any]) {
    if let min = properties.double("min") {
      slider.minimumValue = Float(min)
    }
    if let max = properties.double("max") {
      slider.maximumValue = Float(max)
    }
    if let value = properties.double("value") {
      let target = Float(value)
      // Do not fight the user's finger: while they are dragging, the Dart side
      // is echoing back the value this control just reported.
      if !slider.isTracking, slider.value != target {
        slider.setValue(target, animated: false)
      }
    }
    if let enabled = properties.bool("enabled") {
      slider.isEnabled = enabled
    }
    if properties.keys.contains("activeColor") {
      slider.minimumTrackTintColor = properties.color("activeColor")
    }
    if properties.keys.contains("thumbColor") {
      slider.thumbTintColor = properties.color("thumbColor")
    }
    if properties.keys.contains("brightness") {
      container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
        properties["brightness"])
    }
    if properties.keys.contains("textDirection") {
      slider.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
        properties["textDirection"])
    }
  }

  /// Snaps `value` to the nearest division, if the slider is discrete.
  ///
  /// `UISlider` is always continuous — unlike `NSSlider`, it has no tick-mark
  /// support — so a `CupertinoSlider` with `divisions` set has to be quantised
  /// here, or the native slider would be smooth where upstream's steps.
  private func snapped(_ value: Float) -> Float {
    guard let divisions = properties.int("divisions"), divisions > 0 else {
      return value
    }
    let span = slider.maximumValue - slider.minimumValue
    guard span > 0 else { return value }
    let step = span / Float(divisions)
    let steps = ((value - slider.minimumValue) / step).rounded()
    return slider.minimumValue + steps * step
  }

  @objc private func handleValueChanged() {
    let value = snapped(slider.value)
    if value != slider.value {
      slider.setValue(value, animated: false)
    }
    guard value != lastReportedValue else { return }
    lastReportedValue = value
    send("onChanged", Double(value))
  }

  @objc private func handleTouchDown() {
    lastReportedValue = slider.value
    send("onChangeStart", Double(slider.value))
  }

  @objc private func handleTouchUp() {
    lastReportedValue = nil
    send("onChangeEnd", Double(slider.value))
  }
}
