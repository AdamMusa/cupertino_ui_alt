// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoTextField` with a real `UITextField`, and
/// `CupertinoSearchTextField` with a real `UISearchTextField`.
///
/// The field owns the editing: the caret, the selection, the keyboard, the
/// edit menu, dictation, the magnifier, stylus handwriting, and the AutoFill
/// sheet a password manager offers to `textContentType`. Flutter keeps the
/// `TextEditingController`, which is told about every edit.
///
/// The field also owns the bar above the keyboard: `inputAccessoryItems`
/// becomes a real `UIToolbar` on `inputAccessoryView`, which is the only place
/// that bar can come from. See `applyInputAccessory(_:)`.
///
/// Two guards matter. Setting `text` to the value the field already holds
/// resets the caret to the end, so every write is compared first — that is
/// what makes the round trip through the Dart controller invisible, and it
/// matters more now that the whole struct arrives on every push, this field's
/// own keystrokes echoed back included. And the character limit is enforced
/// here rather than in Dart, because `shouldChangeCharactersIn` has to answer
/// synchronously.
class NativeTextFieldView: TypedNativeControlPlatformView<TextFieldProperties>, TextFieldApi,
  UITextFieldDelegate
{
  /// The field. A subclass overrides this to return a `UISearchTextField`.
  lazy var field: UITextField = makeField()

  /// Creates the concrete field. Overridden by the search variant.
  func makeField() -> UITextField { PaddedTextField() }

  /// Sends this field's events to the Dart widget that owns it.
  private lazy var events = TextFieldEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The character limit, from the last applied struct.
  ///
  /// Held here because `shouldChangeCharactersIn` is asked the moment the user
  /// types, which is not the moment the properties arrived.
  private var maxLength: Int?

  /// Whether the field refuses the keyboard, from the last applied struct.
  /// Held for the same reason: `textFieldShouldBeginEditing` is asked on a tap.
  private var isReadOnly = false

  /// The bar above the keyboard, once a push has asked for one.
  ///
  /// Built on the first push that carries items and then kept for the life of
  /// the view, refilled rather than replaced. `applyInputAccessory(_:)` says
  /// why that distinction is the whole of this.
  private var accessoryBar: UIToolbar?

  /// The slots `accessoryBar` was last filled from, so an unchanged push does
  /// not refill it.
  ///
  /// Nil means no bar is wanted. It needs no "nothing applied yet" flag
  /// alongside it: a push that carries items is never nil, so it can never
  /// compare equal to this before the first fill.
  private var appliedAccessoryItems: [NativeToolbarItem]?

  override func build() {
    field.delegate = self
    field.addTarget(self, action: #selector(handleEditingChanged), for: .editingChanged)
    field.addTarget(self, action: #selector(handleEditingDidBegin), for: .editingDidBegin)
    field.addTarget(self, action: #selector(handleEditingDidEnd), for: .editingDidEnd)
    field.addGestureRecognizer(
      {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        // The field's own gestures must keep working; this only observes.
        tap.cancelsTouchesInView = false
        return tap
      }())
    container.install(field, fill: .width)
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
    isReadOnly = properties.readOnly ?? false
    applyText(properties)
    applySelection(properties)
    applyPlaceholder(properties)
    if let enabled = properties.enabled {
      field.isEnabled = enabled
    }
    field.isSecureTextEntry = properties.obscureText ?? false
    field.keyboardType = Self.keyboardType(properties.keyboardType)
    field.returnKeyType = Self.returnKeyType(properties.textInputAction)
    field.autocapitalizationType = Self.capitalization(properties.textCapitalization)
    let autocorrect = properties.autocorrect ?? true
    field.autocorrectionType = autocorrect ? .yes : .no
    field.spellCheckingType = autocorrect ? .yes : .no
    if #available(iOS 17.0, *) {
      field.inlinePredictionType = (properties.enableSuggestions ?? true) ? .yes : .no
    }
    // Measured: both traits default to `.default` (raw value 0), which leaves
    // the decision to the keyboard, so the field has to be told explicitly --
    // otherwise an `obscureText` or an explicitly disabled field still gets
    // curly quotes. Upstream defaults both to enabled, which is why `true` is
    // the fallback here rather than `.default`.
    field.smartQuotesType = (properties.smartQuotes ?? true) ? .yes : .no
    field.smartDashesType = (properties.smartDashes ?? true) ? .yes : .no
    field.textAlignment = Self.alignment(properties.textAlign)
    field.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
    field.clearButtonMode = Self.clearButtonMode(properties.clearButtonMode)
    // Only dark is forced: `.default` follows the system already, which is
    // what a light keyboard is on a light system.
    field.keyboardAppearance = properties.keyboardAppearance == .dark ? .dark : .default
    applyInputAccessory(properties)
    field.textContentType = Self.contentType(properties.autofillHint)
    field.tintColor = ColorCodec.color(properties.cursorColor)
    applyDecoration(properties)
    (field as? PaddedTextField)?.contentInsets = contentInsets(properties)
    field.setNeedsLayout()
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
  }

  // MARK: - TextFieldApi

  func focus() throws {
    // Only ask when it is not already the first responder: asking again
    // dismisses and re-raises the keyboard, which flickers.
    if !field.isFirstResponder {
      field.becomeFirstResponder()
    }
  }

  func unfocus() throws {
    if field.isFirstResponder {
      field.resignFirstResponder()
    }
  }

  // MARK: - Appearance

  private func font(_ properties: TextFieldProperties) -> UIFont {
    UIFont.systemFont(
      ofSize: properties.fontSize ?? UIFont.systemFontSize,
      weight: SymbolCodec.fontWeight(properties.fontWeight)
    )
  }

  private func contentInsets(_ properties: TextFieldProperties) -> UIEdgeInsets {
    // .roundedRect insets its own text, so Flutter's padding on top of that
    // would be applied twice. The Flutter box keeps the padding either way —
    // it is what the platform view was sized to — and the border style decides
    // where the text sits inside it.
    // A null chrome is the system one: null means the Dart widget named no
    // value, and the system border is what a field left alone wears.
    switch properties.chrome ?? .system {
    case .custom, .plain:
      break
    case .system:
      return .zero
    }
    guard let insets = properties.contentInsets else {
      return .zero
    }
    return insets.uiEdgeInsets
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
    if let kern = properties.letterSpacing {
      field.defaultTextAttributes[.kern] = kern as NSNumber
    }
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
    // was for: assigning the value the field already holds moves the caret to
    // the end, so a push that would change nothing must not assign.
    guard field.text != text else { return }
    field.text = text
  }

  /// Puts the caret and selection where the Dart side says they are.
  ///
  /// Only while the field is editing, and only when the range differs from the
  /// one the field already has: the selection arrives with every push,
  /// including the echo of the user's own typing, and reassigning it would
  /// fight the field's own insertion point.
  private func applySelection(_ properties: TextFieldProperties) {
    guard field.isFirstResponder else { return }
    let text = field.text ?? ""
    let start = properties.selectionStart.map(Int.init) ?? text.count
    let end = properties.selectionEnd.map(Int.init) ?? start
    guard let from = field.position(from: field.beginningOfDocument, offset: start),
      let to = field.position(from: field.beginningOfDocument, offset: end),
      let range = field.textRange(from: from, to: to)
    else { return }
    guard field.selectedTextRange != range else { return }
    field.selectedTextRange = range
  }

  private func applyPlaceholder(_ properties: TextFieldProperties) {
    guard let placeholder = properties.placeholder else {
      field.attributedPlaceholder = nil
      return
    }
    var attributes: [NSAttributedString.Key: Any] = [
      .font: UIFont.systemFont(
        ofSize: properties.placeholderFontSize ?? properties.fontSize ?? UIFont.systemFontSize)
    ]
    if let color = ColorCodec.color(properties.placeholderColor) {
      attributes[.foregroundColor] = color
    }
    field.attributedPlaceholder = NSAttributedString(string: placeholder, attributes: attributes)
  }

  /// Gives the field the box it was asked for.
  ///
  /// `system` is the important case, and the one a `CupertinoTextField` left
  /// alone lands in. Its default decoration is Flutter's *drawing* of the box
  /// `UITextField.borderStyle = .roundedRect` already draws, so the Dart side
  /// reports it as the default and the real one is used instead. That is also
  /// what makes the field pick up whatever the running iOS gives a rounded
  /// text field — the iOS 26 material included — without this package knowing
  /// anything about it. A painted rounded rectangle could never do that.
  ///
  /// `custom` is for a caller who passed a decoration of their own. They asked
  /// for that box specifically, so the system border is turned off and theirs
  /// is drawn on the layer.
  private func applyDecoration(_ properties: TextFieldProperties) {
    // A UISearchTextField draws its own background whatever the widget was
    // handed: it has no way to be told otherwise, and it is what makes it read
    // as a search field rather than as a box with a magnifier in it.
    if field is UISearchTextField {
      field.borderStyle = .roundedRect
      return
    }
    switch properties.chrome ?? .system {
    case .custom:
      field.borderStyle = .none
      field.backgroundColor = ColorCodec.color(properties.backgroundColor)
      field.layer.cornerCurve = .continuous
      field.layer.cornerRadius = CGFloat(properties.borderRadius ?? 0)
      field.layer.borderWidth = Self.borderWidth(
        properties.borderWidth,
        hasColor: properties.borderColor != nil,
        scale: field.window?.screen.scale ?? UIScreen.main.scale
      )
      field.layer.borderColor = ColorCodec.color(properties.borderColor)?.cgColor
      field.clipsToBounds = field.layer.cornerRadius > 0
    case .plain:
      field.borderStyle = .none
      field.backgroundColor = nil
      field.layer.borderWidth = 0
      field.layer.cornerRadius = 0
      field.clipsToBounds = false
    case .system:
      field.borderStyle = .roundedRect
      field.backgroundColor = nil
      field.layer.borderWidth = 0
      field.layer.cornerRadius = 0
      field.clipsToBounds = false
    }
  }

  /// A `BorderSide` of width zero is Flutter's hairline — one device pixel,
  /// not nothing — and `CupertinoTextField`'s default decoration uses exactly
  /// that. A layer border of 0 would draw no outline at all, so the hairline
  /// is restored here in the units the layer wants.
  static func borderWidth(_ raw: Double?, hasColor: Bool, scale: CGFloat) -> CGFloat {
    guard let raw else { return 0 }
    if raw == 0 {
      return hasColor ? 1.0 / max(scale, 1.0) : 0
    }
    return CGFloat(raw)
  }

  // MARK: - The bar above the keyboard

  /// Puts the pushed slots above the keyboard, as a real `UIToolbar` on
  /// `field.inputAccessoryView`.
  ///
  /// The items are built by `ToolbarItemCodec`, the same code that fills a
  /// `CupertinoToolbar`, so an accessory item *is* a toolbar item: the same
  /// SF Symbol handling, the same iOS 16 title-and-image gate, the same
  /// `isEnabled`, the same two spacers, and the same index in its `tag`.
  ///
  /// ## One bar, refilled
  ///
  /// Measured on an iPhone 17e simulator, iOS 27.0: assigning
  /// `inputAccessoryView` while the field is first responder does not change
  /// what is on screen. The new view is stored — the property reads back as
  /// the one just set — but it is never given a window, and the old bar stays
  /// in the keyboard's `UIKeyboardItemContainerView`, until
  /// `reloadInputViews()`. Calling `setItems` on the bar that is *already*
  /// installed, by contrast, takes effect on its own with no reload at all.
  ///
  /// So the bar is built once and refilled, and the keyboard is reloaded only
  /// when `inputAccessoryView` has to change identity: no bar to a bar, or a
  /// bar to no bar. An item that merely changes — a Done that enables, a
  /// counter that counts — never reloads the keyboard.
  ///
  /// ## The height is UIKit's
  ///
  /// `sizeToFit()` is what gives the bar a height, and the height is the whole
  /// of what UIKit takes from the view: it sets the width itself from the
  /// keyboard's, and honours the frame height exactly — measured, a 48-point
  /// bar got a 48-point slot and a 44-point bar a 44-point one. No number is
  /// written here, and 44 would be the wrong one to write: on iOS 27
  /// `UIToolbar.intrinsicContentSize.height` measured 48.
  ///
  /// Nothing sets the bar's appearance either, and that is not an omission.
  /// Measured: with `keyboardAppearance` dark on a light system, UIKit hosts
  /// the bar in a `UITextEffectsWindow` whose trait style is dark, and the bar
  /// resolves `dark` through it untouched. The bar above a dark keyboard is
  /// dark because it is on the keyboard; forcing the Flutter theme's
  /// brightness onto it would be the thing that broke that.
  private func applyInputAccessory(_ properties: TextFieldProperties) {
    guard let descriptions = properties.inputAccessoryItems else {
      appliedAccessoryItems = nil
      // The bar object is kept: a field that loses its accessory and is given
      // one again is an ordinary push, and there is nothing to gain by
      // throwing the toolbar away in between.
      guard field.inputAccessoryView != nil else { return }
      field.inputAccessoryView = nil
      reloadInputViewsIfEditing()
      return
    }
    let bar = accessoryBar ?? UIToolbar()
    accessoryBar = bar
    if descriptions != appliedAccessoryItems {
      appliedAccessoryItems = descriptions
      // Not animated, for the reason `NativeToolbarView` gives: the Dart side
      // pushes a settled list, and a fade would animate a rebuild the user did
      // not ask for.
      bar.setItems(
        ToolbarItemCodec.barButtonItems(
          descriptions, target: self, action: #selector(handleAccessoryItemPressed(_:))),
        animated: false
      )
      // Safe on the installed bar as well as the new one: `sizeThatFits` takes
      // its width from the superview when there is one, so this keeps the
      // keyboard's width rather than collapsing to zero. Measured.
      bar.sizeToFit()
    }
    // `tintColor` is null_resettable, as on `UIToolbar` in the layout:
    // assigning nil is how UIKit is told to go back to its own colour rather
    // than keep the last one we sent.
    bar.tintColor = ColorCodec.color(properties.inputAccessoryTintColor)
    guard field.inputAccessoryView !== bar else { return }
    field.inputAccessoryView = bar
    reloadInputViewsIfEditing()
  }

  /// Makes a change of `inputAccessoryView` visible.
  ///
  /// Only while editing, because off the keyboard there is nothing to reload —
  /// the next `becomeFirstResponder` reads the property as it then stands.
  /// Measured: the reload keeps first-responder status, so the keyboard does
  /// not drop and the caret does not move.
  private func reloadInputViewsIfEditing() {
    guard field.isFirstResponder else { return }
    field.reloadInputViews()
  }

  @objc private func handleAccessoryItemPressed(_ sender: UIBarButtonItem) {
    events.onAccessoryItemPressed(index: Int64(sender.tag)) { _ in }
  }

  // MARK: - Events

  @objc private func handleEditingChanged() {
    reportValue()
  }

  @objc private func handleEditingDidBegin() {
    events.onFocusChange(focused: true) { _ in }
  }

  @objc private func handleEditingDidEnd() {
    events.onFocusChange(focused: false) { _ in }
  }

  @objc private func handleTap() {
    // The tap lands on the native field, so it never reaches Flutter's
    // gesture arena and a GestureDetector around the platform view would not
    // see it. This is the only way CupertinoTextField.onTap can fire here.
    events.onTap { _ in }
  }

  /// Sends the text and the caret up to the Dart controller.
  func reportValue() {
    let text = field.text ?? ""
    var start = text.count
    var end = start
    if let range = field.selectedTextRange {
      start = field.offset(from: field.beginningOfDocument, to: range.start)
      end = field.offset(from: field.beginningOfDocument, to: range.end)
    }
    events.onChanged(
      text: text,
      selectionStart: Int64(start),
      selectionEnd: Int64(end)
    ) { _ in }
  }

  // MARK: - UITextFieldDelegate

  func textField(
    _ textField: UITextField,
    shouldChangeCharactersIn range: NSRange,
    replacementString string: String
  ) -> Bool {
    guard let limit = maxLength, limit > 0 else { return true }
    // Enforced here rather than by a Dart formatter: UIKit needs the answer
    // now, and a formatter that ran a frame later would show the over-long
    // text first. Counted in characters, the same unit
    // LengthLimitingTextInputFormatter uses.
    let current = textField.text ?? ""
    guard let swiftRange = Range(range, in: current) else { return true }
    let proposed = current.replacingCharacters(in: swiftRange, with: string)
    if proposed.count <= limit {
      return true
    }
    // A paste that overruns the limit is truncated rather than dropped, which
    // is what LengthLimitingTextInputFormatter does too.
    let room = limit - (current.count - current[swiftRange].count)
    guard room > 0 else { return false }
    let truncated = String(string.prefix(room))
    textField.text = current.replacingCharacters(in: swiftRange, with: truncated)
    if let caret = textField.position(
      from: textField.beginningOfDocument,
      offset: range.location + truncated.count
    ) {
      textField.selectedTextRange = textField.textRange(from: caret, to: caret)
    }
    reportValue()
    return false
  }

  func textFieldShouldReturn(_ textField: UITextField) -> Bool {
    events.onSubmitted(text: textField.text ?? "") { _ in }
    return true
  }

  func textFieldShouldBeginEditing(_ textField: UITextField) -> Bool {
    // readOnly keeps the text selectable and the field focusable — which is
    // what CupertinoTextField.readOnly means — but refuses the keyboard.
    !isReadOnly
  }

  func textFieldDidChangeSelection(_ textField: UITextField) {
    reportValue()
  }

  // MARK: - Codecs

  static func keyboardType(_ value: NativeKeyboardType?) -> UIKeyboardType {
    switch value {
    case .number: return .decimalPad
    case .phone: return .phonePad
    case .email: return .emailAddress
    case .url: return .URL
    case .visiblePassword: return .asciiCapable
    // A name or a street address asks for no keyboard of its own: what the
    // system does with those is a textContentType's business, and the autofill
    // hint carries that.
    case .text, .name, .streetAddress, nil: return .default
    }
  }

  static func returnKeyType(_ value: NativeTextInputAction?) -> UIReturnKeyType {
    guard let value else { return .default }
    switch value {
    case .go: return .go
    case .search: return .search
    case .send: return .send
    case .next: return .next
    case .done: return .done
    case .continueAction: return .continue
    case .join: return .join
    case .route: return .route
    case .emergencyCall: return .emergencyCall
    // UIReturnKeyType has no counterpart for the rest: `previous` and
    // `newline` are Flutter's own, and noAction and unspecified are the absence
    // of a request, which is what `.default` is.
    case .noAction, .unspecified, .previous, .newline: return .default
    }
  }

  static func capitalization(_ value: NativeTextCapitalization?) -> UITextAutocapitalizationType {
    guard let value else { return .none }
    switch value {
    case .words: return .words
    case .sentences: return .sentences
    case .characters: return .allCharacters
    case .off: return .none
    }
  }

  static func alignment(_ value: NativeTextAlign?) -> NSTextAlignment {
    switch value {
    case .center: return .center
    case .right: return .right
    case .left: return .left
    case .justify: return .justified
    // start and end are resolved against the reading direction, which is what
    // .natural does; the field has already been given Flutter's own direction.
    case .start, .end, nil: return .natural
    }
  }

  static func clearButtonMode(_ value: NativeOverlayVisibilityMode?) -> UITextField.ViewMode {
    switch value {
    case .editing: return .whileEditing
    case .notEditing: return .unlessEditing
    case .always: return .always
    case .never, nil: return .never
    }
  }

  /// The `UITextContentType` for the one hint the Dart side picked.
  ///
  /// `NativeAutofillHint` is a closed set, so this switch is exhaustive and a
  /// case added to the schema stops this file compiling until it is handled
  /// here.
  static func contentType(_ value: NativeAutofillHint?) -> UITextContentType? {
    switch value {
    case .name: return .name
    case .namePrefix: return .namePrefix
    case .givenName: return .givenName
    case .middleName: return .middleName
    case .familyName: return .familyName
    case .nameSuffix: return .nameSuffix
    case .nickname: return .nickname
    case .jobTitle: return .jobTitle
    case .organizationName: return .organizationName
    case .location: return .location
    case .fullStreetAddress: return .fullStreetAddress
    case .streetAddressLine1: return .streetAddressLine1
    case .streetAddressLine2: return .streetAddressLine2
    case .addressCity: return .addressCity
    case .addressState: return .addressState
    case .addressCityAndState: return .addressCityAndState
    case .countryName: return .countryName
    case .postalCode: return .postalCode
    case .telephoneNumber: return .telephoneNumber
    case .email: return .emailAddress
    case .url: return .URL
    case .creditCardNumber: return .creditCardNumber
    case .username: return .username
    case .password: return .password
    case .newPassword: return .newPassword
    case .oneTimeCode: return .oneTimeCode
    case .birthday:
      if #available(iOS 17.0, *) { return .birthdate }
      return nil
    case .birthdayDay:
      if #available(iOS 17.0, *) { return .birthdateDay }
      return nil
    case .birthdayMonth:
      if #available(iOS 17.0, *) { return .birthdateMonth }
      return nil
    case .birthdayYear:
      if #available(iOS 17.0, *) { return .birthdateYear }
      return nil
    case nil: return nil
    }
  }
}

/// Backs `CupertinoSearchTextField` with a real `UISearchTextField`.
///
/// Everything that makes it look and behave like a search field — the
/// magnifier glyph, the rounded fill, the clear button, the token behaviour,
/// and on iOS 26 the search field's own glass — comes with the class. None of
/// it is configured here, which is the point.
final class NativeSearchTextFieldView: NativeTextFieldView {
  override func makeField() -> UITextField { UISearchTextField() }
}

/// A `UITextField` that honours Flutter's content padding.
///
/// `CupertinoTextField.padding` is part of its layout — the default is 7pt all
/// round, and the Flutter box is measured with it — so the text inside the
/// native field has to sit in the same place. `UITextField` has no padding
/// property; the rects are the only hook.
private final class PaddedTextField: UITextField {
  var contentInsets: UIEdgeInsets = .zero

  override func textRect(forBounds bounds: CGRect) -> CGRect {
    super.textRect(forBounds: bounds.inset(by: contentInsets))
  }

  override func editingRect(forBounds bounds: CGRect) -> CGRect {
    super.editingRect(forBounds: bounds.inset(by: contentInsets))
  }

  override func placeholderRect(forBounds bounds: CGRect) -> CGRect {
    super.placeholderRect(forBounds: bounds.inset(by: contentInsets))
  }

  override func clearButtonRect(forBounds bounds: CGRect) -> CGRect {
    super.clearButtonRect(forBounds: bounds.offsetBy(dx: -contentInsets.right, dy: 0))
  }
}
