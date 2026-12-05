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
final class NativeSegmentedControlView: NativeControlPlatformView {
  private let control = UISegmentedControl()

  override func build() {
    control.addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
    container.install(control, fillsContainer: true)
  }

  override func apply(properties: [String: Any]) {
    // Rebuilding the segments resets the selection, so the two always travel
    // together and in that order.
    if properties.keys.contains("segments") || properties.keys.contains("fontSize")
      || properties.keys.contains("fontWeight") || properties.keys.contains("foregroundColor")
      || properties.keys.contains("selectedForegroundColor")
      || properties.keys.contains("disabledForegroundColor")
    {
      rebuildSegments()
    }
    if properties.keys.contains("selectedIndex") || properties.keys.contains("segments") {
      applySelection()
    }
    if let momentary = properties.bool("momentary") {
      control.isMomentary = momentary
    }
    if let proportional = properties.bool("proportionalWidth") {
      control.apportionsSegmentWidthsByContent = proportional
    }
    if properties.keys.contains("thumbColor") {
      // The thumb is `selectedSegmentTintColor` on iOS 13 and later; before
      // that the whole control took a single tintColor and there was no
      // separate thumb to colour.
      if #available(iOS 13.0, *) {
        control.selectedSegmentTintColor = properties.color("thumbColor")
      }
    }
    if properties.keys.contains("backgroundColor") {
      control.backgroundColor = properties.color("backgroundColor")
    }
    if properties.keys.contains("brightness") {
      container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
        properties["brightness"])
    }
    if properties.keys.contains("textDirection") {
      control.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
        properties["textDirection"])
    }
  }

  // MARK: - Segments

  private var font: UIFont {
    UIFont.systemFont(
      ofSize: properties.double("fontSize") ?? 13.0,
      weight: SymbolCodec.fontWeight(properties["fontWeight"])
    )
  }

  private func rebuildSegments() {
    control.removeAllSegments()
    guard let segments = properties["segments"] as? [[String: Any]] else { return }
    for (index, segment) in segments.enumerated() {
      if let title = segment.string("title") {
        control.insertSegment(withTitle: title, at: index, animated: false)
      } else if let symbol = segment.string("symbol"),
        let image = UIImage(
          systemName: symbol,
          withConfiguration: UIImage.SymbolConfiguration(font: font))
      {
        control.insertSegment(with: image, at: index, animated: false)
      } else {
        // Dart only sends a segment it could describe, so this is unreachable
        // unless the running OS does not know the symbol. An empty segment
        // keeps the indices — and therefore every selection — correct.
        control.insertSegment(withTitle: "", at: index, animated: false)
      }
      control.setEnabled(segment.bool("enabled") ?? true, forSegmentAt: index)
    }
    applyTitleAttributes()
  }

  private func applyTitleAttributes() {
    var normal: [NSAttributedString.Key: Any] = [.font: font]
    if let color = properties.color("foregroundColor") {
      normal[.foregroundColor] = color
    }
    control.setTitleTextAttributes(normal, for: .normal)

    var selected: [NSAttributedString.Key: Any] = [.font: font]
    if let color = properties.color("selectedForegroundColor") ?? properties.color("foregroundColor")
    {
      selected[.foregroundColor] = color
    }
    control.setTitleTextAttributes(selected, for: .selected)

    if let disabled = properties.color("disabledForegroundColor") {
      control.setTitleTextAttributes([.font: font, .foregroundColor: disabled], for: .disabled)
    }
  }

  private func applySelection() {
    let index = properties.int("selectedIndex") ?? -1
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
    send("onValueChanged", index)
  }
}
