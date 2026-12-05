// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs a multiline `CupertinoTextField` with a real `UITextView`.
///
/// The sibling of `NativeTextFieldView`, and deliberately shaped like it: the
/// guards on the text and the selection, the focus plumbing and the character
/// limit are that file's arrangement rather than a second one. What differs is
/// only what a text view genuinely does differently.
///
/// ## The placeholder is ours
///
/// `UITextView` has no placeholder — measured, and the reason there is a label
/// here at all: `tv.placeholder` does not compile against any iOS SDK. So a
/// `UILabel` is pinned to the text container's own origin and hidden the
/// moment there is text. That origin is not the view's: measured on iOS 18.0
/// and iOS 27.0 simulators, a bare `UITextView` has
/// `textContainerInset == (8, 0, 8, 0)` and
/// `textContainer.lineFragmentPadding == 5`, so the first glyph of an
/// untouched text view lands at (5, 8) and not at (0, 0). This file replaces
/// both with Flutter's own padding — see `applyMetrics` — and the label is
/// positioned from whatever the live values are rather than from a constant,
/// so it stays correct either way.
///
/// ## Return is a line break
///
/// Which is the whole point of a multiline field. `TextViewEvents.onSubmitted`
/// is therefore sent only where `textInputAction` names something that is not
/// a newline, and there the newline is swallowed rather than inserted *and*
/// reported. The interception is `textView(_:shouldChangeTextIn:
/// replacementText:)`, which UIKit calls with exactly `"\n"` for the Return
/// key; returning false is what keeps the break out of the text.
///
/// ## TextKit 2 is left alone
///
/// Measured: a `UITextView` created in code is a TextKit 2 view on iOS 16 and
/// later, and reading its `layoutManager` silently downgrades it to TextKit 1
/// — `textLayoutManager` goes from non-nil to nil on that one access. Nothing
/// here reads it. The content height comes from `sizeThatFits`, which works on
/// either and leaves the view as it found it.
class NativeTextViewView: TypedNativeControlPlatformView<TextViewProperties>, TextViewApi,
  UITextViewDelegate
{
  /// The text view, with the placeholder label it carries.
  private let textView = PlaceholderTextView(frame: .zero, textContainer: nil)

  /// Sends this view's events to the Dart widget that owns it.
  private lazy var events = TextViewEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The character limit, from the last applied struct.
  ///
  /// Held here because `shouldChangeTextIn` is asked the moment the user
  /// types, which is not the moment the properties arrived.
  private var maxLength: Int?

  /// Whether the Return key submits rather than inserting a line break, from
  /// the last applied struct. Held for the same reason.
  private var submitsOnReturn = false

  /// The last height sent through `onContentHeightChanged`, so an unchanged
  /// measurement does not cross the channel on every edit and every layout
  /// pass -- and, more to the point, does not send Dart into a rebuild that
  /// lays this view out again.
  private var reportedHeight: CGFloat?

  override func build() {
    textView.delegate = self
    textView.didLayout = { [weak self] in self?.reportContentHeight() }
    textView.addGestureRecognizer(
      {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        // The view's own gestures must keep working; this only observes.
        tap.cancelsTouchesInView = false
        return tap
      }())
    // The box is the composed multiline field's, laid out underneath by
    // NativeMeasuredView, and the text view fills it. Measured, and the reason
    // for the two priorities: a scrolling UITextView has no intrinsic size at
    // all -- (-1, -1), the same as NSTextView -- but one with
    // `isScrollEnabled` false grows one (50 x 77 for three lines) and defends
    // it at the default compression resistance of 750. The container's fill
    // constraints are required, so a box shorter than the text would be an
    // unsatisfiable layout reported in the log every frame. Flutter's box
    // wins; the text view clips, which is what `scrollEnabled: false` means.
    textView.setContentHuggingPriority(.defaultLow, for: .vertical)
    textView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
    container.install(textView, fill: .both)
  }

  override func register() {
    TextViewApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    TextViewApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: TextViewProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: TextViewProperties) {
    maxLength = properties.maxLength.map(Int.init)
    submitsOnReturn = Self.submits(properties.textInputAction)
    applyMetrics(properties)
    applyText(properties)
    applySelection(properties)
    applyPlaceholder(properties)
    applyEditability(properties)
    applyInputTraits(properties)
    applyScrolling(properties)
    textView.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
    textView.tintColor = ColorCodec.color(properties.cursorColor)
    applyDecoration(properties)
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    textView.setNeedsLayout()
    reportContentHeight()
  }

  // MARK: - TextViewApi

  func focus() throws {
    // Only ask when it is not already the first responder: asking again
    // dismisses and re-raises the keyboard, which flickers.
    if !textView.isFirstResponder {
      textView.becomeFirstResponder()
    }
  }

  func unfocus() throws {
    if textView.isFirstResponder {
      textView.resignFirstResponder()
    }
  }

  // MARK: - Metrics

  /// Puts the text where Flutter measured it.
  ///
  /// `CupertinoTextField.padding` is part of its layout -- the default is 7pt
  /// all round, and the Flutter box was measured with it -- so the first glyph
  /// has to land at that inset and nowhere else. A `UITextView` left alone
  /// would put it at (5, 8): measured, `textContainerInset` is
  /// `(8, 0, 8, 0)` and `lineFragmentPadding` is 5 on both an iOS 18.0 and an
  /// iOS 27.0 simulator. Both are replaced here, the padding becoming the
  /// container's own inset rather than a margin around the view, so the text
  /// still wraps at the full width Flutter gave it.
  private func applyMetrics(_ properties: TextViewProperties) {
    textView.textContainerInset = properties.contentInsets?.uiEdgeInsets ?? .zero
    textView.textContainer.lineFragmentPadding = 0
  }

  // MARK: - Appearance

  private func font(_ properties: TextViewProperties) -> UIFont {
    font(properties, size: properties.fontSize)
  }

  /// The same font at a named size, for the placeholder label.
  private func font(_ properties: TextViewProperties, size: Double?) -> UIFont {
    UIFont.systemFont(
      ofSize: size ?? UIFont.systemFontSize,
      weight: SymbolCodec.fontWeight(properties.fontWeight)
    )
  }

  /// The paragraph style the caller's `TextStyle.height` asks for, or nil.
  ///
  /// A text field has one line and no use for this; a text view has many, and
  /// a caller who set `height: 1.5` on a multiline field means it. The
  /// alignment goes in too, because a paragraph style overrides
  /// `textAlignment` once there is one.
  private func paragraphStyle(_ properties: TextViewProperties) -> NSParagraphStyle? {
    guard let lineHeight = properties.lineHeight else { return nil }
    let style = NSMutableParagraphStyle()
    style.alignment = Self.alignment(properties.textAlign)
    style.lineHeightMultiple = CGFloat(lineHeight)
    return style
  }

  private func applyText(_ properties: TextViewProperties) {
    let font = self.font(properties)
    let color = ColorCodec.color(properties.foregroundColor) ?? UIColor.label
    var attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    let paragraph = paragraphStyle(properties)
    if let kern = properties.letterSpacing {
      attributes[.kern] = kern as NSNumber
    }
    if let paragraph {
      attributes[.paragraphStyle] = paragraph
    }
    // `font` and `textColor` apply to the whole view, so they are set as
    // properties and reach text that is already there. Kerning and the line
    // height have no such property: they are run attributes, which is why the
    // typing attributes carry them for what the user types next and the
    // assignment below carries them for text that arrives from Dart.
    textView.typingAttributes = attributes
    textView.font = font
    textView.textColor = color
    textView.textAlignment = Self.alignment(properties.textAlign)
    let text = properties.text ?? ""
    // The caret jumps to the end whenever the text is assigned, so an
    // assignment that would change nothing is skipped. The comparison is
    // against the text the view holds, not against whether this push carried a
    // new value: every keystroke's echo arrives as a whole struct. Same guard
    // as the single-line field, for the same reason.
    guard textView.text != text else { return }
    if properties.letterSpacing == nil, paragraph == nil {
      textView.text = text
    } else {
      textView.attributedText = NSAttributedString(string: text, attributes: attributes)
    }
    updatePlaceholderVisibility()
  }

  /// Puts the caret and selection where the Dart side says they are.
  ///
  /// Only while the view is editing, and only when the range differs from the
  /// one it already has: the selection arrives with every push, including the
  /// echo of the user's own typing, and reassigning it would fight the view's
  /// own insertion point.
  ///
  /// `selectedRange` rather than the `UITextPosition` arithmetic the
  /// single-line field uses, because an `NSRange` is already in the UTF-16
  /// units a Dart `String` is indexed in, and the offsets on the wire came
  /// from a `TextSelection`.
  private func applySelection(_ properties: TextViewProperties) {
    guard textView.isFirstResponder else { return }
    let length = (textView.text as NSString?)?.length ?? 0
    let start = min(properties.selectionStart.map(Int.init) ?? length, length)
    let end = min(properties.selectionEnd.map(Int.init) ?? start, length)
    let range = NSRange(location: min(start, end), length: abs(end - start))
    guard !NSEqualRanges(textView.selectedRange, range) else { return }
    textView.selectedRange = range
  }

  /// The one part of this control drawn by this package rather than by the
  /// system.
  ///
  /// The label takes `placeholderFontSize` where the caller named one and the
  /// text's own size otherwise, so a `placeholderStyle` that only sets a
  /// colour still lines the hint up with the text that replaces it.
  private func applyPlaceholder(_ properties: TextViewProperties) {
    let label = textView.placeholderLabel
    label.text = properties.placeholder
    label.font = font(
      properties, size: properties.placeholderFontSize ?? properties.fontSize)
    label.textColor = ColorCodec.color(properties.placeholderColor) ?? UIColor.placeholderText
    label.textAlignment = Self.alignment(properties.textAlign)
    updatePlaceholderVisibility()
    textView.setNeedsLayout()
  }

  private func updatePlaceholderVisibility() {
    let hasPlaceholder = !(textView.placeholderLabel.text ?? "").isEmpty
    textView.placeholderLabel.isHidden = !hasPlaceholder || !textView.text.isEmpty
  }

  private func applyEditability(_ properties: TextViewProperties) {
    let enabled = properties.enabled ?? true
    // `readOnly` still allows selecting and copying, which is what
    // CupertinoTextField.readOnly means. A UITextView has `isEditable`, so
    // unlike the single-line field there is no need to refuse the keyboard
    // from a delegate callback: a non-editable view never raises one.
    textView.isEditable = enabled && !(properties.readOnly ?? false)
    textView.isSelectable = enabled
  }

  /// The keyboard, and the substitutions that must not happen.
  ///
  /// Measured on an iOS 18.0 simulator: `allowsEditingTextAttributes` is
  /// already false and `dataDetectorTypes` already empty on a fresh
  /// `UITextView`, unlike `NSTextView.isRichText` on the macOS side. Both are
  /// still set, because a default that happens to be right is not the same as
  /// a decision -- a `CupertinoTextField` holds plain text whatever its
  /// `maxLines` says.
  ///
  /// The smart substitutions are turned off outright. Their default is
  /// `.default`, which lets the system decide and means curly quotes and em
  /// dashes in practice. Upstream's `EditableText` does none of that: it would
  /// put characters in the `TextEditingController` that the user never typed
  /// and that no `inputFormatter` asked for. The single-line
  /// `NativeTextFieldView` does not do this yet and arguably should.
  private func applyInputTraits(_ properties: TextViewProperties) {
    textView.allowsEditingTextAttributes = false
    textView.dataDetectorTypes = []
    textView.keyboardType = Self.keyboardType(properties.keyboardType)
    textView.returnKeyType = Self.returnKeyType(properties.textInputAction)
    textView.autocapitalizationType = Self.capitalization(properties.textCapitalization)
    let autocorrect = properties.autocorrect ?? true
    textView.autocorrectionType = autocorrect ? .yes : .no
    textView.spellCheckingType = autocorrect ? .yes : .no
    // Carried from the caller rather than forced off. Upstream's own defaults
    // for `smartQuotesType` and `smartDashesType` are *enabled*, so turning
    // them off here would make `maxLines: 2` quietly disagree with
    // `maxLines: 1` on the same widget, and with what the caller asked for.
    textView.smartQuotesType = (properties.smartQuotes ?? true) ? .yes : .no
    textView.smartDashesType = (properties.smartDashes ?? true) ? .yes : .no
    // Smart insert/delete is the space-fixing-up behaviour around a paste,
    // which upstream has no property for and does not do.
    textView.smartInsertDeleteType = .no
    if #available(iOS 17.0, *) {
      textView.inlinePredictionType = (properties.enableSuggestions ?? true) ? .yes : .no
    }
    // Only dark is forced: `.default` follows the system already, which is
    // what a light keyboard is on a light system.
    textView.keyboardAppearance = properties.keyboardAppearance == .dark ? .dark : .default
  }

  /// Whether the view scrolls its own content.
  ///
  /// Two conditions, both necessary. The caller may have asked for no
  /// scrolling at all -- `scrollEnabled: false` is a view that shows what fits
  /// and no more, which is what a `maxLines: null` field inside a scrolling
  /// parent wants, and two scrollers nested in each other is the bug that
  /// avoids. And the box itself may be incapable of being too short: with no
  /// `maxLines` and no `expands`, the composed form laid out underneath grows
  /// with the text, so the content can never overflow. A `UITextView` is a
  /// `UIScrollView`, and one whose pan recogniser is live claims the drag from
  /// the Flutter scroll view around it even when it has nothing to scroll --
  /// which is exactly the case this rules out. This is the only thing
  /// `maxLines` is read for natively; nothing here computes a height from it.
  private func applyScrolling(_ properties: TextViewProperties) {
    let boxCanClip = properties.maxLines != nil || (properties.expands ?? false)
    let scrolls = (properties.scrollEnabled ?? true) && boxCanClip
    textView.isScrollEnabled = scrolls
    textView.showsVerticalScrollIndicator = scrolls
    textView.alwaysBounceVertical = false
  }

  /// Gives the view the box it was asked for.
  ///
  /// Unlike the single-line field, `system` is not a case of its own here, and
  /// that is a measurement rather than an oversight: `UITextField` has
  /// `borderStyle = .roundedRect`, and **`UITextView` has no `borderStyle` at
  /// all**. iOS ships no system box for a multiline editor -- a native app
  /// draws its own -- so there is nothing to defer to, and the widget's own
  /// decoration is what gets drawn in both the `system` and the `custom` case.
  /// For a `CupertinoTextField` that kept its default decoration, those values
  /// *are* the box upstream would have painted, so the result is the same
  /// rectangle in the same place.
  ///
  /// `plain` is the borderless field, and it has one job beyond clearing the
  /// layer: measured, a fresh `UITextView`'s `backgroundColor` is
  /// `systemBackgroundColor`, which is opaque. A borderless field that kept it
  /// would be a white (or black) slab over whatever Flutter painted behind it.
  private func applyDecoration(_ properties: TextViewProperties) {
    switch properties.chrome ?? .system {
    case .plain:
      textView.backgroundColor = ColorCodec.color(properties.backgroundColor)
      textView.layer.borderWidth = 0
      textView.layer.cornerRadius = 0
      textView.clipsToBounds = false
    case .system, .custom:
      textView.backgroundColor = ColorCodec.color(properties.backgroundColor)
      textView.layer.cornerCurve = .continuous
      textView.layer.cornerRadius = CGFloat(properties.borderRadius ?? 0)
      textView.layer.borderWidth = NativeTextFieldView.borderWidth(
        properties.borderWidth,
        hasColor: properties.borderColor != nil,
        scale: textView.window?.screen.scale ?? UIScreen.main.scale
      )
      textView.layer.borderColor = ColorCodec.color(properties.borderColor)?.cgColor
      textView.clipsToBounds = true
    }
  }

  // MARK: - Measuring

  /// Tells Dart how tall the laid-out text is.
  ///
  /// `sizeThatFits` at the view's own width, which is the API that works for
  /// both TextKit 1 and TextKit 2 and leaves the view on whichever it was
  /// already using. Measured on an iOS 18.0 simulator: the height it returns
  /// **includes** `textContainerInset` -- one line of system 17 is 36.33 at
  /// the default 8/8 inset and 60.33 at a 20/20 one, a difference of exactly
  /// twice the change -- so nothing is added to it here. Its *width* is the
  /// used width rather than the width it was given, so only the height is
  /// read.
  ///
  /// `contentSize` was the alternative and is not usable: measured, it still
  /// held a stale 72 for an empty view whose text had just been cleared.
  private func reportContentHeight() {
    let width = textView.bounds.width
    // A pass before Flutter has given the view a box measures nothing.
    guard width > 0 else { return }
    let height = textView.sizeThatFits(
      CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)
    ).height
    guard height > 0, reportedHeight != height else { return }
    reportedHeight = height
    events.onContentHeightChanged(height: Double(height)) { _ in }
  }

  // MARK: - Events

  @objc private func handleTap() {
    // The tap lands on the native view, so it never reaches Flutter's gesture
    // arena and a GestureDetector around the platform view would not see it.
    // This is the only way CupertinoTextField.onTap can fire here.
    events.onTap { _ in }
  }

  /// Sends the text and the caret up to the Dart controller.
  private func reportValue() {
    let range = textView.selectedRange
    events.onChanged(
      text: textView.text ?? "",
      selectionStart: Int64(range.location),
      selectionEnd: Int64(range.location + range.length)
    ) { _ in }
  }

  // MARK: - UITextViewDelegate

  func textViewDidChange(_ textView: UITextView) {
    updatePlaceholderVisibility()
    reportValue()
    reportContentHeight()
  }

  func textViewDidChangeSelection(_ textView: UITextView) {
    reportValue()
  }

  func textViewDidBeginEditing(_ textView: UITextView) {
    events.onFocusChange(focused: true) { _ in }
  }

  func textViewDidEndEditing(_ textView: UITextView) {
    events.onFocusChange(focused: false) { _ in }
  }

  /// The Return key, and the character limit, both of which UIKit wants
  /// answered now.
  ///
  /// UIKit reports the Return key as a replacement of exactly `"\n"`, which is
  /// why the test is for that string and not for a newline anywhere in the
  /// replacement: a paste that happens to contain line breaks is a paste, not
  /// a submission, and must not swallow anything.
  func textView(
    _ textView: UITextView,
    shouldChangeTextIn range: NSRange,
    replacementText text: String
  ) -> Bool {
    if text == "\n", submitsOnReturn {
      // Swallowed rather than inserted: the caller asked the action key for
      // `done`, `send`, `search` or `go`, and a line break is not what any of
      // those means.
      events.onSubmitted(text: textView.text ?? "") { _ in }
      return false
    }
    guard let limit = maxLength, limit > 0 else { return true }
    // Enforced here rather than by a Dart formatter: UIKit needs the answer
    // now, and a formatter that ran a frame later would show the over-long
    // text first. Counted in characters, the same unit
    // LengthLimitingTextInputFormatter uses.
    let current = textView.text ?? ""
    guard let swiftRange = Range(range, in: current) else { return true }
    let proposed = current.replacingCharacters(in: swiftRange, with: text)
    if proposed.count <= limit {
      return true
    }
    // A paste that overruns the limit is truncated rather than dropped, which
    // is what LengthLimitingTextInputFormatter does too.
    let room = limit - (current.count - current[swiftRange].count)
    guard room > 0 else { return false }
    let truncated = String(text.prefix(room))
    textView.text = current.replacingCharacters(in: swiftRange, with: truncated)
    textView.selectedRange = NSRange(location: range.location + (truncated as NSString).length,
      length: 0)
    updatePlaceholderVisibility()
    reportValue()
    reportContentHeight()
    return false
  }

  // MARK: - Codecs

  /// Whether the action key submits rather than inserting a line break.
  ///
  /// Written out rather than defaulted, because on an *optional* enum
  /// `case .none` binds to `Optional.none` and not to a case of the enum.
  ///
  /// `newline` is the obvious no, and so is a push that named no action at
  /// all: a multiline field whose caller said nothing about the action key
  /// must keep Return as Return. `noAction` and `unspecified` join them for
  /// the same reason -- they are the absence of a request, not a request for
  /// something else. Everything that remains names a key that is not a line
  /// break, `next` and `previous` included: they move focus upstream, and
  /// swallowing the break and reporting the submission is the closest this
  /// control can come to that.
  private static func submits(_ value: NativeTextInputAction?) -> Bool {
    switch value {
    case .done, .go, .search, .send, .next, .previous, .continueAction, .join, .route,
      .emergencyCall:
      return true
    case .newline, .noAction, .unspecified, nil:
      return false
    }
  }

  static func keyboardType(_ value: NativeKeyboardType?) -> UIKeyboardType {
    switch value {
    case .number: return .decimalPad
    case .phone: return .phonePad
    case .email: return .emailAddress
    case .url: return .URL
    case .visiblePassword: return .asciiCapable
    // A name or a street address asks for no keyboard of its own.
    case .text, .name, .streetAddress, nil: return .default
    }
  }

  /// What the action key says.
  ///
  /// `.default` is the key that reads "return", which is what a text view with
  /// no stated action should show -- and what `submits(_:)` leaves inserting a
  /// line break.
  static func returnKeyType(_ value: NativeTextInputAction?) -> UIReturnKeyType {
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
    case .noAction, .unspecified, .previous, .newline, nil: return .default
    }
  }

  static func capitalization(_ value: NativeTextCapitalization?) -> UITextAutocapitalizationType {
    switch value {
    case .words: return .words
    case .sentences: return .sentences
    case .characters: return .allCharacters
    case .off, nil: return .none
    }
  }

  static func alignment(_ value: NativeTextAlign?) -> NSTextAlignment {
    switch value {
    case .center: return .center
    case .right: return .right
    case .left: return .left
    case .justify: return .justified
    // start and end are resolved against the reading direction, which is what
    // .natural does; the view has already been given Flutter's own direction.
    case .start, .end, nil: return .natural
    }
  }

}

/// A `UITextView` that carries the placeholder label this package supplies,
/// and tells its owner when it has been laid out.
///
/// The label is a subview of the text view rather than of the container, so
/// that it is positioned in the same coordinate space as the glyphs it stands
/// in for. It is only ever visible while the view is empty, which is also the
/// only time a `UITextView` has nothing to scroll, so it can never drift away
/// from the content.
private final class PlaceholderTextView: UITextView {
  /// The prompt shown while there is no text.
  let placeholderLabel: UILabel = {
    let label = UILabel()
    label.numberOfLines = 0
    label.backgroundColor = .clear
    // Taps belong to the text view underneath; this is a drawing, not a
    // control.
    label.isUserInteractionEnabled = false
    return label
  }()

  /// Called after every layout pass, once the box Flutter gave the platform
  /// view is known. The content height cannot be measured before there is a
  /// width to wrap into.
  var didLayout: (() -> Void)?

  override init(frame: CGRect, textContainer: NSTextContainer?) {
    super.init(frame: frame, textContainer: textContainer)
    addSubview(placeholderLabel)
  }

  required init?(coder: NSCoder) {
    // This view is only ever created in code.
    fatalError("init(coder:) is not supported")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    // Exactly where the first glyph will be. Read from the live view rather
    // than written as a constant: both of these are properties this package
    // sets, and a text container whose inset or padding changed would
    // otherwise leave the label behind.
    let padding = textContainer.lineFragmentPadding
    let left = textContainerInset.left + padding
    let width = max(0, bounds.width - left - textContainerInset.right - padding)
    let height = placeholderLabel.sizeThatFits(
      CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)
    ).height
    placeholderLabel.frame = CGRect(
      x: left, y: textContainerInset.top, width: width, height: height)
    didLayout?()
  }
}
