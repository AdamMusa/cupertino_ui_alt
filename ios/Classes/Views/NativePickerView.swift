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
final class NativePickerView: TypedNativeControlPlatformView<PickerProperties>, PickerApi,
  UIPickerViewDataSource, UIPickerViewDelegate
{
  private let picker = UIPickerView()

  /// The properties last applied.
  ///
  /// A `UIPickerView` is asked for its row heights and its row titles rather
  /// than told them, so the delegate methods below need the item extent, the
  /// font and the colour at the moment UIKit asks for a row.
  private var current = PickerProperties()

  private var titles: [String] { current.titles ?? [] }

  /// Reports a turn of the wheel to the Dart widget that owns it.
  private lazy var events = PickerEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    picker.dataSource = self
    picker.delegate = self
    container.install(picker, fillsContainer: true)
  }

  override func register() {
    PickerApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    PickerApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: PickerProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: PickerProperties) {
    let previous = current
    current = properties
    // Reloading rebuilds every visible row, which is visible churn, so it is
    // guarded by comparing against what the wheel was last drawn from rather
    // than by asking which properties arrived.
    if (previous.titles ?? []) != titles {
      picker.reloadAllComponents()
      // reloadAllComponents resets the selection to row 0, so it is restored
      // from the authoritative value rather than from what the wheel shows.
      applySelection(animated: false)
    } else if previous.fontSize != properties.fontSize
      || previous.fontWeight != properties.fontWeight
      || previous.foregroundColor != properties.foregroundColor
    {
      // The rows themselves are unchanged, but they are drawn with these, and
      // a UIPickerView only re-asks for a row when it is reloaded.
      picker.reloadAllComponents()
      applySelection(animated: false)
    }
    // Animated, because a change that arrives while the user is not touching
    // the wheel came from the Flutter side — a caller animating the
    // controller, say — and should read as a turn rather than a jump.
    // applySelection does nothing when the wheel is already where it belongs.
    applySelection(animated: true)
    picker.backgroundColor = ColorCodec.color(properties.backgroundColor)
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    picker.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  private func applySelection(animated: Bool) {
    let index = Int(current.selectedIndex ?? 0)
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
    CGFloat(current.itemExtent ?? 32.0)
  }

  func pickerView(
    _ pickerView: UIPickerView,
    attributedTitleForRow row: Int,
    forComponent component: Int
  ) -> NSAttributedString? {
    guard row >= 0, row < titles.count else { return nil }
    var attributes: [NSAttributedString.Key: Any] = [
      .font: UIFont.systemFont(
        ofSize: current.fontSize ?? 21.0,
        weight: SymbolCodec.fontWeight(current.fontWeight)
      )
    ]
    if let color = ColorCodec.color(current.foregroundColor) {
      attributes[.foregroundColor] = color
    }
    return NSAttributedString(string: titles[row], attributes: attributes)
  }

  func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
    events.onSelectedIndexChanged(index: Int64(row)) { _ in }
  }
}
