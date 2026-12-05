// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoSlider` with a real `UISlider`.
final class NativeSliderView: TypedNativeControlPlatformView<SliderProperties>, SliderApi {
  private let slider = UISlider()

  /// Sends this slider's events to the Dart widget that owns it.
  private lazy var events = SliderEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The last value reported up, used to suppress duplicate `onChanged` events
  /// when snapping to a division maps several touch positions to one value.
  private var lastReportedValue: Float?

  /// The discrete stops `snapped(_:)` quantises to, from the last applied
  /// struct. Held here because the value arrives with the properties but is
  /// needed later, on a touch.
  private var divisions: Int?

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

  override func register() {
    SliderApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    SliderApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: SliderProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: SliderProperties) {
    divisions = properties.divisions.map { Int($0) }
    // The bounds go on before the value, so the value is clamped against the
    // range it belongs to rather than the previous one.
    if let min = properties.min {
      slider.minimumValue = Float(min)
    }
    if let max = properties.max {
      slider.maximumValue = Float(max)
    }
    if let value = properties.value {
      let target = Float(value)
      // Do not fight the user's finger: while they are dragging, the Dart side
      // is echoing back the value this control just reported. A push carries
      // the whole struct, so this arrives on every frame of a drag whenever
      // anything else about the slider moved too, which makes the check
      // against the control's own value the thing that keeps it quiet.
      if !slider.isTracking, slider.value != target {
        slider.setValue(target, animated: false)
      }
    }
    if let enabled = properties.enabled {
      slider.isEnabled = enabled
    }
    slider.minimumTrackTintColor = ColorCodec.color(properties.activeColor)
    slider.thumbTintColor = ColorCodec.color(properties.thumbColor)
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    slider.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  /// Snaps `value` to the nearest division, if the slider is discrete.
  ///
  /// `UISlider` is always continuous — unlike `NSSlider`, it has no tick-mark
  /// support — so a `CupertinoSlider` with `divisions` set has to be quantised
  /// here, or the native slider would be smooth where upstream's steps.
  private func snapped(_ value: Float) -> Float {
    guard let divisions, divisions > 0 else {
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
    events.onChanged(value: Double(value)) { _ in }
  }

  @objc private func handleTouchDown() {
    lastReportedValue = slider.value
    events.onChangeStart(value: Double(slider.value)) { _ in }
  }

  @objc private func handleTouchUp() {
    lastReportedValue = nil
    events.onChangeEnd(value: Double(slider.value)) { _ in }
  }
}
