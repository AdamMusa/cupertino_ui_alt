// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'native_text_field.dart';
library;

import 'package:flutter/widgets.dart';

import '../cupertino_token_field.dart';
import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoTokenField] as a real `NSTokenField`.
///
/// Not a public widget: [CupertinoTokenField] builds it when the running
/// system can supply the field, and composes a chip flow out of this
/// package's own widgets otherwise.
///
/// The division of labour is [NativeCupertinoTextField]'s, one level up: a
/// token field's value is a list rather than a string, so AppKit owns the
/// insertion point, the tokenizing, the completion list and the token menus,
/// and Dart owns the list. Every edit arrives through
/// `TokenFieldEvents.onChanged` as the whole list — `NSTokenField` reports its
/// `objectValue`, and the native side guards the assignment back down so the
/// echo of a keystroke never moves the caret.
///
/// There is no `fallbackReason` here. Every field of `TokenFieldProperties`
/// lands on a real property of `NSTokenField`, `NSTextField` or `NSControl` at
/// this plugin's macOS 11 floor, so there is no configuration a system token
/// field cannot express. The composed chip flow is reached by platform —
/// `CupertinoNativeBackend.shouldRenderNatively` already answers false off
/// macOS — rather than by configuration.
class NativeCupertinoTokenField extends StatefulWidget {
  /// Creates the native backing for a [CupertinoTokenField].
  const NativeCupertinoTokenField({
    super.key,
    required this.tokens,
    required this.placeholder,
    required this.tokenStyle,
    required this.tokenizingCharacters,
    required this.completions,
    required this.completionDelay,
    required this.bordered,
    required this.enabled,
    required this.onChanged,
    required this.onSubmitted,
  });

  /// The tokens, in order. `NSTokenField.objectValue`.
  final List<String> tokens;

  /// The grey text in the empty field. `NSTextField.placeholderString`.
  final String? placeholder;

  /// How a token is drawn. `NSTokenField.tokenStyle`.
  final CupertinoTokenStyle tokenStyle;

  /// The characters that end a token, or null for the class's own set.
  /// `NSTokenField.tokenizingCharacterSet`.
  final String? tokenizingCharacters;

  /// The completions the field may offer, or null for none.
  ///
  /// The whole list crosses once and the native side filters it, because
  /// `tokenField:completionsForSubstring:indexOfToken:indexOfSelectedItem:` is
  /// synchronous and cannot await Dart.
  final List<String>? completions;

  /// How long AppKit waits before offering completions, in seconds, or null
  /// for `NSTokenField.defaultCompletionDelay`.
  final double? completionDelay;

  /// Whether the field draws AppKit's plain border instead of its bezel.
  /// `NSTextField.isBordered`.
  final bool bordered;

  /// Whether the field can be used. `NSControl.isEnabled`.
  final bool enabled;

  /// Called with the whole token list after each edit.
  /// `controlTextDidChange:`, read back off `objectValue`.
  final ValueChanged<List<String>>? onChanged;

  /// Called with the whole token list when editing ends.
  /// `controlTextDidEndEditing:`.
  final ValueChanged<List<String>>? onSubmitted;

  @override
  State<NativeCupertinoTokenField> createState() => _NativeCupertinoTokenFieldState();
}

class _NativeCupertinoTokenFieldState extends State<NativeCupertinoTokenField>
    implements TokenFieldEvents {
  NativePropertyPush<TokenFieldProperties> _bind(String suffix) {
    TokenFieldEvents.setUp(this, messageChannelSuffix: suffix);
    return TokenFieldApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    TokenFieldEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onChanged(List<String> tokens) {
    // The field has already moved. Report where it moved to; the parent
    // decides whether the change sticks, and the rebuild pushes the
    // authoritative list back down. The native side suppresses a report that
    // would only repeat the list Dart already holds, so a keystroke inside a
    // token the user is still typing does not come up here.
    widget.onChanged?.call(tokens);
  }

  @override
  void onSubmitted(List<String> tokens) {
    // The list has already been reported through onChanged — the native side
    // sends it first, including the token that ending the edit committed — so
    // this is only the notification that editing is over.
    widget.onSubmitted?.call(tokens);
  }

  @override
  Widget build(BuildContext context) {
    final TokenFieldProperties properties = TokenFieldProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      tokens: widget.tokens,
      placeholder: widget.placeholder,
      tokenStyle: switch (widget.tokenStyle) {
        CupertinoTokenStyle.automatic => NativeTokenStyle.automatic,
        CupertinoTokenStyle.none => NativeTokenStyle.none,
        CupertinoTokenStyle.rounded => NativeTokenStyle.rounded,
        CupertinoTokenStyle.squared => NativeTokenStyle.squared,
        CupertinoTokenStyle.plainSquared => NativeTokenStyle.plainSquared,
      },
      tokenizingCharacters: widget.tokenizingCharacters,
      completions: widget.completions,
      completionDelay: widget.completionDelay,
      bordered: widget.bordered,
      enabled: widget.enabled,
    );

    // No semanticsLabel. A token field publishes an accessibility element per
    // token — which is what makes VoiceOver able to walk them — and naming the
    // platform view would flatten that tree into one element.
    return NativeControlView<TokenFieldProperties>(
      control: CupertinoNativeControl.tokenField,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
