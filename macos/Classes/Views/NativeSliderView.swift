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
final class NativeSliderView: NativeControlPlatformView {
  private let slider = NativeScrollPassthroughSlider()
  private var isDragging = false

  override func build() {
    slider.target = self
    slider.action = #selector(handleValueChanged)
    // Report every intermediate value as the knob moves, matching
    // CupertinoSlider's continuous onChanged.
    slider.isContinuous = true
    slider.controlSize = .regular
    container.install(slider, fillsContainer: true)
  }

  override func apply(properties: [String: Any]) {
    if let min = properties.double("min") {
      slider.minValue = min
    }
    if let max = properties.double("max") {
      slider.maxValue = max
    }
    if properties.keys.contains("divisions") {
      if let divisions = properties.int("divisions"), divisions > 0 {
        // NSSlider counts tick marks, not intervals: n divisions is n+1 stops.
        slider.numberOfTickMarks = divisions + 1
        slider.allowsTickMarkValuesOnly = true
      } else {
        slider.numberOfTickMarks = 0
        slider.allowsTickMarkValuesOnly = false
      }
      slider.tickMarkPosition = .below
    }
    if let value = properties.double("value"), !isDragging, slider.doubleValue != value {
      slider.doubleValue = value
    }
    if let enabled = properties.bool("enabled") {
      slider.isEnabled = enabled
    }
    if properties.keys.contains("activeColor"), let color = properties.color("activeColor") {
      // NSSlider has no track tint property; the filled portion follows the
      // control's accent colour, which is settable from macOS 10.14.
      slider.trackFillColor = color
    }
    if properties.keys.contains("brightness") {
      container.appearance = BrightnessCodec.appearance(properties["brightness"])
    }
    if properties.keys.contains("textDirection"),
      let direction = TextDirectionCodec.userInterfaceLayoutDirection(properties["textDirection"])
    {
      slider.userInterfaceLayoutDirection = direction
    }
  }

  @objc private func handleValueChanged() {
    // AppKit reports the whole drag through one action; the current event's
    // phase is what distinguishes the start and end of it.
    let phase = NSApp.currentEvent?.type
    if phase == .leftMouseDown, !isDragging {
      isDragging = true
      send("onChangeStart", slider.doubleValue)
    }
    send("onChanged", slider.doubleValue)
    if phase == .leftMouseUp, isDragging {
      isDragging = false
      send("onChangeEnd", slider.doubleValue)
    }
  }
}
