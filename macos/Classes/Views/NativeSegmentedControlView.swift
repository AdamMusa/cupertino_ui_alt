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
final class NativeSegmentedControlView:
  TypedNativeControlPlatformView<SegmentedControlProperties>, SegmentedControlApi
{
  private let control = NativeScrollPassthroughSegmentedControl()

  /// Sends this control's events to the Dart widget that owns it.
  private lazy var events = SegmentedControlEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The struct last applied, kept only to answer whether the segments
  /// themselves moved. See `needsRebuild(_:)`.
  private var applied: SegmentedControlProperties?

  override func build() {
    control.target = self
    control.action = #selector(handleValueChanged)
    control.segmentDistribution = .fillEqually
    container.install(control, fillsContainer: true)
  }

  override func register() {
    SegmentedControlApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    SegmentedControlApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: SegmentedControlProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: SegmentedControlProperties) {
    switch properties.style {
    case .bordered: control.segmentStyle = .roundRect
    case .sliding, nil: control.segmentStyle = .automatic
    }
    // Rebuilding the segments resets the selection, so the two always travel
    // together and in that order.
    if needsRebuild(properties) {
      rebuildSegments(properties)
    }
    applied = properties
    applySelection(properties)
    if let momentary = properties.momentary {
      control.trackingMode = momentary ? .momentary : .selectOne
    }
    if let proportional = properties.proportionalWidth {
      control.segmentDistribution = proportional ? .fit : .fillEqually
    }
    control.selectedSegmentBezelColor = ColorCodec.color(properties.thumbColor)
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
  }

  // MARK: - Segments

  /// Whether anything the segments are made of has moved.
  ///
  /// The whole struct arrives on every push, and a click echoes its own
  /// `selectedIndex` straight back, so applying the struct blindly would set
  /// `segmentCount` and every label again on each one. Rebuilding is the one
  /// part of this that is not free — it drops the selection — so it is asked
  /// for only when one of its inputs differs from the last push.
  private func needsRebuild(_ properties: SegmentedControlProperties) -> Bool {
    guard let applied else { return true }
    return properties.segments != applied.segments
      || properties.fontSize != applied.fontSize
      || properties.fontWeight != applied.fontWeight
  }

  private func font(_ properties: SegmentedControlProperties) -> NSFont {
    NSFont.systemFont(
      ofSize: properties.fontSize ?? NSFont.systemFontSize,
      weight: SymbolCodec.fontWeight(properties.fontWeight)
    )
  }

  private func rebuildSegments(_ properties: SegmentedControlProperties) {
    guard let segments = properties.segments else { return }
    control.font = font(properties)
    control.segmentCount = segments.count
    for (index, segment) in segments.enumerated() {
      if let title = segment.title {
        control.setLabel(title, forSegment: index)
        control.setImage(nil, forSegment: index)
      } else if let symbol = segment.symbol {
        control.setLabel("", forSegment: index)
        control.setImage(
          NSImage(systemSymbolName: symbol, accessibilityDescription: nil),
          forSegment: index
        )
        control.setImageScaling(.scaleProportionallyDown, forSegment: index)
      }
      control.setEnabled(segment.enabled ?? true, forSegment: index)
    }
  }

  private func applySelection(_ properties: SegmentedControlProperties) {
    let index = properties.selectedIndex.map(Int.init) ?? -1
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
    events.onValueChanged(index: Int64(index)) { _ in }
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
