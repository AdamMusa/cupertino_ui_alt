// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'cupertino_search_bar.dart';
/// @docImport 'cupertino_stepper.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../button.dart';
import '../colors.dart';
import '../icons.dart';
import '../text_field.dart';
import '../theme.dart';
import 'backends/native_token_field.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';

/// What the composed field tokenizes on when [CupertinoTokenField
/// .tokenizingCharacters] is null.
///
/// The native path never reads this: it hands the property
/// `NSTokenField.defaultTokenizingCharacterSet`, so AppKit's own answer stands
/// whatever that answer is. Off macOS there is no class to ask, so the
/// composed field has to name the character that set holds — a comma, on every
/// release of macOS to date.
const String _kComposedTokenizingCharacters = ',';

/// How wide the composed field's entry box is.
///
/// Not a system metric, and there is none to borrow: a real token field has no
/// separate entry box at all — text is typed inline between the tokens and the
/// whole field reflows. The composed field has to give its [CupertinoTextField]
/// a width because a [Wrap] offers its children none, and this is wide enough
/// for a name or the start of an address before the flow wraps to the next
/// line.
const double _kComposedEntryWidth = 120.0;

/// The gap the composed field leaves between chips and around the text inside
/// one.
///
/// One constant for both, because this is the composed field's own layout
/// rather than a copy of AppKit's: guessing the two separately would be
/// guessing twice.
const double _kComposedGap = 6.0;

/// How a token is drawn. `NSTokenStyle`.
enum CupertinoTokenStyle {
  /// `NSTokenStyleDefault`, spelled for what it promises.
  ///
  /// The header says this is currently equivalent to [rounded] and may change,
  /// which is why it is a case of its own: "whatever AppKit draws for a token"
  /// is not the same promise as "rounded".
  automatic,

  /// `NSTokenStyleNone`: the token's text with no background at all, which the
  /// header describes as plain text.
  none,

  /// `NSTokenStyleRounded`: a token with rounded edges. The shape Mail's
  /// address fields use.
  rounded,

  /// `NSTokenStyleSquared`: a token with squared edges.
  squared,

  /// `NSTokenStylePlainSquared`: squared edges with no background, unless the
  /// token is selected or highlighted.
  plainSquared,
}

/// A field whose text becomes discrete tokens.
///
/// On macOS this is a real `NSTokenField`, and the tokens are the point. Each
/// one is a single object rather than a run of characters: an arrow key moves
/// between tokens, Delete removes a whole one, double-clicking one turns it
/// back into editable text, the field tokenizes what is typed the moment a
/// [tokenizingCharacters] character arrives, and a token can be dragged,
/// copied as part of an array on the pasteboard and completed from a list
/// AppKit pops up itself. That editing model is the control; a row of chips is
/// not a cheaper version of it.
///
/// There is no `CupertinoTokenField` in `package:cupertino_ui` — AppKit has
/// the control and upstream has no widget for it — so this widget's API is
/// this package's own. It is shaped like [CupertinoStepper]: the field holds
/// no token state, and [onChanged] reports the list the field moved to for the
/// parent to accept and pass back down.
///
/// ```dart
/// CupertinoTokenField(
///   tokens: _recipients,
///   placeholder: 'To:',
///   completions: _addressBook,
///   onChanged: (List<String> tokens) => setState(() => _recipients = tokens),
/// )
/// ```
///
/// Every default here is `NSTokenField`'s own: [CupertinoTokenStyle.automatic]
/// for the style, the class's own tokenizing set and completion delay, no
/// completions at all — the header says a delegate that offers none provides
/// none — and `isBordered` off, which leaves the field wearing its bezel.
///
/// ## The tokens belong to Dart
///
/// Like [CupertinoSearchBar], this widget is driven from outside: the system
/// field reports every edit as the **whole list**, the parent decides whether
/// to keep it, and the list it rebuilds with is pushed back down. A delta is
/// not reported because `NSTokenField` does not produce one — it reports its
/// `objectValue` — and working one out by diffing would be the same answer
/// with a chance of being wrong.
///
/// ## Where there is no `NSTokenField`
///
/// Everywhere but macOS — and wherever [CupertinoNativeBackend] is turned off,
/// `flutter test` included — the field is composed out of this package's own
/// widgets: a [CupertinoTextField] for what is being typed, and a chip per
/// token beside it, each with a button that removes it.
///
/// **It is a lesser thing, deliberately.** It gets the data model right and
/// the editing model not at all, and these are the parts of a real token field
/// it does not have:
///
///  * A token is not an object you can reach. Arrow keys move through the
///    characters of the entry box; they do not walk the tokens. Delete removes
///    a character. A token is removed by its button and in no other way.
///  * A token cannot be edited. In a real field, double-clicking a token turns
///    it back into text to correct; a chip is read-only, so correcting one
///    means removing it and typing it again.
///  * There is no completion list: [completions] and [completionDelay] reach
///    `NSTokenField` and are inert here. The composed field offers nothing as
///    you type.
///  * There is no token menu, no dragging a token between fields, and nothing
///    on the pasteboard but the text in the entry box.
///  * [tokenStyle] decides only the chip's *shape* — stadium, square, or no
///    background — and [bordered] is inert, because the composed field draws
///    no single frame around the chips and the entry box. Those are this
///    package's chips next to this package's text field, and they look like
///    it; drawing one bezel around them would be this package imitating the
///    control it could not supply.
///
/// What it does do is the data: typing a [tokenizingCharacters] character
/// commits a token, Return commits whatever is left in the box, and both
/// report through [onChanged] exactly as the native field does.
///
/// See also:
///
///  * [CupertinoNativeControl.tokenField], the backend this widget renders
///    through.
///  * [NativeCupertinoTokenField], which records that every property here
///    reaches a real one on `NSTokenField`.
class CupertinoTokenField extends StatefulWidget {
  /// Creates a field whose text becomes tokens.
  ///
  /// The field keeps no token state of its own: [onChanged] fires with the
  /// whole list the field moved to, and the parent is expected to rebuild this
  /// widget with it.
  const CupertinoTokenField({
    super.key,
    required this.tokens,
    required this.onChanged,
    this.onSubmitted,
    this.placeholder,
    this.tokenStyle = CupertinoTokenStyle.automatic,
    this.tokenizingCharacters,
    this.completions,
    this.completionDelay,
    this.bordered = false,
    this.enabled = true,
  });

  /// The tokens, in order. `NSTokenField.objectValue`.
  final List<String> tokens;

  /// Called with the whole list after each edit — a token added, removed, or
  /// changed. `controlTextDidChange:`, read off `objectValue`.
  ///
  /// If null the field is disabled, as [CupertinoStepper]'s is: a field whose
  /// edits have nowhere to go would let the user type tokens that vanish on
  /// the next rebuild.
  final ValueChanged<List<String>>? onChanged;

  /// Called with the whole list when editing ends — Return, Tab, or the field
  /// losing focus. `controlTextDidEndEditing:`.
  ///
  /// [onChanged] has already fired with this list, including the token that
  /// ending the edit committed, so this is a notification rather than the
  /// place the list is read.
  final ValueChanged<List<String>>? onSubmitted;

  /// The grey text in the empty field. `NSTextField.placeholderString`.
  ///
  /// Defaults to null, which is the property's own default. Shown only while
  /// there are no [tokens], on both paths.
  final String? placeholder;

  /// How a token is drawn. `NSTokenField.tokenStyle`.
  ///
  /// Defaults to [CupertinoTokenStyle.automatic], which is the property's own
  /// default. Only the chip's shape survives into the composed field — see the
  /// class documentation.
  final CupertinoTokenStyle tokenStyle;

  /// The characters that end a token, as one string.
  ///
  /// `NSTokenField.tokenizingCharacterSet` is an `NSCharacterSet`, which has
  /// no form on the channel; the characters of this string make the set.
  ///
  /// Defaults to null, which is the class's own set —
  /// `NSTokenField.defaultTokenizingCharacterSet`, which the native side hands
  /// straight to the property rather than naming a character of its own. An
  /// *empty* string is not that: it is a set with nothing in it, so typing
  /// never commits a token and only Return does.
  final String? tokenizingCharacters;

  /// The completions the field may offer as the user types, or null for none.
  ///
  /// Defaults to null. The header is explicit that a delegate offering no
  /// completions means none are provided, so null is the class's own
  /// behaviour rather than this package's choice.
  ///
  /// The whole list crosses to the native side once and AppKit's filtering
  /// happens there, because
  /// `tokenField:completionsForSubstring:indexOfToken:indexOfSelectedItem:` is
  /// a synchronous delegate call that cannot await Dart. A completion matches
  /// when it starts with what has been typed, ignoring case and diacritics.
  ///
  /// Inert in the composed field — see the class documentation.
  final List<String>? completions;

  /// How long AppKit waits before offering [completions], in seconds.
  /// `NSTokenField.completionDelay`.
  ///
  /// Defaults to null, which is `NSTokenField.defaultCompletionDelay`. Zero
  /// offers completions immediately and a **negative** value disables
  /// completion altogether; both are the header's own meanings for the
  /// property, not conventions invented here.
  ///
  /// Inert in the composed field — see the class documentation.
  final double? completionDelay;

  /// Whether the field draws AppKit's plain border. `NSTextField.isBordered`.
  ///
  /// Defaults to false, which is the property's own default on `NSTextField`.
  /// False does not mean no frame: `isBordered` and `isBezeled` are two
  /// `NSCell` flags that exclude each other, and a token field left alone
  /// wears the bezel — the inset, shaded, focus-ringed box a Mac field
  /// actually shows. True swaps that bezel for the flat rectangle `isBordered`
  /// draws.
  ///
  /// Inert in the composed field — see the class documentation.
  final bool bordered;

  /// Whether the field can be used. `NSControl.isEnabled`.
  ///
  /// Defaults to true, which is the property's own default. A disabled
  /// `NSControl` refuses editing and first-responder status itself; the
  /// composed field disables its entry box and its chips' buttons.
  final bool enabled;

  @override
  State<CupertinoTokenField> createState() => _CupertinoTokenFieldState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IterableProperty<String>('tokens', tokens, ifEmpty: null));
    properties.add(StringProperty('placeholder', placeholder, defaultValue: null));
    properties.add(EnumProperty<CupertinoTokenStyle>('tokenStyle', tokenStyle));
    properties.add(
      StringProperty('tokenizingCharacters', tokenizingCharacters, defaultValue: null),
    );
    properties.add(IterableProperty<String>('completions', completions, defaultValue: null));
    properties.add(DoubleProperty('completionDelay', completionDelay, defaultValue: null));
    properties.add(FlagProperty('bordered', value: bordered, ifTrue: 'bordered'));
    properties.add(FlagProperty('enabled', value: enabled, ifFalse: 'disabled'));
  }
}

class _CupertinoTokenFieldState extends State<CupertinoTokenField> {
  /// What is typed and not yet a token, in the *composed* field only.
  ///
  /// The native field has no such thing: AppKit keeps the half-typed token in
  /// the field itself, between the tokens, which is part of why its editing
  /// model cannot be composed out of two widgets.
  final TextEditingController _pending = TextEditingController();

  @override
  void dispose() {
    _pending.dispose();
    super.dispose();
  }

  /// Whether an edit has anywhere to go.
  bool get _enabled => widget.enabled && widget.onChanged != null;

  /// Splits [text] into the tokens its delimiters closed and the text left
  /// over.
  ///
  /// Code units rather than characters, which is `NSCharacterSet`'s own
  /// granularity for a set built from a string. A token of nothing but
  /// whitespace is dropped: two delimiters in a row commit one token, not one
  /// and an empty one.
  (List<String>, String) _tokenize(String text) {
    final String delimiters = widget.tokenizingCharacters ?? _kComposedTokenizingCharacters;
    final Set<int> units = delimiters.codeUnits.toSet();
    final List<String> committed = <String>[];
    final StringBuffer pending = StringBuffer();
    for (int index = 0; index < text.length; index += 1) {
      final int unit = text.codeUnitAt(index);
      if (units.contains(unit)) {
        final String token = pending.toString().trim();
        if (token.isNotEmpty) {
          committed.add(token);
        }
        pending.clear();
        continue;
      }
      pending.writeCharCode(unit);
    }
    return (committed, pending.toString());
  }

  void _handleComposedChanged(String text) {
    final (List<String> committed, String remainder) = _tokenize(text);
    if (committed.isEmpty) {
      // Still inside one token. The entry box holds it, as the native field
      // holds its own half-typed token, and neither reports a list that has
      // not moved.
      return;
    }
    _pending.text = remainder;
    widget.onChanged?.call(<String>[...widget.tokens, ...committed]);
  }

  void _handleComposedSubmitted(String text) {
    // Return commits what is in the box, which is what it does in a real token
    // field, so the submitted list is never one token short of what the user
    // typed.
    final (List<String> committed, String remainder) = _tokenize(text);
    final String last = remainder.trim();
    final List<String> tokens = <String>[
      ...widget.tokens,
      ...committed,
      if (last.isNotEmpty) last,
    ];
    _pending.clear();
    if (tokens.length != widget.tokens.length) {
      widget.onChanged?.call(tokens);
    }
    widget.onSubmitted?.call(tokens);
  }

  void _handleComposedRemove(int index) {
    widget.onChanged?.call(List<String>.of(widget.tokens)..removeAt(index));
  }

  /// The shape the composed chip is drawn in, or null for no background.
  ///
  /// A translation of [CupertinoTokenStyle] into shapes rather than a drawing
  /// of AppKit's token: stadium for the rounded styles, a plain rectangle for
  /// the squared one, and nothing at all for the two the header calls plain.
  /// [CupertinoTokenStyle.plainSquared]'s "unless selected or highlighted" has
  /// no meaning here, because a chip cannot be selected.
  ShapeDecoration? _chipDecoration(BuildContext context) {
    final Color fill = CupertinoColors.tertiarySystemFill.resolveFrom(context);
    return switch (widget.tokenStyle) {
      CupertinoTokenStyle.none || CupertinoTokenStyle.plainSquared => null,
      CupertinoTokenStyle.squared => ShapeDecoration(
        color: fill,
        shape: const RoundedRectangleBorder(),
      ),
      CupertinoTokenStyle.automatic || CupertinoTokenStyle.rounded => ShapeDecoration(
        color: fill,
        shape: const StadiumBorder(),
      ),
    };
  }

  Widget _chip(BuildContext context, {required int index, required bool measuring}) {
    final TextStyle style = CupertinoTheme.of(context).textTheme.textStyle;
    final Widget label = Text(
      widget.tokens[index],
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    final Widget remove = CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size.zero,
      onPressed: measuring || !_enabled ? null : () => _handleComposedRemove(index),
      child: Icon(
        CupertinoIcons.xmark_circle_fill,
        // The glyph reads as part of the token's text rather than as a control
        // of its own, so it is the text's size and not a size of this
        // package's choosing.
        size: style.fontSize,
        color: CupertinoColors.secondaryLabel.resolveFrom(context),
      ),
    );

    final Widget contents = Padding(
      // Half the gap vertically, because the chip has to be shorter than the
      // space between two rows of chips for the rows to read as rows.
      padding: const EdgeInsets.symmetric(
        horizontal: _kComposedGap,
        vertical: _kComposedGap / 2,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Flexible(child: label),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: _kComposedGap / 2),
            child: remove,
          ),
        ],
      ),
    );

    if (_chipDecoration(context) case final ShapeDecoration decoration) {
      return DecoratedBox(decoration: decoration, child: contents);
    }
    return contents;
  }

  /// The field built out of this package's own widgets.
  ///
  /// This is both the fallback and, in its [measuring] form, the subtree whose
  /// layout fixes the platform view's box: a field with two lines of chips is
  /// taller, and it has to be taller by the same amount on a machine that
  /// renders natively and one that does not. The two differ only in whether
  /// they are wired up.
  Widget _composed(BuildContext context, {required bool measuring}) {
    final Widget entry = SizedBox(
      width: _kComposedEntryWidth,
      child: CupertinoTextField(
        controller: measuring ? null : _pending,
        // A real token field shows its placeholder only while it is empty, and
        // "empty" there means no tokens either.
        placeholder: widget.tokens.isEmpty ? widget.placeholder : null,
        enabled: _enabled,
        onChanged: measuring ? null : _handleComposedChanged,
        onSubmitted: measuring ? null : _handleComposedSubmitted,
      ),
    );

    final Widget flow = Wrap(
      spacing: _kComposedGap,
      runSpacing: _kComposedGap,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (int index = 0; index < widget.tokens.length; index += 1)
          _chip(context, index: index, measuring: measuring),
        entry,
      ],
    );

    if (!measuring) {
      return flow;
    }
    // The entry box is itself native-backed — CupertinoTextField renders an
    // NSTextField — so a measuring copy left on `auto` would embed a platform
    // view inside the invisible subtree whose only job is to be laid out.
    // Pinned to `never` it is Flutter-painted, and the box does not move: a
    // text field occupies the same space either way, which is the invariant
    // NativeMeasuredView exists to keep.
    return CupertinoNativeRendering(
      mode: CupertinoNativeRenderingMode.never,
      child: flow,
    );
  }

  @override
  Widget build(BuildContext context) {
    // No fallback reason. Every property of this widget lands on a real one of
    // `NSTokenField`, `NSTextField` or `NSControl` at this plugin's macOS 11
    // floor, so there is no configuration the system field cannot express —
    // the composed field is reached by platform, not by configuration.
    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.tokenField,
    )) {
      return _composed(context, measuring: false);
    }
    // The composed chips are also the measure: they lay out, they are never
    // painted, and the system field fills the box they produced.
    return NativeMeasuredView(
      sizedBy: _composed(context, measuring: true),
      child: NativeCupertinoTokenField(
        tokens: widget.tokens,
        placeholder: widget.placeholder,
        tokenStyle: widget.tokenStyle,
        tokenizingCharacters: widget.tokenizingCharacters,
        completions: widget.completions,
        completionDelay: widget.completionDelay,
        bordered: widget.bordered,
        enabled: _enabled,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
      ),
    );
  }
}
