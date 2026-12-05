// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoSlidingSegmentedControl` and `CupertinoSegmentedControl`
/// with a real `UISegmentedControl`.
///
/// One class for both, because UIKit has one control. iOS 13 replaced the
/// bordered segmented control with the sliding one and left no way to ask for
/// the old look, so `CupertinoSegmentedControl` — named for that look — gets
/// the control iOS actually has. The `style` property still arrives, because
/// AppKit can tell the two apart and macOS uses it.
final class NativeSegmentedControlView:
  TypedNativeControlPlatformView<SegmentedControlProperties>, SegmentedControlApi
{
  private let control = UISegmentedControl()

  /// Sends this control's events to the Dart widget that owns it.
  private lazy var events = SegmentedControlEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The struct last applied, kept only to answer whether the segments
  /// themselves moved. See `needsRebuild(_:)`.
  private var applied: SegmentedControlProperties?

  override func build() {
    control.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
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
    // Rebuilding the segments resets the selection, so the two always travel
    // together and in that order.
    if needsRebuild(properties) {
      rebuildSegments(properties)
    }
    applied = properties
    applySelection(properties)
    if let momentary = properties.momentary {
      control.isMomentary = momentary
    }
    if let proportional = properties.proportionalWidth {
      control.apportionsSegmentWidthsByContent = proportional
    }
    // The thumb is `selectedSegmentTintColor` on iOS 13 and later; before
    // that the whole control took a single tintColor and there was no
    // separate thumb to colour.
    if #available(iOS 13.0, *) {
      control.selectedSegmentTintColor = ColorCodec.color(properties.thumbColor)
    }
    control.backgroundColor = ColorCodec.color(properties.backgroundColor)
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    control.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  // MARK: - Segments

  /// Whether anything the segments are made of has moved.
  ///
  /// The whole struct arrives on every push, and a tap echoes its own
  /// `selectedIndex` straight back, so applying the struct blindly would
  /// remove and re-insert every segment in the middle of the thumb's slide.
  /// Tearing the segments down is the one part of this that is not free, so it
  /// is asked for only when one of its inputs differs from the last push.
  private func needsRebuild(_ properties: SegmentedControlProperties) -> Bool {
    guard let applied else { return true }
    return properties.segments != applied.segments
      || properties.fontSize != applied.fontSize
      || properties.fontWeight != applied.fontWeight
      || properties.foregroundColor != applied.foregroundColor
      || properties.selectedForegroundColor != applied.selectedForegroundColor
      || properties.disabledForegroundColor != applied.disabledForegroundColor
  }

  private func font(_ properties: SegmentedControlProperties) -> UIFont {
    UIFont.systemFont(
      ofSize: properties.fontSize ?? 13.0,
      weight: SymbolCodec.fontWeight(properties.fontWeight)
    )
  }

  private func rebuildSegments(_ properties: SegmentedControlProperties) {
    control.removeAllSegments()
    guard let segments = properties.segments else { return }
    let labelFont = font(properties)
    for (index, segment) in segments.enumerated() {
      if let title = segment.title {
        control.insertSegment(withTitle: title, at: index, animated: false)
      } else if let symbol = segment.symbol,
        let image = UIImage(
          systemName: symbol,
          withConfiguration: UIImage.SymbolConfiguration(font: labelFont))
      {
        control.insertSegment(with: image, at: index, animated: false)
      } else {
        // Dart only sends a segment it could describe, so this is unreachable
        // unless the running OS does not know the symbol. An empty segment
        // keeps the indices — and therefore every selection — correct.
        control.insertSegment(withTitle: "", at: index, animated: false)
      }
      control.setEnabled(segment.enabled ?? true, forSegmentAt: index)
    }
    applyTitleAttributes(properties)
  }

  private func applyTitleAttributes(_ properties: SegmentedControlProperties) {
    let labelFont = font(properties)
    var normal: [NSAttributedString.Key: Any] = [.font: labelFont]
    if let color = ColorCodec.color(properties.foregroundColor) {
      normal[.foregroundColor] = color
    }
    control.setTitleTextAttributes(normal, for: .normal)

    var selected: [NSAttributedString.Key: Any] = [.font: labelFont]
    if let color = ColorCodec.color(properties.selectedForegroundColor)
      ?? ColorCodec.color(properties.foregroundColor)
    {
      selected[.foregroundColor] = color
    }
    control.setTitleTextAttributes(selected, for: .selected)

    if let disabled = ColorCodec.color(properties.disabledForegroundColor) {
      control.setTitleTextAttributes(
        [.font: labelFont, .foregroundColor: disabled], for: .disabled)
    }
  }

  private func applySelection(_ properties: SegmentedControlProperties) {
    let index = properties.selectedIndex.map(Int.init) ?? -1
    let target =
      (index >= 0 && index < control.numberOfSegments) ? index : UISegmentedControl.noSegment
    guard control.selectedSegmentIndex != target else { return }
    control.selectedSegmentIndex = target
  }

  // MARK: - Events

  @objc private func handleValueChanged() {
    let index = control.selectedSegmentIndex
    guard index != UISegmentedControl.noSegment else { return }
    // A momentary control clears its own selection the moment the touch ends,
    // so the index is read here rather than in a later rebuild.
    events.onValueChanged(index: Int64(index)) { _ in }
  }
}
