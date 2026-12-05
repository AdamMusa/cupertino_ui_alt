// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs a multiline `CupertinoTextField` with a real `NSTextView` inside an
/// `NSScrollView`.
///
/// The sibling of `NativeTextFieldView`, and deliberately shaped like it: the
/// guards on the text and the selection, the focus plumbing and the character
/// limit are that file's arrangement rather than a second one.
///
/// ## The pair, and why it is built by hand
///
/// A multiline field on a Mac is a text view in a scroll view, not a bare text
/// view. `NSTextView.scrollableTextView()` is AppKit's way of handing that
/// pair over, and it was measured before it was passed over: it returns an
/// `NSScrollView` with `hasVerticalScroller` true, `drawsBackground` false and
/// `borderType` `.noBorder`, whose document text view comes back with
/// `isRichText` **false**, `usesFontPanel` false and `usesRuler` false --
/// already the plain-text configuration, where `NSTextView(frame:)` comes back
/// with all three the other way round.
///
/// It is still not used, and the reason is the scroll view rather than the
/// text view. This control needs an `NSScrollView` *subclass* for two
/// behaviours a plain one cannot give it: a layout hook, because the content
/// height cannot be measured before there is a width to wrap into and the
/// macOS container has no `didLayout` of its own, and a `scrollWheel:` that
/// hands the event on, because an AppKit scroll view eats the wheel whether or
/// not it has anything to scroll. The factory returns a concrete
/// `NSScrollView` and there is no way to ask it for another class. So the pair
/// is assembled below with exactly the configuration the factory was measured
/// to apply -- and every plain-text default it sets is set here explicitly
/// anyway, because a default that happens to be right is not a decision.
///
/// ## `isRichText` is off, unconditionally
///
/// Measured: `NSTextView(frame:)` has `isRichText == true`, so an untouched
/// text view accepts pasted fonts and colours. A `CupertinoTextField` never
/// does, whatever its `maxLines` says, and there is no configuration in which
/// it should -- which is why there is no schema property for it and it is
/// simply turned off here. `importsGraphics` and the automatic substitutions
/// are turned off for the same reason; see `applyPlainTextRules`.
///
/// ## The placeholder is ours
///
/// Measured: `NSTextView` *responds* to `placeholderString` and
/// `setPlaceholderString:` at runtime, but the compiler rejects both -- it is
/// private API, not a route. So a label is pinned to the text container's own
/// origin and hidden the moment there is text.
class NativeTextViewView: TypedNativeControlPlatformView<TextViewProperties>, TextViewApi,
  NSTextViewDelegate
{
  /// The scroll view the text view lives in, and what is installed in the
  /// container.
  private let scrollView = NativeTextViewScrollView()

  /// The text view itself, which is the scroll view's document view.
  private let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 10, height: 10))

  /// The prompt shown while there is no text, which neither AppKit class has.
  private let placeholderLabel = NSTextField(labelWithString: "")

  /// Sends this view's events to the Dart widget that owns it.
  private lazy var events = TextViewEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The character limit, from the last applied struct.
  ///
  /// Held here because `textDidChange` arrives when the user types, which is
  /// not when the properties arrived.
  private var maxLength: Int?

  /// Whether Return submits rather than inserting a line break, from the last
  /// applied struct. Held for the same reason: `doCommandBy` is asked the
  /// moment the key lands.
  private var submitsOnReturn = false

  /// The last height sent through `onContentHeightChanged`, so an unchanged
  /// measurement does not cross the channel on every edit and every layout
  /// pass -- and, more to the point, does not send Dart into a rebuild that
  /// lays this view out again.
  private var reportedHeight: CGFloat?

  override func build() {
    textView.delegate = self
    // Width tracks the scroll view and height grows with the text, which is
    // what a multiline field wants and what `scrollableTextView()` was
    // measured to set up. `.height` in the mask would let the view stretch
    // itself to the clip view and fight the text's own growth, which is why
    // only `.width` is in it.
    textView.minSize = NSSize(width: 0, height: 0)
    textView.maxSize = NSSize(
      width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
    textView.autoresizingMask = [.width]
    textView.isVerticallyResizable = true
    textView.isHorizontallyResizable = false
    textView.textContainer?.widthTracksTextView = true
    textView.textContainer?.containerSize = NSSize(
      width: 0, height: CGFloat.greatestFiniteMagnitude)
    scrollView.hasVerticalScroller = true
    scrollView.hasHorizontalScroller = false
    scrollView.autohidesScrollers = true
    scrollView.documentView = textView
    placeholderLabel.isSelectable = false
    placeholderLabel.isEditable = false
    placeholderLabel.drawsBackground = false
    placeholderLabel.isBezeled = false
    placeholderLabel.lineBreakMode = .byWordWrapping
    placeholderLabel.isHidden = true
    textView.addSubview(placeholderLabel)
    // The whole box. Measured: neither an NSTextView nor the scroll view
    // around it has an intrinsic size -- both report (-1, -1) -- so there is
    // nothing to centre and nothing to argue with. The box is the one the
    // composed multiline field laid out underneath.
    container.install(scrollView, fill: .both)
    scrollView.didLayout = { [weak self] in
      self?.layoutPlaceholder()
      self?.reportContentHeight()
    }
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
    applyPlainTextRules(properties)
    applyMetrics(properties)
    applyText(properties)
    applySelection(properties)
    applyPlaceholder(properties)
    applyEditability(properties)
    applyScrolling(properties)
    textView.insertionPointColor = ColorCodec.color(properties.cursorColor) ?? NSColor.textColor
    applyDecoration(properties)
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(properties.textDirection) {
      textView.userInterfaceLayoutDirection = direction
    }
    textView.needsLayout = true
    textView.needsDisplay = true
    layoutPlaceholder()
    reportContentHeight()
  }

  // MARK: - TextViewApi

  func focus() throws {
    if textView.window?.firstResponder !== textView {
      textView.window?.makeFirstResponder(textView)
    }
  }

  func unfocus() throws {
    if textView.window?.firstResponder === textView {
      textView.window?.makeFirstResponder(nil)
    }
  }

  // MARK: - Plain text

  /// Everything that stops a system text view from being a word processor.
  ///
  /// `isRichText` is the one that matters and the one that is measured: true
  /// on `NSTextView(frame:)`, so a view left alone takes a pasted font, size
  /// and colour and keeps them. There is no schema property for it because
  /// there is no configuration in which a `CupertinoTextField` wants it on.
  ///
  /// The automatic substitutions go with it, measured true on a fresh view:
  /// quote substitution, dash substitution and text replacement all rewrite
  /// what the user typed. Upstream's `EditableText` does none of that, and a
  /// character the user never typed arriving in the `TextEditingController` is
  /// a worse surprise here than it would be in a Mac text editor, because a
  /// Flutter caller has no way to see it coming. The single-line
  /// `NativeTextFieldView` does not do this yet and arguably should.
  ///
  /// `allowsUndo` is the opposite case: measured **false** on a fresh text
  /// view, where a `CupertinoTextField` upstream does have an undo stack and
  /// an `NSTextField`'s field editor gives it one for free. So it is turned
  /// on, not off.
  private func applyPlainTextRules(_ properties: TextViewProperties) {
    textView.isRichText = false
    textView.importsGraphics = false
    textView.allowsImageEditing = false
    textView.usesFontPanel = false
    textView.usesRuler = false
    textView.usesFindBar = false
    // Carried from the caller rather than forced off. Upstream's own defaults
    // for `smartQuotesType` and `smartDashesType` are *enabled*, so turning
    // them off here would make `maxLines: 2` quietly disagree with
    // `maxLines: 1` on the same widget, and with what the caller asked for.
    textView.isAutomaticQuoteSubstitutionEnabled = properties.smartQuotes ?? true
    textView.isAutomaticDashSubstitutionEnabled = properties.smartDashes ?? true
    // Text replacement is the user's own substitution table, which is a system
    // setting and not one of upstream's properties, so it stays off: a field
    // that expands the user's abbreviations is not what a text field does.
    textView.isAutomaticTextReplacementEnabled = false
    textView.isAutomaticLinkDetectionEnabled = false
    textView.isAutomaticDataDetectionEnabled = false
    textView.allowsUndo = true
    let autocorrect = properties.autocorrect ?? true
    textView.isAutomaticSpellingCorrectionEnabled = autocorrect
    textView.isContinuousSpellCheckingEnabled = autocorrect
    textView.isGrammarCheckingEnabled = autocorrect
    textView.isAutomaticTextCompletionEnabled = properties.enableSuggestions ?? true
  }

  // MARK: - Metrics

  /// Puts the text where Flutter measured it.
  ///
  /// `CupertinoTextField.padding` is part of its layout -- the default is 7pt
  /// all round, and the Flutter box was measured with it -- so the first glyph
  /// has to land at that inset. Measured: `NSTextView.textContainerInset` is
  /// `(0, 0)`, but `textContainer.lineFragmentPadding` is **5**, so an
  /// untouched view already starts its glyphs 5pt in. The padding is set to
  /// zero and the whole inset expressed through `textContainerInset`, so there
  /// is one number to reason about rather than two.
  ///
  /// AppKit's `textContainerInset` is an `NSSize`, not a per-edge inset: one
  /// number insets left *and* right, another top *and* bottom. Flutter's
  /// default `EdgeInsets.all(7)` maps exactly; an asymmetric padding loses the
  /// difference on the trailing and bottom edges, which is the most AppKit
  /// offers here.
  private func applyMetrics(_ properties: TextViewProperties) {
    let insets = properties.contentInsets?.nsEdgeInsets ?? NSEdgeInsets()
    textView.textContainerInset = NSSize(width: insets.left, height: insets.top)
    textView.textContainer?.lineFragmentPadding = 0
  }

  // MARK: - Appearance

  private func font(_ properties: TextViewProperties) -> NSFont {
    font(properties, size: properties.fontSize)
  }

  /// The same font at a named size, for the placeholder label.
  private func font(_ properties: TextViewProperties, size: Double?) -> NSFont {
    NSFont.systemFont(
      ofSize: size ?? NSFont.systemFontSize,
      weight: SymbolCodec.fontWeight(properties.fontWeight)
    )
  }

  /// The paragraph style the caller's `TextStyle.height` asks for.
  ///
  /// Always a style, unlike the iOS side: `NSTextView.alignment` is applied
  /// through the typing attributes either way, so there is nothing to lose by
  /// carrying it here.
  private func paragraphStyle(_ properties: TextViewProperties) -> NSParagraphStyle {
    let style = NSMutableParagraphStyle()
    style.alignment = Self.alignment(properties.textAlign)
    if let lineHeight = properties.lineHeight {
      style.lineHeightMultiple = CGFloat(lineHeight)
    }
    return style
  }

  private func applyText(_ properties: TextViewProperties) {
    let font = self.font(properties)
    let color = ColorCodec.color(properties.foregroundColor) ?? NSColor.textColor
    var attributes: [NSAttributedString.Key: Any] = [
      .font: font,
      .foregroundColor: color,
      .paragraphStyle: paragraphStyle(properties),
    ]
    if let kern = properties.letterSpacing {
      attributes[.kern] = kern as NSNumber
    }
    textView.typingAttributes = attributes
    textView.font = font
    textView.textColor = color
    textView.alignment = Self.alignment(properties.textAlign)
    let text = properties.text ?? ""
    // Assigning the value the view already holds collapses the selection to
    // the end -- measured: a selection of {2, 3} became {8, 0} on reassigning
    // the same-length string -- so the round trip through the Dart controller
    // must not assign. The comparison is against the view's own text rather
    // than against what this push carried, because every keystroke's echo
    // arrives as a whole struct. Same guard as the iOS side, for the same
    // reason.
    guard textView.string != text else { return }
    textView.string = text
    // Assigning `string` drops the run attributes with it, and -- measured --
    // does not tell the delegate, so nothing else will put them back.
    let whole = NSRange(location: 0, length: (text as NSString).length)
    textView.textStorage?.setAttributes(attributes, range: whole)
    updatePlaceholderVisibility()
  }

  /// Puts the insertion point and selection where the Dart side says they are.
  ///
  /// Only when the range differs from the one the view already has: the
  /// selection arrives with every push, the echo of the user's own typing
  /// included.
  private func applySelection(_ properties: TextViewProperties) {
    let length = (textView.string as NSString).length
    let start = min(properties.selectionStart.map(Int.init) ?? length, length)
    let end = min(properties.selectionEnd.map(Int.init) ?? start, length)
    let range = NSRange(location: min(start, end), length: abs(end - start))
    guard !NSEqualRanges(textView.selectedRange(), range) else { return }
    textView.setSelectedRange(range)
  }

  /// The one part of this control drawn by this package rather than by the
  /// system.
  ///
  /// The label takes `placeholderFontSize` where the caller named one and the
  /// text's own size otherwise, so a `placeholderStyle` that only sets a
  /// colour still lines the hint up with the text that replaces it.
  private func applyPlaceholder(_ properties: TextViewProperties) {
    placeholderLabel.stringValue = properties.placeholder ?? ""
    placeholderLabel.font = font(
      properties, size: properties.placeholderFontSize ?? properties.fontSize)
    placeholderLabel.textColor =
      ColorCodec.color(properties.placeholderColor) ?? NSColor.placeholderTextColor
    placeholderLabel.alignment = Self.alignment(properties.textAlign)
    updatePlaceholderVisibility()
  }

  private func updatePlaceholderVisibility() {
    placeholderLabel.isHidden =
      placeholderLabel.stringValue.isEmpty || !textView.string.isEmpty
  }

  /// Pins the label exactly where the first glyph will be.
  ///
  /// The text container's origin, not the view's: measured, with
  /// `textContainerInset` `(0, 0)` and the default `lineFragmentPadding` of 5
  /// the first glyph's bounding rect starts at x = 5, and with the inset at
  /// 7 and the padding at 0 it starts at (7, 7) -- which is the formula
  /// below, checked against `boundingRect(forGlyphRange:in:)` for both.
  private func layoutPlaceholder() {
    let padding = textView.textContainer?.lineFragmentPadding ?? 0
    let left = textView.textContainerInset.width + padding
    let width = max(0, textView.bounds.width - 2 * left)
    let height = placeholderLabel.sizeThatFits(
      NSSize(width: width, height: CGFloat.greatestFiniteMagnitude)
    ).height
    placeholderLabel.frame = NSRect(
      x: left, y: textView.textContainerInset.height, width: width, height: height)
  }

  private func applyEditability(_ properties: TextViewProperties) {
    let enabled = properties.enabled ?? true
    // readOnly still allows selecting and copying, which is what
    // CupertinoTextField.readOnly means.
    textView.isEditable = enabled && !(properties.readOnly ?? false)
    textView.isSelectable = enabled
  }

  /// Whether the view scrolls its own content.
  ///
  /// Two conditions, both necessary, and the same rule the iOS side applies.
  /// The caller may have asked for no scrolling -- `scrollEnabled: false` is a
  /// view that shows what fits and no more, which is what a `maxLines: null`
  /// field inside a scrolling parent wants, and two scrollers nested in each
  /// other is the bug that avoids. And the box may be incapable of being too
  /// short: with no `maxLines` and no `expands`, the composed form laid out
  /// underneath grows with the text, so the content can never overflow. This
  /// is the only thing `maxLines` is read for natively; nothing here computes
  /// a height from it.
  ///
  /// An AppKit scroll view consumes `scrollWheel:` whether or not it has
  /// anything to scroll, which inside a Flutter scroll view means two fingers
  /// over the field stop the page. `NativeTextViewScrollView` hands the event
  /// on whenever scrolling is off.
  private func applyScrolling(_ properties: TextViewProperties) {
    let boxCanClip = properties.maxLines != nil || (properties.expands ?? false)
    let scrolls = (properties.scrollEnabled ?? true) && boxCanClip
    scrollView.hasVerticalScroller = scrolls
    scrollView.verticalScrollElasticity = scrolls ? .automatic : .none
    scrollView.passesScrollThrough = !scrolls
  }

  /// Gives the view the box it was asked for.
  ///
  /// `system` is a real case here, unlike on iOS: a Mac's multiline field is a
  /// bezeled scroll view, and `NSScrollView.borderType = .bezelBorder` is that
  /// box -- the inset, shaded rectangle an `NSTextView` sits in everywhere in
  /// the system. It follows the OS the way the single-line field's
  /// `isBezeled` does, which a painted rounded rectangle never could.
  ///
  /// `custom` is for a caller who passed a decoration of their own: the bezel
  /// steps aside and theirs is drawn on the scroll view's layer.
  private func applyDecoration(_ properties: TextViewProperties) {
    switch properties.chrome ?? .system {
    case .system:
      scrollView.borderType = .bezelBorder
      scrollView.drawsBackground = true
      textView.drawsBackground = true
      textView.backgroundColor =
        ColorCodec.color(properties.backgroundColor) ?? NSColor.textBackgroundColor
      scrollView.layer?.borderWidth = 0
      scrollView.layer?.cornerRadius = 0
    case .custom:
      scrollView.borderType = .noBorder
      scrollView.drawsBackground = false
      textView.drawsBackground = false
      scrollView.wantsLayer = true
      scrollView.layer?.cornerCurve = .continuous
      let radius = CGFloat(properties.borderRadius ?? 0)
      scrollView.layer?.cornerRadius = radius
      // A BorderSide of width zero is Flutter's hairline — one device pixel,
      // not nothing. A layer border of 0 would draw no outline at all.
      let rawWidth = properties.borderWidth
      let hasBorderColor = properties.borderColor != nil
      let scale = scrollView.window?.backingScaleFactor ?? 2.0
      scrollView.layer?.borderWidth =
        rawWidth == 0
        ? (hasBorderColor ? 1.0 / max(scale, 1.0) : 0)
        : CGFloat(rawWidth ?? 0)
      scrollView.layer?.borderColor = ColorCodec.color(properties.borderColor)?.cgColor
      scrollView.layer?.backgroundColor = ColorCodec.color(properties.backgroundColor)?.cgColor
      scrollView.layer?.masksToBounds = radius > 0
    case .plain:
      scrollView.borderType = .noBorder
      scrollView.drawsBackground = false
      textView.drawsBackground = false
      scrollView.layer?.borderWidth = 0
      scrollView.layer?.backgroundColor = nil
      scrollView.layer?.cornerRadius = 0
    }
  }

  // MARK: - Measuring

  /// Tells Dart how tall the laid-out text is.
  ///
  /// The layout manager's used rect, which is TextKit 1 and available at this
  /// plugin's macOS 11 floor where `textLayoutManager` is macOS 12. Measured
  /// on macOS 26: reading `NSTextView.layoutManager` downgrades a view that
  /// was using TextKit 2 -- `textLayoutManager` goes from non-nil to nil on
  /// that one access -- which is a real cost and an accepted one, since
  /// TextKit 1 is the only layout this control can require everywhere it runs
  /// and a plain-text field asks nothing of TextKit 2.
  ///
  /// Measured, and the reason for the addition: `usedRect(for:)` does **not**
  /// include `textContainerInset`. One line of system 13 is 16.0 whether the
  /// inset is 0 or 7; two lines at inset 7 are 32.0, and the view is 46.0
  /// tall. So the inset is added twice, once for each edge it applies to.
  private func reportContentHeight() {
    guard let layoutManager = textView.layoutManager,
      let textContainer = textView.textContainer
    else { return }
    // A pass before Flutter has given the view a box measures nothing.
    guard textView.bounds.width > 0 else { return }
    layoutManager.ensureLayout(for: textContainer)
    let used = layoutManager.usedRect(for: textContainer).height
    let height = used + 2 * textView.textContainerInset.height
    guard height > 0, reportedHeight != height else { return }
    reportedHeight = height
    events.onContentHeightChanged(height: Double(height)) { _ in }
  }

  // MARK: - Events

  /// Sends the text and the insertion point up to the Dart controller.
  private func reportValue() {
    let range = textView.selectedRange()
    events.onChanged(
      text: textView.string,
      selectionStart: Int64(range.location),
      selectionEnd: Int64(range.location + range.length)
    ) { _ in }
  }

  // MARK: - NSTextViewDelegate

  func textDidChange(_ notification: Notification) {
    enforceLimit()
    updatePlaceholderVisibility()
    reportValue()
    reportContentHeight()
  }

  func textViewDidChangeSelection(_ notification: Notification) {
    reportValue()
  }

  func textDidBeginEditing(_ notification: Notification) {
    events.onFocusChange(focused: true) { _ in }
  }

  func textDidEndEditing(_ notification: Notification) {
    events.onFocusChange(focused: false) { _ in }
  }

  /// Where the Return key is caught.
  ///
  /// AppKit turns a key press into a command before anything is inserted, so
  /// `insertNewline(_:)` arriving here *is* the Return key and returning true
  /// is what swallows it. Measured: with a delegate that returns true for
  /// that selector, a text view holding "cd" still holds "cd" afterwards;
  /// with one that returns false it holds "ab\n".
  ///
  /// Returning false for everything else leaves AppKit's own key handling
  /// exactly as it was, Option-Return and the editing commands included.
  func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
    guard selector == #selector(NSResponder.insertNewline(_:)), submitsOnReturn else {
      return false
    }
    // Swallowed rather than inserted: the caller asked the action key for
    // `done`, `send`, `search` or `go`, and a line break is not what any of
    // those means.
    events.onSubmitted(text: textView.string) { _ in }
    return true
  }

  /// Trims the text to `maxLength`.
  ///
  /// AppKit has no "should change" hook that can answer for a paste the way
  /// UIKit's does, so the limit is applied the moment after the edit lands
  /// rather than before it, and the insertion point is put back where the user
  /// left it. The same arrangement the single-line field uses.
  private func enforceLimit() {
    guard let limit = maxLength, limit > 0 else { return }
    let text = textView.string
    guard text.count > limit else { return }
    let caret = textView.selectedRange().location
    textView.string = String(text.prefix(limit))
    let length = (textView.string as NSString).length
    textView.setSelectedRange(NSRange(location: min(caret, length), length: 0))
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

}

/// The scroll view the text view lives in.
///
/// Two jobs. It tells its owner when it has been laid out -- the content
/// height cannot be measured before there is a width to wrap into, and the
/// macOS container has no `didLayout` hook of its own the way the iOS one
/// does. And it hands the scroll wheel on when this field is not scrolling:
/// an AppKit scroll view consumes `scrollWheel:` whether or not it uses the
/// event, which inside a Flutter scroll view means two fingers over the field
/// stop the page.
private final class NativeTextViewScrollView: NSScrollView {
  /// Called after every layout pass.
  var didLayout: (() -> Void)?

  /// Whether the scroll wheel belongs to the page rather than to this view.
  var passesScrollThrough: Bool = true

  override func layout() {
    super.layout()
    didLayout?()
  }

  override func scrollWheel(with event: NSEvent) {
    if passesScrollThrough {
      nextResponder?.scrollWheel(with: event)
      return
    }
    super.scrollWheel(with: event)
  }
}
