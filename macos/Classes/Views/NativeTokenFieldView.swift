// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoTokenField` with a real `NSTokenField`.
///
/// `NSTokenField` is an `NSTextField` whose value is an array rather than a
/// string, and that is the whole reason this control exists: each token is one
/// object the user can select, walk past with an arrow key and delete with one
/// press of Delete. AppKit owns that editing model, along with tokenizing on
/// the delimiter, the completion list, the token menus and the pasteboard
/// representation. Flutter owns the list.
///
/// The division of labour is `NativeTextFieldView`'s, for the same reason: the
/// field holds the insertion point and Dart holds the value, so every edit is
/// reported up through `TokenFieldEvents.onChanged` and pushed back down on
/// the next build -- guarded here, because assigning `objectValue` rebuilds
/// the field's text and drops the insertion point to the end.
final class NativeTokenFieldView: TypedNativeControlPlatformView<TokenFieldProperties>,
  TokenFieldApi, NSTokenFieldDelegate
{
  private let field = NativeScrollPassthroughTokenField()

  /// Sends this field's events to the Dart widget that owns it.
  private lazy var events = TokenFieldEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The completions this field may offer, from the last applied struct.
  ///
  /// Held here because AppKit asks for them while the user types, which is not
  /// when the properties arrived -- and it asks synchronously, so the answer
  /// has to already be on this side. See `completionsForSubstring`.
  private var completions: [String] = []

  /// The token list both sides last agreed on.
  ///
  /// Written whenever a push assigns the field's value and whenever a report
  /// goes up, so it is the list Dart is known to hold. `controlTextDidChange`
  /// fires on every keystroke, where the token list only moves on a delimiter,
  /// so this is what keeps a report from going up for a change that happened
  /// inside a token rather than to the list of them.
  private var agreedTokens: [String]?

  override func build() {
    field.delegate = self
    // Nothing is set here about lines, wrapping or scrolling. A token field
    // flows its tokens like text and wraps onto a second line when the field
    // is not wide enough -- which is what the Mail address field does, and
    // what the composed chip flow on the Dart side does -- and that is the
    // state `NSTokenField()` already starts in. Forcing
    // `usesSingleLineMode` the way the text field does would also change what
    // Return means in the field editor, and Return is how a token field
    // commits what is typed.
    //
    // `fill: .width` then leaves the height to AppKit: the field keeps its own
    // intrinsic height, which grows as the tokens wrap, centred in the box
    // Flutter measured from the composed chips.
    container.install(field, fill: .width)
  }

  override func register() {
    TokenFieldApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    TokenFieldApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: TokenFieldProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: TokenFieldProperties) {
    completions = properties.completions ?? []
    applyTokens(properties)
    field.placeholderString = properties.placeholder
    field.tokenStyle = Self.tokenStyle(properties.tokenStyle)
    // Both of these are written on every push rather than only when the Dart
    // side named a value, because the whole struct arrives each time and a
    // null field has to undo whatever an earlier push set. Null therefore
    // means the class's own default and is spelled as the class's own default:
    // `NSTokenField` publishes both of them, so nothing here has to know what
    // character it tokenizes on or how long it waits.
    field.tokenizingCharacterSet =
      properties.tokenizingCharacters.map { CharacterSet(charactersIn: $0) }
      ?? NSTokenField.defaultTokenizingCharacterSet
    field.completionDelay = properties.completionDelay ?? NSTokenField.defaultCompletionDelay
    applyBorder(properties)
    // Only `isEnabled`. A disabled `NSControl` refuses editing and first
    // responder status by itself, and `isEditable` and `isSelectable` are not
    // in this schema, so they are left where `NSTokenField()` put them.
    field.isEnabled = properties.enabled ?? true
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(properties.textDirection) {
      field.userInterfaceLayoutDirection = direction
    }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
  }

  // MARK: - The value

  /// The tokens the field holds -- the committed ones only.
  ///
  /// `objectValue` is the array of represented objects. This view implements
  /// none of the represented-object delegate methods, so the header's
  /// "editing string = display string = represented object" holds and every
  /// element is the token's own string.
  ///
  /// It is not, however, the array of tokens. Measured on macOS 26: a field
  /// holding one committed token whose text is then `"ada@example.com,grace"`
  /// reports `["ada@example.com", "grace"]` -- the half-typed tail is in there
  /// as an element, indistinguishable by type or value from a token the user
  /// actually committed. Reported as it stands, every keystroke would send Dart
  /// a token for text that is still being typed, and a caller whose
  /// `tokenizingCharacters` is empty -- who asked for no tokenizing at all --
  /// would get one per keystroke regardless. So this filters, with
  /// `committedTokens`.
  private var fieldTokens: [String] {
    guard let objects = field.objectValue as? [Any] else { return [] }
    let all = objects.compactMap { $0 as? String }
    guard let editor = field.currentEditor() as? NSTextView else {
      // Nothing is being typed, so there is no uncommitted text: a field that
      // is not the first responder has no field editor at all.
      return all
    }
    return committedTokens(of: all, editing: editor.attributedString())
  }

  /// Drops from `all` the elements that are still being typed.
  ///
  /// The field editor is what distinguishes them, and it does so exactly: a
  /// committed token is one attachment character in the text, and uncommitted
  /// text is plain characters. So the runs of the editor's string, in order,
  /// line up one-to-one with `objectValue`'s elements -- an attachment takes
  /// the next element as a token, a run of plain text takes the next element
  /// and discards it. Walking them rather than dropping the last element is
  /// what makes this right when the caret is in the middle of the field: typing
  /// between two tokens puts the uncommitted element between them, not at the
  /// end.
  private func committedTokens(
    of all: [String], editing text: NSAttributedString
  ) -> [String] {
    let attachment = Character(UnicodeScalar(NSTextAttachment.character)!)
    var committed: [String] = []
    var index = 0
    var pendingText = false
    for character in text.string {
      if character == attachment {
        if pendingText {
          // The plain-text run that just ended consumes an element, unreported.
          index += 1
          pendingText = false
        }
        if index < all.count {
          committed.append(all[index])
          index += 1
        }
      } else {
        pendingText = true
      }
    }
    return committed
  }

  private func applyTokens(_ properties: TokenFieldProperties) {
    let tokens = properties.tokens ?? []
    // The guard the brief of this control turns on: assigning `objectValue`
    // rebuilds the field's text from the array and leaves the insertion point
    // at the end, so the echo of the user's own keystroke must not assign. The
    // comparison is against what the field holds rather than against the last
    // struct, because every keystroke's echo arrives as a whole struct.
    guard fieldTokens != tokens else {
      agreedTokens = tokens
      return
    }
    field.objectValue = tokens
    agreedTokens = tokens
  }

  // MARK: - Events

  /// Reports the field's tokens, unless Dart already has this list.
  private func reportTokens() {
    let tokens = fieldTokens
    guard tokens != agreedTokens else { return }
    agreedTokens = tokens
    events.onChanged(tokens: tokens) { _ in }
  }

  // MARK: - NSTokenFieldDelegate

  func controlTextDidChange(_ obj: Notification) {
    reportTokens()
  }

  func controlTextDidEndEditing(_ obj: Notification) {
    // Ending the edit can itself commit what was typed as a token, so the list
    // goes up before the submission does: a parent reading the tokens in
    // `onSubmitted` has already been told about them through `onChanged`.
    reportTokens()
    events.onSubmitted(tokens: fieldTokens) { _ in }
  }

  /// The completions for what is being typed into one token.
  ///
  /// Filtered here, and not in Dart, because this call is synchronous: it has
  /// to answer before it returns and there is no way to await the Dart side
  /// inside it. That is the whole reason `TokenFieldProperties.completions`
  /// crosses the channel as a list rather than as a callback.
  func tokenField(
    _ tokenField: NSTokenField,
    completionsForSubstring substring: String,
    indexOfToken tokenIndex: Int,
    indexOfSelectedItem selectedIndex: UnsafeMutablePointer<Int>?
  ) -> [Any]? {
    // An empty substring is not a thing to complete: every candidate would
    // match it, and offering the whole list is a menu rather than a
    // completion.
    guard !completions.isEmpty, !substring.isEmpty else { return nil }
    // Anchored, so this completes a prefix -- which is what the header's
    // "partial string that is being completed" means -- and insensitive to
    // case and diacritics, as every other completion on a Mac is.
    let matches = completions.filter {
      $0.range(
        of: substring,
        options: [.anchored, .caseInsensitive, .diacriticInsensitive]
      ) != nil
    }
    // nil, not an empty array: nil is the header's own spelling for "no
    // completions".
    //
    // `selectedIndex` is left untouched. Writing into it would pre-select a
    // row the Dart side never asked for, and the header makes the
    // out-parameter optional precisely so a delegate can decline to.
    return matches.isEmpty ? nil : matches
  }

  // MARK: - Appearance

  /// Gives the field the frame it was asked for.
  ///
  /// `isBordered` and `isBezeled` are two `NSCell` flags that exclude each
  /// other, so this is one choice rather than two settings. The schema's
  /// `bordered` is `NSTextField.isBordered`, the flat rectangle; false leaves
  /// the field bezeled, which is the state `NSTokenField()` starts in and the
  /// inset, shaded, focus-ringed box a Mac field actually shows.
  private func applyBorder(_ properties: TokenFieldProperties) {
    let bordered = properties.bordered ?? false
    field.isBordered = bordered
    field.isBezeled = !bordered
  }

  // MARK: - Codecs

  /// AppKit's token style for the pushed one.
  ///
  /// `case .some(.none)` rather than `case .none`: on an optional enum the
  /// plain spelling binds to `Optional.none`, so it would match a null push
  /// and never this schema's own `none` case.
  private static func tokenStyle(_ value: NativeTokenStyle?) -> NSTokenField.TokenStyle {
    switch value {
    case .some(.none): return .none
    case .rounded: return .rounded
    case .squared: return .squared
    case .plainSquared: return .plainSquared
    // `NSTokenStyleDefault`, which the header says is currently rounded and
    // may change. A null push lands here too: no style named means the
    // property's own default, and this is it.
    case .automatic, nil: return .default
    }
  }
}

/// The scroll-wheel passthrough every embedded AppKit control needs.
///
/// Same reason as the text field's: an AppKit control consumes `scrollWheel:`
/// whether or not it uses the event, which inside a Flutter scroll view means
/// two fingers over the field stop the page. A token field has no scroller of
/// its own -- it wraps its tokens rather than scrolling them -- so the event
/// belongs to the page.
private final class NativeScrollPassthroughTokenField: NSTokenField {
  override func scrollWheel(with event: NSEvent) {
    nextResponder?.scrollWheel(with: event)
  }
}
