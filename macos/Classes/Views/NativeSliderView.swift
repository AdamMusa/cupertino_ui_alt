// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// An `NSSlider` that leaves the scroll wheel to whatever is scrolling behind
/// it.
///
/// AppKit sliders change their value on a scroll wheel or a trackpad swipe.
/// That is right for a slider sitting in a window, and wrong for one embedded
/// in a Flutter scroll view: two fingers over the slider would silently change
/// the value instead of scrolling the page, and the page could not be scrolled
/// past the slider at all. Handing the event to the next responder sends it up
/// to the `FlutterView`, so the scroll reaches Flutter and the slider only
/// responds to a drag -- which is what the same slider does on iOS.
private final class NativeScrollPassthroughSlider: NSSlider {
  override func scrollWheel(with event: NSEvent) {
    nextResponder?.scrollWheel(with: event)
  }
}

/// Backs `CupertinoSlider` with a real `NSSlider`.
final class NativeSliderView: TypedNativeControlPlatformView<SliderProperties>, SliderApi {
  private let slider = NativeScrollPassthroughSlider()
  private var isDragging = false

  /// Sends this slider's events to the Dart widget that owns it.
  private lazy var events = SliderEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    slider.target = self
    slider.action = #selector(handleValueChanged)
    // Report every intermediate value as the knob moves, matching
    // CupertinoSlider's continuous onChanged.
    slider.isContinuous = true
    slider.controlSize = .regular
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
    // The bounds go on before the value, so the value is clamped against the
    // range it belongs to rather than the previous one.
    if let min = properties.min {
      slider.minValue = min
    }
    if let max = properties.max {
      slider.maxValue = max
    }
    if let divisions = properties.divisions, divisions > 0 {
      // NSSlider counts tick marks, not intervals: n divisions is n+1 stops.
      slider.numberOfTickMarks = Int(divisions) + 1
      slider.allowsTickMarkValuesOnly = true
    } else {
      slider.numberOfTickMarks = 0
      slider.allowsTickMarkValuesOnly = false
    }
    slider.tickMarkPosition = .below
    // Do not fight the user's finger: while they are dragging, the Dart side is
    // echoing back the value this control just reported. A push carries the
    // whole struct, so it arrives on every frame of a drag whenever anything
    // else about the slider moved too, which makes the check against the
    // slider's own value the thing that keeps it quiet.
    if let value = properties.value, !isDragging, slider.doubleValue != value {
      slider.doubleValue = value
    }
    if let enabled = properties.enabled {
      slider.isEnabled = enabled
    }
    if let color = ColorCodec.color(properties.activeColor) {
      // NSSlider has no track tint property; the filled portion follows the
      // control's accent colour, which is settable from macOS 10.14.
      slider.trackFillColor = color
    }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(properties.textDirection) {
      slider.userInterfaceLayoutDirection = direction
    }
  }

  @objc private func handleValueChanged() {
    // AppKit reports the whole drag through one action; the current event's
    // phase is what distinguishes the start and end of it.
    let phase = NSApp.currentEvent?.type
    if phase == .leftMouseDown, !isDragging {
      isDragging = true
      events.onChangeStart(value: slider.doubleValue) { _ in }
    }
    events.onChanged(value: slider.doubleValue) { _ in }
    if phase == .leftMouseUp, isDragging {
      isDragging = false
      events.onChangeEnd(value: slider.doubleValue) { _ in }
    }
  }
}
