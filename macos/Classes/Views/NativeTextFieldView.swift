// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoTextField` with a real `NSTextField`, and
/// `CupertinoSearchTextField` with a real `NSSearchField`.
///
/// The field owns the editing: the insertion point, the selection, the system
/// edit menu, the services menu, dictation, Emoji & Symbols, substitutions and
/// the password manager's AutoFill. Flutter keeps the
/// `TextEditingController`, which is told about every edit.
///
/// AppKit splits the field by behaviour rather than by property, so three
/// classes stand behind one Flutter widget: `NSTextField`,
/// `NSSecureTextField` for `obscureText`, and `NSSearchField` for the search
/// variant. Toggling `obscureText` therefore replaces the view, which is the
/// only way to get the real secure field rather than a plain one with its
/// glyphs hidden.
class NativeTextFieldView: NativeControlPlatformView, NSTextFieldDelegate {
  private var field: NSTextField!

  /// Whether this view backs `CupertinoSearchTextField`.
  var isSearchField: Bool { properties.bool("searchStyle") ?? false }

  override func build() {
    install(secure: properties.bool("obscureText") ?? false)
  }

  private func install(secure: Bool) {
    let created: NSTextField
    if isSearchField {
      created = NativeScrollPassthroughSearchField()
    } else if secure {
      created = NativeScrollPassthroughSecureTextField()
    } else {
      created = NativeScrollPassthroughTextField()
    }
    created.delegate = self
    created.target = self
    created.action = #selector(handleAction)
    created.lineBreakMode = .byClipping
    created.usesSingleLineMode = true
    created.cell?.wraps = false
    created.cell?.isScrollable = true
    field = created
    container.install(created, fill: .width)
  }

  override func apply(properties: [String: Any]) {
    if properties.keys.contains("obscureText") {
      let secure = properties.bool("obscureText") ?? false
      let isSecure = field is NSSecureTextField
      if secure != isSecure, !isSearchField {
        // The class is the only thing that makes a secure field secure, so the
        // view is replaced and every property reapplied to the new one.
        install(secure: secure)
        apply(properties: self.properties)
        return
      }
    }
    if properties.keys.contains("fontSize") || properties.keys.contains("fontWeight")
      || properties.keys.contains("foregroundColor") || properties.keys.contains("text")
    {
      applyText()
    }
    if properties.keys.contains("selectionStart") || properties.keys.contains("selectionEnd") {
      applySelection()
    }
    if properties.keys.contains("placeholder") || properties.keys.contains("placeholderColor")
      || properties.keys.contains("placeholderFontSize")
    {
      applyPlaceholder()
    }
    if let enabled = properties.bool("enabled") {
      field.isEnabled = enabled
    }
    if properties.keys.contains("readOnly") || properties.keys.contains("enabled") {
      let enabled = properties.bool("enabled") ?? true
      let readOnly = properties.bool("readOnly") ?? false
      field.isEditable = enabled && !readOnly
      // readOnly still allows selecting and copying, which is what
      // CupertinoTextField.readOnly means.
      field.isSelectable = enabled
    }
    if properties.keys.contains("textAlign") {
      field.alignment = Self.alignment(properties.string("textAlign"))
    }
    if properties.keys.contains("autocorrect") {
      field.isAutomaticTextCompletionEnabled = properties.bool("autocorrect") ?? true
    }
    if properties.keys.contains("autofillHint") {
      field.contentType = Self.contentType(properties.string("autofillHint"))
    }
    if properties.keys.contains("cursorColor") {
      // AppKit draws the insertion point in the field's own insertion-point
      // colour, which lives on the field editor rather than on the field.
      (field.currentEditor() as? NSTextView)?.insertionPointColor =
        properties.color("cursorColor") ?? NSColor.textColor
    }
    if properties.keys.contains("chrome") || properties.keys.contains("backgroundColor")
      || properties.keys.contains("borderColor") || properties.keys.contains("borderWidth")
      || properties.keys.contains("borderRadius")
    {
      applyDecoration()
    }
    if properties.keys.contains("contentInsets") || properties.keys.contains("chrome") {
      (field.cell as? NativePaddedTextFieldCell)?.contentInsets = contentInsets
      field.needsLayout = true
      field.needsDisplay = true
    }
    if properties.keys.contains("brightness") {
      container.appearance = BrightnessCodec.appearance(properties["brightness"])
    }
  }

  override func handle(method: String, arguments: Any?) -> Any?? {
    switch method {
    case "focus":
      if field.window?.firstResponder !== field.currentEditor() {
        field.window?.makeFirstResponder(field)
      }
      return .some(nil)
    case "unfocus":
      if field.window?.firstResponder === field.currentEditor() {
        field.window?.makeFirstResponder(nil)
      }
      return .some(nil)
    default:
      return nil
    }
  }

  // MARK: - Appearance

  private var font: NSFont {
    NSFont.systemFont(
      ofSize: properties.double("fontSize") ?? NSFont.systemFontSize,
      weight: SymbolCodec.fontWeight(properties["fontWeight"])
    )
  }

  private var contentInsets: NSEdgeInsets {
    // A bezeled field insets its own text, so Flutter's padding on top of that
    // would be applied twice. The Flutter box keeps the padding either way —
    // it is what the platform view was sized to — and the bezel decides where
    // the text sits inside it.
    switch properties.string("chrome") {
    case "custom", "none":
      break
    default:
      return NSEdgeInsets()
    }
    guard let insets = properties["contentInsets"] as? [NSNumber], insets.count == 4 else {
      return NSEdgeInsets()
    }
    return NSEdgeInsets(
      top: CGFloat(insets[1].doubleValue),
      left: CGFloat(insets[0].doubleValue),
      bottom: CGFloat(insets[3].doubleValue),
      right: CGFloat(insets[2].doubleValue)
    )
  }

  private func applyText() {
    field.font = font
    field.textColor = properties.color("foregroundColor")
    let text = properties.string("text") ?? ""
    // Assigning the value the field already holds moves the insertion point
    // to the end, so the round trip through the Dart controller must not
    // assign. Same guard as the iOS side, for the same reason.
    guard field.stringValue != text else { return }
    field.stringValue = text
  }

  private func applySelection() {
    guard let editor = field.currentEditor() else { return }
    let length = (field.stringValue as NSString).length
    let start = min(properties.int("selectionStart") ?? length, length)
    let end = min(properties.int("selectionEnd") ?? start, length)
    let range = NSRange(location: min(start, end), length: abs(end - start))
    guard !NSEqualRanges(editor.selectedRange, range) else { return }
    editor.selectedRange = range
  }

  private func applyPlaceholder() {
    guard let placeholder = properties.string("placeholder") else {
      field.placeholderString = nil
      return
    }
    var attributes: [NSAttributedString.Key: Any] = [
      .font: NSFont.systemFont(
        ofSize: properties.double("placeholderFontSize") ?? properties.double("fontSize")
          ?? NSFont.systemFontSize)
    ]
    if let color = properties.color("placeholderColor") {
      attributes[.foregroundColor] = color
    }
    field.placeholderAttributedString = NSAttributedString(
      string: placeholder, attributes: attributes)
  }

  /// Gives the field the box it was asked for.
  ///
  /// `system` is the important case, and the one a `CupertinoTextField` left
  /// alone lands in. Its default decoration is Flutter's *drawing* of the box
  /// AppKit already draws, so the Dart side reports it as the default and the
  /// real bezel is used instead — focus ring, background, inset and all.
  /// Painting that rounded rectangle onto a native field instead would give a
  /// system control wearing a costume: flat, ringless, and frozen at whatever
  /// the imitation was copied from. The bezel follows the OS; the painting
  /// cannot.
  ///
  /// `custom` is for a caller who passed a decoration of their own. They asked
  /// for that box specifically, so the bezel steps aside and theirs is drawn
  /// on the layer.
  private func applyDecoration() {
    // NSSearchField draws its own bezel whatever the widget was handed: it has
    // no way to be told otherwise, and it is what makes it read as a search
    // field rather than as a box with a magnifier in it.
    if field is NSSearchField {
      field.isBordered = false
      field.isBezeled = true
      field.drawsBackground = true
      field.focusRingType = .default
      return
    }
    switch properties.string("chrome") {
    case "custom":
      field.isBezeled = false
      field.isBordered = false
      field.drawsBackground = false
      field.focusRingType = .none
      field.wantsLayer = true
      field.layer?.cornerCurve = .continuous
      let radius = CGFloat(properties.double("borderRadius") ?? 0)
      field.layer?.cornerRadius = radius
      // A BorderSide of width zero is Flutter's hairline — one device pixel,
      // not nothing. A layer border of 0 would draw no outline at all.
      let rawWidth = properties.double("borderWidth")
      let hasBorderColor = properties.color("borderColor") != nil
      let scale = field.window?.backingScaleFactor ?? 2.0
      field.layer?.borderWidth =
        rawWidth == 0
        ? (hasBorderColor ? 1.0 / max(scale, 1.0) : 0)
        : CGFloat(rawWidth ?? 0)
      field.layer?.borderColor = properties.color("borderColor")?.cgColor
      field.layer?.backgroundColor = properties.color("backgroundColor")?.cgColor
      field.layer?.masksToBounds = radius > 0
    case "none":
      field.isBezeled = false
      field.isBordered = false
      field.drawsBackground = false
      field.focusRingType = .none
      field.layer?.borderWidth = 0
      field.layer?.backgroundColor = nil
    default:
      // isBezeled, not isBordered: `isBordered` draws the flat rectangle this
      // control had in the 1990s, while the bezel is the inset, shaded,
      // focus-ringed field a Mac app actually shows. squareBezel is the one
      // a standard text field uses; roundedBezel is the search-style pill.
      field.isBordered = false
      field.isBezeled = true
      field.bezelStyle = .squareBezel
      field.drawsBackground = true
      field.focusRingType = .default
      field.layer?.borderWidth = 0
      field.layer?.backgroundColor = nil
    }
  }

  // MARK: - Events

  @objc private func handleAction() {
    send("onSubmitted", field.stringValue)
  }

  private func reportValue() {
    let text = field.stringValue
    var start = (text as NSString).length
    var end = start
    if let editor = field.currentEditor() {
      start = editor.selectedRange.location
      end = editor.selectedRange.location + editor.selectedRange.length
    }
    send(
      "onChanged",
      ["text": text, "selectionStart": start, "selectionEnd": end] as [String: Any]
    )
  }

  // MARK: - NSTextFieldDelegate

  func controlTextDidChange(_ obj: Notification) {
    enforceLimit()
    reportValue()
  }

  func controlTextDidBeginEditing(_ obj: Notification) {
    send("onFocusChange", true)
    // The insertion-point colour lives on the field editor, which only exists
    // once editing has begun.
    if properties.keys.contains("cursorColor") {
      (field.currentEditor() as? NSTextView)?.insertionPointColor =
        properties.color("cursorColor") ?? NSColor.textColor
    }
  }

  func controlTextDidEndEditing(_ obj: Notification) {
    send("onFocusChange", false)
  }

  /// Trims the text to `maxLength`.
  ///
  /// AppKit has no "should change" hook on `NSTextField`, so the limit is
  /// applied the moment after the edit lands rather than before it. The
  /// insertion point is put back where the user left it.
  private func enforceLimit() {
    guard let limit = properties.int("maxLength"), limit > 0 else { return }
    let text = field.stringValue
    guard text.count > limit else { return }
    let caret = field.currentEditor()?.selectedRange.location
    field.stringValue = String(text.prefix(limit))
    if let editor = field.currentEditor() {
      let length = (field.stringValue as NSString).length
      let location = min(caret ?? length, length)
      editor.selectedRange = NSRange(location: location, length: 0)
    }
  }

  // MARK: - Codecs

  static func alignment(_ raw: String?) -> NSTextAlignment {
    switch raw {
    case "center": return .center
    case "right": return .right
    case "left": return .left
    case "justify": return .justified
    default: return .natural
    }
  }

  static func contentType(_ raw: String?) -> NSTextContentType? {
    // AppKit has far fewer content types than UIKit, and the two it gained
    // later are gated: a Mac on 12 or 13 simply has no way to tell the
    // password manager about a new-password or one-time-code field.
    switch raw {
    case "username": return .username
    case "password": return .password
    case "newPassword":
      if #available(macOS 14.0, *) { return .newPassword }
      return .password
    case "oneTimeCode":
      if #available(macOS 14.0, *) { return .oneTimeCode }
      return nil
    default: return nil
    }
  }
}

/// A cell that honours Flutter's content padding.
///
/// `CupertinoTextField.padding` is part of its layout, so the text inside the
/// native field has to sit where Flutter measured it. `NSTextField` has no
/// padding property; the cell's rects are the only hook.
final class NativePaddedTextFieldCell: NSTextFieldCell {
  var contentInsets = NSEdgeInsets()

  private func inset(_ rect: NSRect) -> NSRect {
    NSRect(
      x: rect.minX + contentInsets.left,
      y: rect.minY + contentInsets.top,
      width: max(0, rect.width - contentInsets.left - contentInsets.right),
      height: max(0, rect.height - contentInsets.top - contentInsets.bottom)
    )
  }

  override func drawingRect(forBounds rect: NSRect) -> NSRect {
    super.drawingRect(forBounds: inset(rect))
  }

  override func titleRect(forBounds rect: NSRect) -> NSRect {
    super.titleRect(forBounds: inset(rect))
  }

  override func edit(
    withFrame rect: NSRect,
    in controlView: NSView,
    editor: NSText,
    delegate: Any?,
    event: NSEvent?
  ) {
    super.edit(
      withFrame: inset(rect), in: controlView, editor: editor, delegate: delegate, event: event)
  }

  override func select(
    withFrame rect: NSRect,
    in controlView: NSView,
    editor: NSText,
    delegate: Any?,
    start: Int,
    length: Int
  ) {
    super.select(
      withFrame: inset(rect), in: controlView, editor: editor, delegate: delegate, start: start,
      length: length)
  }
}

/// The scroll-wheel passthrough every embedded AppKit control needs.
///
/// An AppKit control consumes `scrollWheel:` whether or not it uses the event,
/// which inside a Flutter scroll view means two fingers over the control stop
/// the page. A single-line text field has nothing to scroll vertically, so the
/// event belongs to the page.
private final class NativeScrollPassthroughTextField: NSTextField {
  override class var cellClass: AnyClass? {
    get { NativePaddedTextFieldCell.self }
    set {}
  }

  override func scrollWheel(with event: NSEvent) {
    nextResponder?.scrollWheel(with: event)
  }
}

private final class NativeScrollPassthroughSecureTextField: NSSecureTextField {
  override func scrollWheel(with event: NSEvent) {
    nextResponder?.scrollWheel(with: event)
  }
}

private final class NativeScrollPassthroughSearchField: NSSearchField {
  override func scrollWheel(with event: NSEvent) {
    nextResponder?.scrollWheel(with: event)
  }
}
