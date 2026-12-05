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
///
/// The keyboard accessory bar is the one part of the schema this file
/// deliberately does nothing with, and the end of `apply(_:)` says why.
class NativeTextFieldView: TypedNativeControlPlatformView<TextFieldProperties>, TextFieldApi,
  NSTextFieldDelegate
{
  private var field: NSTextField!

  /// Sends this field's events to the Dart widget that owns it.
  private lazy var events = TextFieldEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The character limit, from the last applied struct.
  ///
  /// Held here because `controlTextDidChange` arrives when the user types,
  /// which is not when the properties arrived.
  private var maxLength: Int?

  /// The insertion-point colour, from the last applied struct.
  ///
  /// Held for a related reason: the colour lives on the field editor, and the
  /// field editor only exists once editing has begun.
  private var cursorColor: NSColor?

  /// Whether the field editor substitutes curly quotes and dashes, from the
  /// last applied struct.
  ///
  /// Held for the same reason as `cursorColor`, and more sharply: these are
  /// not properties of `NSTextField` at all. Measured -- `NSTextField` does
  /// not respond to `isAutomaticQuoteSubstitutionEnabled`; substitution lives
  /// on the field editor, the `NSTextView` that `currentEditor()` returns
  /// while this field is being edited. A window has one field editor shared
  /// by all of its fields, so this is re-applied every time editing begins
  /// rather than once when the field is built.
  private var smartQuotes = true
  private var smartDashes = true

  override func build() {
    // Nothing is built here. Which `NSTextField` subclass this view needs is
    // one of its properties, and properties arrive after `build()`: the field
    // is therefore created by the first `apply(_:)`, which is called with the
    // creation parameters before the view is composited.
  }

  override func register() {
    TextFieldApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    TextFieldApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: TextFieldProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: TextFieldProperties) {
    maxLength = properties.maxLength.map(Int.init)
    cursorColor = ColorCodec.color(properties.cursorColor)
    smartQuotes = properties.smartQuotes ?? true
    smartDashes = properties.smartDashes ?? true
    installIfNeeded(properties)
    applyText(properties)
    applySelection(properties)
    applyPlaceholder(properties)
    let enabled = properties.enabled ?? true
    field.isEnabled = enabled
    field.isEditable = enabled && !(properties.readOnly ?? false)
    // readOnly still allows selecting and copying, which is what
    // CupertinoTextField.readOnly means.
    field.isSelectable = enabled
    field.alignment = Self.alignment(properties.textAlign)
    field.isAutomaticTextCompletionEnabled = properties.autocorrect ?? true
    field.contentType = Self.contentType(properties.autofillHint)
    applyFieldEditorTraits()
    applyDecoration(properties)
    (field.cell as? NativePaddedTextFieldCell)?.contentInsets = contentInsets(properties)
    field.needsLayout = true
    field.needsDisplay = true
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    // `inputAccessoryItems` and `inputAccessoryTintColor` are read nowhere in
    // this file, and that is the whole of the Mac half of them. The property is
    // `UITextField.inputAccessoryView`: the bar above the keyboard. There is no
    // keyboard here for a bar to sit above, and a Mac form puts the same
    // affordances in the window -- a toolbar, or a row of `NSButton`s next to
    // the field -- where the user can reach them without a text field being
    // edited at all. So there is no AppKit counterpart to find, and inventing
    // one (a strip bolted under the field, say) would be this package drawing a
    // control the system does not have, which is the opposite of the point.
    // `CupertinoKeyboardAccessory`'s Dart doc says it is iOS-only for the same
    // reason `CupertinoPageControl` is.
    //
    // Belt and braces: the Dart side does not send either property on macOS, so
    // this comment is here for the reader who greps for the property name, not
    // for a value that arrives.
  }

  // MARK: - TextFieldApi

  func focus() throws {
    if field.window?.firstResponder !== field.currentEditor() {
      field.window?.makeFirstResponder(field)
    }
  }

  func unfocus() throws {
    if field.window?.firstResponder === field.currentEditor() {
      field.window?.makeFirstResponder(nil)
    }
  }

  // MARK: - The field itself

  /// Creates the field, or replaces it when the class it needs has changed.
  ///
  /// The class is the only thing that makes a secure field secure, so turning
  /// `obscureText` on or off means a new view. Every property is then applied
  /// to it by the rest of this push, which is free: the whole struct arrives
  /// each time, where the untyped protocol had to replay a remembered
  /// dictionary onto the new field.
  private func installIfNeeded(_ properties: TextFieldProperties) {
    let search = properties.searchStyle ?? false
    let secure = properties.obscureText ?? false
    if let field {
      // A search field stays one whatever obscureText says: NSSearchField has
      // no secure counterpart.
      let isWanted =
        search
        ? field is NSSearchField
        : !(field is NSSearchField) && secure == (field is NSSecureTextField)
      if isWanted {
        return
      }
    }
    let created: NSTextField
    if search {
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

  // MARK: - Appearance

  private func font(_ properties: TextFieldProperties) -> NSFont {
    NSFont.systemFont(
      ofSize: properties.fontSize ?? NSFont.systemFontSize,
      weight: SymbolCodec.fontWeight(properties.fontWeight)
    )
  }

  private func contentInsets(_ properties: TextFieldProperties) -> NSEdgeInsets {
    // A bezeled field insets its own text, so Flutter's padding on top of that
    // would be applied twice. The Flutter box keeps the padding either way —
    // it is what the platform view was sized to — and the bezel decides where
    // the text sits inside it.
    // A null chrome is the system one: null means the Dart widget named no
    // value, and the bezel is what a field left alone wears.
    switch properties.chrome ?? .system {
    case .custom, .plain:
      break
    case .system:
      return NSEdgeInsets()
    }
    guard let insets = properties.contentInsets else {
      return NSEdgeInsets()
    }
    return insets.nsEdgeInsets
  }

  /// The [TextFieldProperties.textRevision] last applied, so an echo of the
  /// user's own typing can be told from a value the caller assigned.
  ///
  /// Nil until the first push, which is why a nil revision on the wire means
  /// "apply it": a view that has just been created needs the text it was given
  /// whatever the Dart side is counting.
  private var lastAppliedTextRevision: Int64?

  private func applyText(_ properties: TextFieldProperties) {
    field.font = font(properties)
    field.textColor = ColorCodec.color(properties.foregroundColor)
    let text = properties.text ?? ""
    // Apply the caller's text only when the caller changed it. Every
    // keystroke's echo arrives as a whole struct, so the value alone cannot
    // say who asked: during fast typing the echo for 'hell' reaches a field
    // that already holds 'hello75', the two strings differ, and assigning the
    // echo destroys the three characters typed in flight. Measured on an
    // iPhone 17e -- three of seven lost, while the painted field took all
    // seven from the same injection. See #76.
    //
    // The revision is the discriminator. Comparing against the last text
    // *pushed* fails the other way round: a caller re-assigning a value the
    // field once held would read as an echo and be ignored.
    if let revision = properties.textRevision {
      guard revision != lastAppliedTextRevision else { return }
      lastAppliedTextRevision = revision
    }
    // The second guard is the original one, and it is still right for what it
    // was for: assigning the value the field already holds moves the insertion point to
    // the end, so a push that would change nothing must not assign.
    guard field.stringValue != text else { return }
    field.stringValue = text
  }

  /// Puts the insertion point and selection where the Dart side says they are.
  ///
  /// Only while the field is being edited, and only when the range differs
  /// from the one the editor already has: the selection arrives with every
  /// push, the echo of the user's own typing included.
  private func applySelection(_ properties: TextFieldProperties) {
    guard let editor = field.currentEditor() else { return }
    let length = (field.stringValue as NSString).length
    let start = min(properties.selectionStart.map(Int.init) ?? length, length)
    let end = min(properties.selectionEnd.map(Int.init) ?? start, length)
    let range = NSRange(location: min(start, end), length: abs(end - start))
    guard !NSEqualRanges(editor.selectedRange, range) else { return }
    editor.selectedRange = range
  }

  private func applyPlaceholder(_ properties: TextFieldProperties) {
    guard let placeholder = properties.placeholder else {
      field.placeholderString = nil
      return
    }
    var attributes: [NSAttributedString.Key: Any] = [
      .font: NSFont.systemFont(
        ofSize: properties.placeholderFontSize ?? properties.fontSize ?? NSFont.systemFontSize)
    ]
    if let color = ColorCodec.color(properties.placeholderColor) {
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
  private func applyDecoration(_ properties: TextFieldProperties) {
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
    switch properties.chrome ?? .system {
    case .custom:
      field.isBezeled = false
      field.isBordered = false
      field.drawsBackground = false
      field.focusRingType = .none
      field.wantsLayer = true
      field.layer?.cornerCurve = .continuous
      let radius = CGFloat(properties.borderRadius ?? 0)
      field.layer?.cornerRadius = radius
      // A BorderSide of width zero is Flutter's hairline — one device pixel,
      // not nothing. A layer border of 0 would draw no outline at all.
      let rawWidth = properties.borderWidth
      let hasBorderColor = properties.borderColor != nil
      let scale = field.window?.backingScaleFactor ?? 2.0
      field.layer?.borderWidth =
        rawWidth == 0
        ? (hasBorderColor ? 1.0 / max(scale, 1.0) : 0)
        : CGFloat(rawWidth ?? 0)
      field.layer?.borderColor = ColorCodec.color(properties.borderColor)?.cgColor
      field.layer?.backgroundColor = ColorCodec.color(properties.backgroundColor)?.cgColor
      field.layer?.masksToBounds = radius > 0
    case .plain:
      field.isBezeled = false
      field.isBordered = false
      field.drawsBackground = false
      field.focusRingType = .none
      field.layer?.borderWidth = 0
      field.layer?.backgroundColor = nil
    case .system:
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
    events.onSubmitted(text: field.stringValue) { _ in }
  }

  private func reportValue() {
    let text = field.stringValue
    var start = (text as NSString).length
    var end = start
    if let editor = field.currentEditor() {
      start = editor.selectedRange.location
      end = editor.selectedRange.location + editor.selectedRange.length
    }
    events.onChanged(
      text: text,
      selectionStart: Int64(start),
      selectionEnd: Int64(end)
    ) { _ in }
  }

  // MARK: - NSTextFieldDelegate

  func controlTextDidChange(_ obj: Notification) {
    enforceLimit()
    reportValue()
  }

  func controlTextDidBeginEditing(_ obj: Notification) {
    events.onFocusChange(focused: true) { _ in }
    // The field editor only exists once editing has begun, so everything that
    // lives on it has to be set again here.
    applyFieldEditorTraits()
  }

  func controlTextDidEndEditing(_ obj: Notification) {
    events.onFocusChange(focused: false) { _ in }
  }

  /// Applies the properties that live on the field editor rather than on the
  /// field: the insertion-point colour and the substitutions.
  ///
  /// Measured, and the reason this is a method rather than two lines in
  /// `apply`. A freestanding `NSTextView` defaults quote and dash
  /// substitution to **true**; a field editor defaults both to **false**, so
  /// AppKit deliberately leaves single-line fields alone. Upstream defaults
  /// `smartQuotesType` and `smartDashesType` to *enabled*, so without this
  /// the native field both ignored an explicit `disabled` and disagreed with
  /// upstream's own default -- and with the text view behind the same widget
  /// at `maxLines: 2`.
  ///
  /// Text replacement is the user's own substitution table, a system setting
  /// and not one of upstream's properties. A field editor defaults it to
  /// **true**; the text view turns it off, so this turns it off too, for the
  /// same reason: a field that expands the user's abbreviations is not what a
  /// text field does, and the two halves of one widget should not differ.
  ///
  /// One caveat, from the field editor being shared: these settings outlive
  /// this field, and an `NSTextField` in the same window that is not one of
  /// ours would inherit whatever the last of ours left behind. Every field of
  /// ours sets them on `controlTextDidBeginEditing`, so ours never inherit.
  private func applyFieldEditorTraits() {
    guard let editor = field.currentEditor() as? NSTextView else { return }
    editor.insertionPointColor = cursorColor ?? NSColor.textColor
    editor.isAutomaticQuoteSubstitutionEnabled = smartQuotes
    editor.isAutomaticDashSubstitutionEnabled = smartDashes
    editor.isAutomaticTextReplacementEnabled = false
  }

  /// Trims the text to `maxLength`.
  ///
  /// AppKit has no "should change" hook on `NSTextField`, so the limit is
  /// applied the moment after the edit lands rather than before it. The
  /// insertion point is put back where the user left it.
  private func enforceLimit() {
    guard let limit = maxLength, limit > 0 else { return }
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

  static func alignment(_ value: NativeTextAlign?) -> NSTextAlignment {
    switch value {
    case .center: return .center
    case .right: return .right
    case .left: return .left
    case .justify: return .justified
    // start and end are resolved against the reading direction, which is what
    // .natural means.
    case .start, .end, nil: return .natural
    }
  }

  static func contentType(_ value: NativeAutofillHint?) -> NSTextContentType? {
    // AppKit has far fewer content types than UIKit, and the two it gained
    // later are gated: a Mac on 12 or 13 simply has no way to tell the
    // password manager about a new-password or one-time-code field.
    switch value {
    case .username: return .username
    case .password: return .password
    case .newPassword:
      if #available(macOS 14.0, *) { return .newPassword }
      return .password
    case .oneTimeCode:
      if #available(macOS 14.0, *) { return .oneTimeCode }
      return nil
    // AppKit has no NSTextContentType for any of the rest, so the hint is
    // dropped rather than approximated with a neighbouring one.
    case .name, .namePrefix, .givenName, .middleName, .familyName, .nameSuffix, .nickname,
      .jobTitle, .organizationName, .location, .fullStreetAddress, .streetAddressLine1,
      .streetAddressLine2, .addressCity, .addressState, .addressCityAndState, .countryName,
      .postalCode, .telephoneNumber, .email, .url, .creditCardNumber, .birthday, .birthdayDay,
      .birthdayMonth, .birthdayYear, nil:
      return nil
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
