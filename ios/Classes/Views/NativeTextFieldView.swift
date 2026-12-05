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
/// Two guards matter. Setting `text` to the value the field already holds
/// resets the caret to the end, so every write is compared first — that is
/// what makes the round trip through the Dart controller invisible. And the
/// character limit is enforced here rather than in Dart, because
/// `shouldChangeCharactersIn` has to answer synchronously.
class NativeTextFieldView: NativeControlPlatformView, UITextFieldDelegate {
  /// The field. A subclass overrides this to return a `UISearchTextField`.
  lazy var field: UITextField = makeField()

  /// Creates the concrete field. Overridden by the search variant.
  func makeField() -> UITextField { PaddedTextField() }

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

  override func apply(properties: [String: Any]) {
    if properties.keys.contains("fontSize") || properties.keys.contains("fontWeight")
      || properties.keys.contains("letterSpacing") || properties.keys.contains("foregroundColor")
      || properties.keys.contains("text")
    {
      applyText()
    }
    if properties.keys.contains("selectionStart") || properties.keys.contains("selectionEnd")
      || properties.keys.contains("text")
    {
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
    if properties.keys.contains("obscureText") {
      field.isSecureTextEntry = properties.bool("obscureText") ?? false
    }
    if properties.keys.contains("keyboardType") {
      field.keyboardType = Self.keyboardType(properties.string("keyboardType"))
    }
    if properties.keys.contains("textInputAction") {
      field.returnKeyType = Self.returnKeyType(properties.string("textInputAction"))
    }
    if properties.keys.contains("textCapitalization") {
      field.autocapitalizationType = Self.capitalization(properties.string("textCapitalization"))
    }
    if properties.keys.contains("autocorrect") {
      field.autocorrectionType = (properties.bool("autocorrect") ?? true) ? .yes : .no
      field.spellCheckingType = (properties.bool("autocorrect") ?? true) ? .yes : .no
    }
    if properties.keys.contains("enableSuggestions") {
      if #available(iOS 17.0, *) {
        field.inlinePredictionType =
          (properties.bool("enableSuggestions") ?? true) ? .yes : .no
      }
    }
    if properties.keys.contains("textAlign") {
      field.textAlignment = Self.alignment(properties.string("textAlign"))
    }
    if properties.keys.contains("textDirection") {
      field.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
        properties["textDirection"])
    }
    if properties.keys.contains("clearButtonMode") {
      field.clearButtonMode = Self.clearButtonMode(properties.int("clearButtonMode"))
    }
    if properties.keys.contains("keyboardAppearance") {
      field.keyboardAppearance =
        properties.string("keyboardAppearance") == "dark" ? .dark : .default
    }
    if properties.keys.contains("autofillHint") {
      field.textContentType = Self.contentType(properties.string("autofillHint"))
    }
    if properties.keys.contains("cursorColor") {
      field.tintColor = properties.color("cursorColor")
    }
    if properties.keys.contains("chrome") || properties.keys.contains("backgroundColor")
      || properties.keys.contains("borderColor") || properties.keys.contains("borderWidth")
      || properties.keys.contains("borderRadius")
    {
      applyDecoration()
    }
    if properties.keys.contains("contentInsets") || properties.keys.contains("chrome") {
      (field as? PaddedTextField)?.contentInsets = contentInsets
      field.setNeedsLayout()
    }
    if properties.keys.contains("brightness") {
      container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
        properties["brightness"])
    }
  }

  override func handle(method: String, arguments: Any?) -> Any?? {
    switch method {
    case "focus":
      // Only ask when it is not already the first responder: asking again
      // dismisses and re-raises the keyboard, which flickers.
      if !field.isFirstResponder {
        field.becomeFirstResponder()
      }
      return .some(nil)
    case "unfocus":
      if field.isFirstResponder {
        field.resignFirstResponder()
      }
      return .some(nil)
    default:
      return nil
    }
  }

  // MARK: - Appearance

  private var font: UIFont {
    UIFont.systemFont(
      ofSize: properties.double("fontSize") ?? UIFont.systemFontSize,
      weight: SymbolCodec.fontWeight(properties["fontWeight"])
    )
  }

  private var contentInsets: UIEdgeInsets {
    // .roundedRect insets its own text, so Flutter's padding on top of that
    // would be applied twice. The Flutter box keeps the padding either way —
    // it is what the platform view was sized to — and the border style decides
    // where the text sits inside it.
    switch properties.string("chrome") {
    case "custom", "none":
      break
    default:
      return .zero
    }
    guard let insets = properties["contentInsets"] as? [NSNumber], insets.count == 4 else {
      return .zero
    }
    return UIEdgeInsets(
      top: CGFloat(insets[1].doubleValue),
      left: CGFloat(insets[0].doubleValue),
      bottom: CGFloat(insets[3].doubleValue),
      right: CGFloat(insets[2].doubleValue)
    )
  }

  private func applyText() {
    field.font = font
    field.textColor = properties.color("foregroundColor")
    if let kern = properties.double("letterSpacing") {
      field.defaultTextAttributes[.kern] = kern as NSNumber
    }
    let text = properties.string("text") ?? ""
    // The caret jumps to the end whenever `text` is assigned, so an assignment
    // that would change nothing is skipped. This is what lets every keystroke
    // travel to the Dart controller and back without the caret moving.
    guard field.text != text else { return }
    field.text = text
  }

  private func applySelection() {
    guard field.isFirstResponder else { return }
    let text = field.text ?? ""
    let start = properties.int("selectionStart") ?? text.count
    let end = properties.int("selectionEnd") ?? start
    guard let from = field.position(from: field.beginningOfDocument, offset: start),
      let to = field.position(from: field.beginningOfDocument, offset: end),
      let range = field.textRange(from: from, to: to)
    else { return }
    guard field.selectedTextRange != range else { return }
    field.selectedTextRange = range
  }

  private func applyPlaceholder() {
    guard let placeholder = properties.string("placeholder") else {
      field.attributedPlaceholder = nil
      return
    }
    var attributes: [NSAttributedString.Key: Any] = [
      .font: UIFont.systemFont(
        ofSize: properties.double("placeholderFontSize") ?? properties.double("fontSize")
          ?? UIFont.systemFontSize)
    ]
    if let color = properties.color("placeholderColor") {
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
  private func applyDecoration() {
    // A UISearchTextField draws its own background whatever the widget was
    // handed: it has no way to be told otherwise, and it is what makes it read
    // as a search field rather than as a box with a magnifier in it.
    if field is UISearchTextField {
      field.borderStyle = .roundedRect
      return
    }
    switch properties.string("chrome") {
    case "custom":
      field.borderStyle = .none
      field.backgroundColor = properties.color("backgroundColor")
      field.layer.cornerCurve = .continuous
      field.layer.cornerRadius = CGFloat(properties.double("borderRadius") ?? 0)
      field.layer.borderWidth = Self.borderWidth(
        properties.double("borderWidth"),
        hasColor: properties.color("borderColor") != nil,
        scale: field.window?.screen.scale ?? UIScreen.main.scale
      )
      field.layer.borderColor = properties.color("borderColor")?.cgColor
      field.clipsToBounds = field.layer.cornerRadius > 0
    case "none":
      field.borderStyle = .none
      field.backgroundColor = nil
      field.layer.borderWidth = 0
      field.layer.cornerRadius = 0
      field.clipsToBounds = false
    default:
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

  // MARK: - Events

  @objc private func handleEditingChanged() {
    reportValue()
  }

  @objc private func handleEditingDidBegin() {
    send("onFocusChange", true)
  }

  @objc private func handleEditingDidEnd() {
    send("onFocusChange", false)
  }

  @objc private func handleTap() {
    send("onTap")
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
    send(
      "onChanged",
      ["text": text, "selectionStart": start, "selectionEnd": end] as [String: Any]
    )
  }

  // MARK: - UITextFieldDelegate

  func textField(
    _ textField: UITextField,
    shouldChangeCharactersIn range: NSRange,
    replacementString string: String
  ) -> Bool {
    guard let limit = properties.int("maxLength"), limit > 0 else { return true }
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
    send("onSubmitted", textField.text ?? "")
    return true
  }

  func textFieldShouldBeginEditing(_ textField: UITextField) -> Bool {
    // readOnly keeps the text selectable and the field focusable — which is
    // what CupertinoTextField.readOnly means — but refuses the keyboard.
    !(properties.bool("readOnly") ?? false)
  }

  func textFieldDidChangeSelection(_ textField: UITextField) {
    reportValue()
  }

  // MARK: - Codecs

  static func keyboardType(_ raw: String?) -> UIKeyboardType {
    switch raw {
    case "number": return .decimalPad
    case "phone": return .phonePad
    case "email": return .emailAddress
    case "url": return .URL
    case "visiblePassword": return .asciiCapable
    default: return .default
    }
  }

  static func returnKeyType(_ raw: String?) -> UIReturnKeyType {
    switch raw {
    case "go": return .go
    case "search": return .search
    case "send": return .send
    case "next": return .next
    case "done": return .done
    case "continueAction": return .continue
    case "join": return .join
    case "route": return .route
    case "emergencyCall": return .emergencyCall
    default: return .default
    }
  }

  static func capitalization(_ raw: String?) -> UITextAutocapitalizationType {
    switch raw {
    case "words": return .words
    case "sentences": return .sentences
    case "characters": return .allCharacters
    default: return .none
    }
  }

  static func alignment(_ raw: String?) -> NSTextAlignment {
    switch raw {
    case "center": return .center
    case "right": return .right
    case "end": return .natural
    case "left": return .left
    case "justify": return .justified
    default: return .natural
    }
  }

  static func clearButtonMode(_ raw: Int?) -> UITextField.ViewMode {
    // Matches OverlayVisibilityMode's declaration order.
    switch raw {
    case 1: return .whileEditing
    case 2: return .unlessEditing
    case 3: return .always
    default: return .never
    }
  }

  static func contentType(_ raw: String?) -> UITextContentType? {
    switch raw {
    case "name": return .name
    case "namePrefix": return .namePrefix
    case "givenName": return .givenName
    case "middleName": return .middleName
    case "familyName": return .familyName
    case "nameSuffix": return .nameSuffix
    case "nickname": return .nickname
    case "jobTitle": return .jobTitle
    case "organizationName": return .organizationName
    case "location": return .location
    case "fullStreetAddress": return .fullStreetAddress
    case "streetAddressLine1": return .streetAddressLine1
    case "streetAddressLine2": return .streetAddressLine2
    case "addressCity": return .addressCity
    case "addressState": return .addressState
    case "addressCityAndState": return .addressCityAndState
    case "countryName": return .countryName
    case "postalCode": return .postalCode
    case "telephoneNumber": return .telephoneNumber
    case "email": return .emailAddress
    case "url": return .URL
    case "creditCardNumber": return .creditCardNumber
    case "username": return .username
    case "password": return .password
    case "newPassword": return .newPassword
    case "oneTimeCode": return .oneTimeCode
    case "birthday":
      if #available(iOS 17.0, *) { return .birthdate }
      return nil
    case "birthdayDay":
      if #available(iOS 17.0, *) { return .birthdateDay }
      return nil
    case "birthdayMonth":
      if #available(iOS 17.0, *) { return .birthdateMonth }
      return nil
    case "birthdayYear":
      if #available(iOS 17.0, *) { return .birthdateYear }
      return nil
    default: return nil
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
