// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoSlidingSegmentedControl` and `CupertinoSegmentedControl`
/// with a real `NSSegmentedControl`.
///
/// AppKit, unlike UIKit, still draws both looks: `.automatic` is the rounded
/// control a Mac app normally shows, and `.roundRect` is the bordered one
/// `CupertinoSegmentedControl` is named for. So the `style` property that iOS
/// has to ignore is honoured here.
final class NativeSegmentedControlView: NativeControlPlatformView {
  private let control = NativeScrollPassthroughSegmentedControl()

  override func build() {
    control.target = self
    control.action = #selector(handleValueChanged)
    control.segmentDistribution = .fillEqually
    container.install(control, fillsContainer: true)
  }

  override func apply(properties: [String: Any]) {
    if let style = properties.string("style") {
      control.segmentStyle = style == "bordered" ? .roundRect : .automatic
    }
    if properties.keys.contains("segments") || properties.keys.contains("fontSize")
      || properties.keys.contains("fontWeight")
    {
      rebuildSegments()
    }
    if properties.keys.contains("selectedIndex") || properties.keys.contains("segments") {
      applySelection()
    }
    if let momentary = properties.bool("momentary") {
      control.trackingMode = momentary ? .momentary : .selectOne
    }
    if let proportional = properties.bool("proportionalWidth") {
      control.segmentDistribution = proportional ? .fit : .fillEqually
    }
    if properties.keys.contains("thumbColor") {
      control.selectedSegmentBezelColor = properties.color("thumbColor")
    }
    if properties.keys.contains("brightness") {
      container.appearance = BrightnessCodec.appearance(properties["brightness"])
    }
  }

  // MARK: - Segments

  private var font: NSFont {
    NSFont.systemFont(
      ofSize: properties.double("fontSize") ?? NSFont.systemFontSize,
      weight: SymbolCodec.fontWeight(properties["fontWeight"])
    )
  }

  private func rebuildSegments() {
    guard let segments = properties["segments"] as? [[String: Any]] else { return }
    control.font = font
    control.segmentCount = segments.count
    for (index, segment) in segments.enumerated() {
      if let title = segment.string("title") {
        control.setLabel(title, forSegment: index)
        control.setImage(nil, forSegment: index)
      } else if let symbol = segment.string("symbol") {
        control.setLabel("", forSegment: index)
        control.setImage(
          NSImage(systemSymbolName: symbol, accessibilityDescription: nil),
          forSegment: index
        )
        control.setImageScaling(.scaleProportionallyDown, forSegment: index)
      }
      control.setEnabled(segment.bool("enabled") ?? true, forSegment: index)
    }
  }

  private func applySelection() {
    let index = properties.int("selectedIndex") ?? -1
    // NSSegmentedControl uses -1 for "nothing selected", the same sentinel the
    // Dart side sends for a null groupValue, so this needs no translation
    // beyond the bounds check.
    let target = (index >= 0 && index < control.segmentCount) ? index : -1
    guard control.selectedSegment != target else { return }
    control.selectedSegment = target
  }

  // MARK: - Events

  @objc private func handleValueChanged() {
    let index = control.selectedSegment
    guard index >= 0 else { return }
    send("onValueChanged", index)
  }
}

/// An `NSSegmentedControl` that lets the scroll wheel through.
///
/// AppKit controls consume `scrollWheel:` whether or not they do anything with
/// it, which inside a Flutter scroll view means two fingers over the control
/// stop the page instead of scrolling it. iOS does not behave that way, and
/// neither does the Flutter-painted control, so the event is passed on. Same
/// fix as `NativeScrollPassthroughSlider`, for the same reason.
private final class NativeScrollPassthroughSegmentedControl: NSSegmentedControl {
  override func scrollWheel(with event: NSEvent) {
    nextResponder?.scrollWheel(with: event)
  }
}
