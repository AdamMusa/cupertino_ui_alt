// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoPicker` with a real `UIPickerView`.
///
/// Single component: a `CupertinoPicker` is one wheel, and a multi-column
/// picker upstream is several of these side by side, each with its own
/// controller. Keeping one component per view preserves that, so a two-column
/// picker is still two independent wheels with two independent selections.
final class NativePickerView: NativeControlPlatformView, UIPickerViewDataSource,
  UIPickerViewDelegate
{
  private let picker = UIPickerView()
  private var titles: [String] = []

  override func build() {
    picker.dataSource = self
    picker.delegate = self
    container.install(picker, fillsContainer: true)
  }

  override func apply(properties: [String: Any]) {
    if properties.keys.contains("titles") {
      titles = properties["titles"] as? [String] ?? []
      picker.reloadAllComponents()
      // reloadAllComponents resets the selection to row 0, so it is restored
      // from the authoritative value rather than from what the wheel shows.
      applySelection(animated: false)
    } else if properties.keys.contains("fontSize") || properties.keys.contains("fontWeight")
      || properties.keys.contains("foregroundColor")
    {
      picker.reloadAllComponents()
      applySelection(animated: false)
    }
    if properties.keys.contains("selectedIndex") {
      // Animated, because a change that arrives while the user is not touching
      // the wheel came from the Flutter side — a caller animating the
      // controller, say — and should read as a turn rather than a jump.
      applySelection(animated: true)
    }
    if properties.keys.contains("backgroundColor") {
      picker.backgroundColor = properties.color("backgroundColor")
    }
    if properties.keys.contains("brightness") {
      container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
        properties["brightness"])
    }
    if properties.keys.contains("textDirection") {
      picker.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
        properties["textDirection"])
    }
  }

  private func applySelection(animated: Bool) {
    let index = properties.int("selectedIndex") ?? 0
    guard index >= 0, index < titles.count else { return }
    guard picker.selectedRow(inComponent: 0) != index else { return }
    picker.selectRow(index, inComponent: 0, animated: animated)
  }

  // MARK: - UIPickerViewDataSource

  func numberOfComponents(in pickerView: UIPickerView) -> Int { 1 }

  func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int {
    titles.count
  }

  // MARK: - UIPickerViewDelegate

  func pickerView(_ pickerView: UIPickerView, rowHeightForComponent component: Int) -> CGFloat {
    // Flutter's itemExtent and UIPickerView's row height are the same measure
    // in the same units, so the wheel keeps upstream's density.
    CGFloat(properties.double("itemExtent") ?? 32.0)
  }

  func pickerView(
    _ pickerView: UIPickerView,
    attributedTitleForRow row: Int,
    forComponent component: Int
  ) -> NSAttributedString? {
    guard row >= 0, row < titles.count else { return nil }
    var attributes: [NSAttributedString.Key: Any] = [
      .font: UIFont.systemFont(
        ofSize: properties.double("fontSize") ?? 21.0,
        weight: SymbolCodec.fontWeight(properties["fontWeight"])
      )
    ]
    if let color = properties.color("foregroundColor") {
      attributes[.foregroundColor] = color
    }
    return NSAttributedString(string: titles[row], attributes: attributes)
  }

  func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
    send("onSelectedIndexChanged", row)
  }
}
