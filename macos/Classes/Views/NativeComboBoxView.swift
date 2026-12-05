// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoComboBox` with a real `NSComboBox`.
///
/// A combo box is a text field that is *also* a list, and AppKit owns both
/// halves of that: the insertion point, the selection, the system edit menu,
/// dictation and the inline completion on the field side, and on the list side
/// the popover's material, its keyboard navigation, its scrolling and the way
/// it opens with the chosen row under the pointer. Flutter keeps the
/// `TextEditingController`, which is told about every edit.
///
/// The two things the control reports are genuinely separate, which is why it
/// is worth a real control rather than a field with a menu bolted on: a value
/// the user typed is not a row, and `indexOfSelectedItem` is -1 for it. So the
/// text and the selection travel as two events and neither is derived from the
/// other.
final class NativeComboBoxView: TypedNativeControlPlatformView<ComboBoxProperties>, ComboBoxApi,
  NSComboBoxDelegate
{
  private let comboBox = NativeScrollPassthroughComboBox(frame: .zero)

  /// Sends this combo box's events to the Dart widget that owns it.
  private lazy var events = ComboBoxEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The titles the list currently holds.
  ///
  /// Reloading the list is the one push on this control that is not free:
  /// `removeAllItems` drops the selection, the rebuild is visible, and a list
  /// the user is holding open would be pulled out from under them. The whole
  /// struct arrives on every push -- the echo of every keystroke included --
  /// so the rows are compared before they are replaced.
  private var installedItems: [String] = []

  /// Whether a pushed struct is being applied right now.
  ///
  /// `selectItemAtIndex:` posts `NSComboBoxSelectionDidChangeNotification`
  /// exactly as a click on a row does, so without this the selection Dart
  /// sent down would come straight back up as a choice the user never made.
  private var isApplying = false

  override func build() {
    comboBox.delegate = self
    // `usesDataSource` stays false, which is its own default. A data source
    // would mean AppKit calling back for every row through a synchronous
    // delegate method, which cannot await Dart -- and the whole list has
    // already crossed the channel. The rows go in with
    // addItemsWithObjectValues: instead.
    comboBox.usesDataSource = false
    comboBox.lineBreakMode = .byClipping
    comboBox.usesSingleLineMode = true
    comboBox.cell?.wraps = false
    comboBox.cell?.isScrollable = true
    // The height is the system's: `intrinsicContentSize` is (-1, 24), so the
    // control takes the Flutter box's width and sits in the middle of its
    // height, as the native text field does. A bezeled field stretched to the
    // box would wear its bezel at the wrong size with its glyphs adrift.
    container.install(comboBox, fill: .width)
  }

  override func register() {
    ComboBoxApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    ComboBoxApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: ComboBoxProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: ComboBoxProperties) {
    isApplying = true
    defer { isApplying = false }
    // This order is the order the side effects demand. `removeAllItems` resets
    // `indexOfSelectedItem` to -1, so the selection has to follow the rows;
    // and both `selectItemAtIndex:` and `deselectItemAtIndex:` write the
    // field's `stringValue`, so the text has to follow the selection. Dart
    // owns the text, so it has the last word.
    applyItems(properties.items ?? [])
    applySelection(Int(properties.selectedIndex ?? -1))
    applyText(properties.text ?? "")
    comboBox.placeholderString = properties.placeholder
    comboBox.completes = properties.completes ?? false
    // Only when Dart named a value: a null field means this widget has no
    // value here, and `numberOfVisibleItems`' own default is not published in
    // the header, so leaving the property alone is the only way to say it.
    if let visible = properties.numberOfVisibleItems {
      comboBox.numberOfVisibleItems = Int(visible)
    }
    comboBox.isButtonBordered = properties.buttonBordered ?? true
    applyBorder(properties.bordered ?? false)
    comboBox.isEnabled = properties.enabled ?? true
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      comboBox.userInterfaceLayoutDirection = direction
    }
  }

  // MARK: - The list

  private func applyItems(_ items: [String]) {
    guard items != installedItems else { return }
    installedItems = items
    // `removeAllItems` drops the selection but leaves `stringValue` alone, so
    // a value the user typed survives a reload. The selection is re-applied
    // by the rest of this push.
    comboBox.removeAllItems()
    comboBox.addItems(withObjectValues: items)
  }

  /// Puts the pushed selection on the control.
  ///
  /// -1 is "no row", which the schema spells out. An index out of range is
  /// treated the same way rather than left to raise.
  private func applySelection(_ index: Int) {
    let current = comboBox.indexOfSelectedItem
    guard index != current else { return }
    if index >= 0, index < comboBox.numberOfItems {
      comboBox.selectItem(at: index)
      return
    }
    guard current >= 0 else { return }
    // `deselectItemAtIndex:` empties the field as a side effect -- the value
    // the row wrote in goes back out with the row -- so the text and the
    // insertion point are put back around it. `applyText` would restore the
    // text on its own, but only after the caret had already jumped to the end,
    // and this runs on the push that carries the user's own keystroke.
    let text = comboBox.stringValue
    let caret = comboBox.currentEditor()?.selectedRange
    comboBox.deselectItem(at: current)
    comboBox.stringValue = text
    if let editor = comboBox.currentEditor(), let caret {
      let length = (comboBox.stringValue as NSString).length
      let location = min(caret.location, length)
      editor.selectedRange = NSRange(
        location: location, length: min(caret.length, length - location))
    }
  }

  // MARK: - The field

  private func applyText(_ text: String) {
    // Assigning the value the field already holds moves the insertion point to
    // the end, so the round trip through the Dart controller must not assign.
    // The comparison is against the field's own text rather than against what
    // this push carried, because every keystroke's echo arrives as a whole
    // struct. Same guard as the native text field, for the same reason:
    // `NSComboBox` inherits `stringValue` from `NSTextField`.
    guard comboBox.stringValue != text else { return }
    comboBox.stringValue = text
  }

  /// Gives the field the box it was asked for.
  ///
  /// `NSCell` treats bordered and bezeled as one choice: assigning either one
  /// clears the other. So writing `isBordered = false` -- which is
  /// `NSComboBox`'s own default, and therefore what nearly every push carries
  /// -- would take the bezel with it, and the control would lose the box that
  /// makes it read as a field at all. The default is expressed as the bezel
  /// rather than as the absence of a border, which is the same state a fresh
  /// `NSComboBox` reports.
  private func applyBorder(_ bordered: Bool) {
    if bordered {
      comboBox.isBordered = true
      return
    }
    guard !comboBox.isBezeled else { return }
    comboBox.isBezeled = true
  }

  // MARK: - NSComboBoxDelegate

  func comboBoxWillPopUp(_ notification: Notification) {
    events.onPopUpChange(open: true) { _ in }
  }

  func comboBoxWillDismiss(_ notification: Notification) {
    events.onPopUpChange(open: false) { _ in }
  }

  func comboBoxSelectionDidChange(_ notification: Notification) {
    guard !isApplying else { return }
    events.onSelected(index: Int64(comboBox.indexOfSelectedItem)) { _ in }
  }

  func controlTextDidChange(_ obj: Notification) {
    events.onChanged(text: comboBox.stringValue) { _ in }
  }

  func controlTextDidEndEditing(_ obj: Notification) {
    events.onSubmitted(text: comboBox.stringValue) { _ in }
  }
}

/// The scroll-wheel passthrough every embedded AppKit control needs.
///
/// An AppKit control consumes `scrollWheel:` whether or not it uses the event,
/// which inside a Flutter scroll view means two fingers over the control stop
/// the page. A combo box's field is a single line and its list is a popover
/// with a scroller of its own, so the event belongs to the page.
private final class NativeScrollPassthroughComboBox: NSComboBox {
  override func scrollWheel(with event: NSEvent) {
    nextResponder?.scrollWheel(with: event)
  }
}
