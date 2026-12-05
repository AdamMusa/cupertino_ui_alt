// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../text_field.dart';
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

// The widget-facing NativeTextFieldChrome, declared next door and shared with
// the single-line field, carries the same name as the schema's own. Only the
// widget-facing one is named here — the wire form is reached through
// `toWire()` and never spelled out — so the generated one is hidden rather
// than prefixed.
import '../generated/cupertino_native.g.dart' hide NativeTextFieldChrome;
import '../native_codec.dart';
import '../native_control.dart';
import '../native_measured_view.dart';
import '../native_view.dart';
import 'native_text_field.dart' show NativeTextFieldChrome;

/// Renders a multiline [CupertinoTextField] as a real `UITextView` (iOS) or
/// `NSTextView` in an `NSScrollView` (macOS).
///
/// Not a public widget, and not a second widget in the API either: this is
/// what [CupertinoTextField] becomes when its `maxLines` is not 1. A text
/// field and a text view are two system controls serving one upstream API,
/// and which of them is behind the widget is a detail of how many lines the
/// caller asked for. See `NativeCupertinoTextField` for the single-line case;
/// the two are siblings and are meant to be read as a pair.
///
/// The division of labour is the one the single-line field already settled.
/// The system view owns the editing: the caret, the selection, the keyboard,
/// the edit menu, dictation, the magnifier, stylus handwriting on iOS, and
/// the services menu, Emoji & Symbols and the system undo stack on macOS.
/// Flutter keeps the contract: the [TextEditingController] stays the single
/// source of truth, [CupertinoTextField.onChanged] and
/// [CupertinoTextField.onSubmitted] fire from it, and the [FocusNode] still
/// says who has focus.
///
/// ## What is different from the single-line field
///
/// Three things, and only three.
///
/// The **placeholder is drawn by this package**. Neither `UITextView` nor
/// `NSTextView` has one — measured, and recorded in the schema's doc for
/// `TextViewProperties.placeholder` — so each platform adds a label subview
/// pinned to the text container's own origin and hides it the moment there is
/// text. It is the one part of this control that is not the system's.
///
/// The **Return key is a line break**, which is the point of a multiline
/// field. So [onSubmitted] fires only where [textInputAction] names something
/// that is not a newline, and in that case the native side swallows the
/// newline rather than inserting it *and* reporting it.
///
/// The **content height is reported back**. A text field is one line tall and
/// its height is its font's; a text view's content grows as the user types,
/// and Flutter cannot measure the native layout. [onContentHeightChanged]
/// carries that number up, and only when it changes.
///
/// Everything else — the echo guard on the text, the focus plumbing, the
/// chrome, the character limit — is the single-line field's arrangement,
/// copied rather than re-derived.
class NativeCupertinoTextView extends StatefulWidget {
  /// Creates the native backing for a multiline [CupertinoTextField].
  const NativeCupertinoTextView({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.sizedBy,
    required this.enabled,
    required this.readOnly,
    required this.autofocus,
    required this.keyboardType,
    required this.textInputAction,
    required this.textCapitalization,
    required this.textAlign,
    required this.autocorrect,
    required this.enableSuggestions,
    required this.smartDashes,
    required this.smartQuotes,
    required this.chrome,
    this.maxLines = 1,
    this.minLines,
    this.expands = false,
    this.scrollEnabled = true,
    this.placeholder,
    this.placeholderStyle,
    this.style,
    this.cursorColor,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth,
    this.borderRadius,
    this.padding = EdgeInsets.zero,
    this.maxLength,
    this.maxLengthEnforced = true,
    this.keyboardAppearance,
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.onTap,
    this.onContentHeightChanged,
  });

  /// The controller that holds the text. Never null on this path:
  /// [CupertinoTextField] always has an effective controller.
  final TextEditingController controller;

  /// The node that holds focus for this view.
  final FocusNode focusNode;

  /// The Flutter-painted subtree whose layout fixes this view's size.
  ///
  /// Upstream's own multiline field computes its height from the text style
  /// and the line count, so that arithmetic is not repeated natively: the box
  /// arrives from Flutter and the native view fills it. Measured, and the
  /// reason this is safe: `NSTextView.intrinsicContentSize` is `(-1, -1)` and
  /// `UITextView`'s is too, so neither view has a size of its own to disagree
  /// with.
  final Widget sizedBy;

  /// Whether the view accepts input at all.
  final bool enabled;

  /// Whether the text can be selected but not changed.
  final bool readOnly;

  /// Whether to take focus as soon as the view appears.
  final bool autofocus;

  /// The keyboard to raise.
  final TextInputType keyboardType;

  /// What the keyboard's action key should say and do.
  ///
  /// The one parameter whose meaning differs here. See [onSubmitted].
  final TextInputAction? textInputAction;

  /// How the keyboard should capitalise.
  final TextCapitalization textCapitalization;

  /// How the text sits in the view.
  final TextAlign textAlign;

  /// Whether to autocorrect.
  final bool autocorrect;

  /// Whether to offer predictive suggestions.
  final bool enableSuggestions;

  /// Whether the system turns "--" into a dash and straight quotes into curly
  /// ones, from upstream's `smartDashesType` and `smartQuotesType`.
  ///
  /// Carried rather than decided here: upstream defaults both to enabled
  /// unless `obscureText` is on, and a multiline field that quietly turned
  /// them off would behave differently from the same widget at `maxLines: 1`.
  final bool smartDashes;

  /// The quotes half of [smartDashes].
  final bool smartQuotes;

  /// Which chrome the view should wear.
  ///
  /// `system` means something different on each platform here, and that is
  /// not an inconsistency but a measurement. A Mac's multiline field is a
  /// bezeled `NSScrollView`, which is a real system box. iOS has no system
  /// box for a text view at all — `UITextView` has no `borderStyle` — so
  /// there the widget's own decoration is drawn instead. See
  /// `NativeTextViewView.applyDecoration` on each side.
  final NativeTextFieldChrome chrome;

  /// The tallest the view grows before its content starts scrolling, or null
  /// for [CupertinoTextField]'s "as tall as the text".
  ///
  /// Nothing native computes a height from this: the box comes from [sizedBy]
  /// like every other control here. It is carried so the native side knows
  /// whether the box can ever be shorter than the text, which is the one
  /// thing it cannot read off the box.
  final int? maxLines;

  /// The shortest the view is drawn, in lines, or null for one line's worth.
  ///
  /// Honoured entirely by [sizedBy]; carried so the native struct is complete.
  final int? minLines;

  /// Whether the view takes the whole height it is given rather than the
  /// height of its text.
  final bool expands;

  /// Whether the view may scroll its own content.
  ///
  /// False is a view that shows what fits and no more, which is what a
  /// `maxLines: null` field inside a scrolling parent wants: two scrollers
  /// nested in each other is the bug this exists to avoid. Upstream's
  /// [CupertinoTextField] has no such parameter — this comes from the
  /// routing, not from the caller.
  final bool scrollEnabled;

  /// The grey hint shown while the view is empty.
  ///
  /// Drawn by this package as a label subview, because neither system class
  /// has a placeholder. See the class doc.
  final String? placeholder;

  /// The style of that hint.
  ///
  /// Its colour and its size reach the native side, which is all a label
  /// needs; the rest of a [TextStyle] has nowhere to go on a hint that is one
  /// run of plain text. A style with no size falls back to the text's own, so
  /// the hint lines up with whatever replaces it.
  final TextStyle? placeholderStyle;

  /// The style of the text itself.
  ///
  /// Its `height` is carried too, unlike the single-line field's: a text view
  /// has many lines and a caller who set `height: 1.5` on a multiline field
  /// means it.
  final TextStyle? style;

  /// The caret colour. Maps to `tintColor` / `insertionPointColor`.
  final Color? cursorColor;

  /// The fill behind the text, from the widget's decoration.
  final Color? backgroundColor;

  /// The border colour, from the widget's decoration.
  final Color? borderColor;

  /// The border width, from the widget's decoration.
  final double? borderWidth;

  /// The corner radius, from the widget's decoration.
  final double? borderRadius;

  /// The inset between the border and the text.
  ///
  /// Applied as the text container's own inset natively rather than as a
  /// margin around the view, so the first glyph lands exactly where Flutter
  /// measured it.
  final EdgeInsets padding;

  /// The most characters the view accepts, enforced natively.
  final int? maxLength;

  /// Whether [maxLength] is a hard stop rather than advisory.
  final bool maxLengthEnforced;

  /// Whether the keyboard should be light or dark.
  final Brightness? keyboardAppearance;

  /// Called with the text after every edit.
  final ValueChanged<String>? onChanged;

  /// Called when the user triggers the keyboard's action key.
  ///
  /// Never fires for a plain Return. A text view's Return inserts a line
  /// break, so this is sent only where [textInputAction] names an action that
  /// is not a newline — `done`, `send`, `search`, `go` and the rest — and in
  /// that case the newline is swallowed rather than inserted. With
  /// [TextInputAction.newline], or with no action named at all, Return is
  /// just a Return and this never fires.
  final ValueChanged<String>? onSubmitted;

  /// Called when editing finishes.
  final VoidCallback? onEditingComplete;

  /// Called when the view is tapped.
  ///
  /// Reported by the native view through `TextViewEvents.onTap`, because the
  /// tap lands on the system control and never reaches Flutter's gesture
  /// arena.
  final VoidCallback? onTap;

  /// Called with the laid-out height of the text, in logical pixels, whenever
  /// it changes.
  ///
  /// The native side computes it — `sizeThatFits` on iOS, the layout
  /// manager's used rect plus the container inset on macOS — and sends it only
  /// when the number actually moves, because it is recomputed on every edit
  /// and an unchanged height would be a rebuild for nothing.
  final ValueChanged<double>? onContentHeightChanged;

  @override
  State<NativeCupertinoTextView> createState() => _NativeCupertinoTextViewState();
}

class _NativeCupertinoTextViewState extends State<NativeCupertinoTextView>
    implements TextViewEvents {
  /// The live platform view's host API, or null before it exists.
  ///
  /// Held whole rather than as its `setProperties` alone, for the same reason
  /// the single-line field does: Flutter's focus moving is told to the native
  /// view through [TextViewApi.focus] and [TextViewApi.unfocus].
  TextViewApi? _api;

  /// The value the native view last reported.
  ///
  /// Kept so an echo of the native side's own edit is not treated as a change
  /// coming from Dart, which is what would otherwise fire [onChanged] twice.
  TextEditingValue? _lastFromNative;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
    widget.focusNode.addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(NativeCupertinoTextView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_handleFocusChanged);
      widget.focusNode.addListener(_handleFocusChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    widget.focusNode.removeListener(_handleFocusChanged);
    super.dispose();
  }

  NativePropertyPush<TextViewProperties> _bind(String suffix) {
    TextViewEvents.setUp(this, messageChannelSuffix: suffix);
    final TextViewApi api = TextViewApi(messageChannelSuffix: suffix);
    _api = api;
    // The native view only exists now, so an autofocus — or a focus node that
    // was already holding focus when it was built — is honoured here.
    if (widget.autofocus || widget.focusNode.hasFocus) {
      api.focus();
    }
    return api.setProperties;
  }

  void _unbind(String suffix) {
    TextViewEvents.setUp(null, messageChannelSuffix: suffix);
    _api = null;
  }

  void _handleControllerChanged() {
    // A rebuild pushes the new text down; the native side ignores a value it
    // already holds, so an echo of its own edit costs nothing.
    setState(() {});
  }

  void _handleFocusChanged() {
    if (widget.focusNode.hasFocus) {
      _api?.focus();
    } else {
      _api?.unfocus();
    }
  }

  @override
  void onChanged(String text, int selectionStart, int selectionEnd) {
    final TextEditingValue value = TextEditingValue(
      text: text,
      selection: TextSelection(
        baseOffset: selectionStart.clamp(0, text.length),
        extentOffset: selectionEnd.clamp(0, text.length),
      ),
    );
    if (value == _lastFromNative) {
      return;
    }
    _lastFromNative = value;
    final bool textChanged = widget.controller.text != text;
    // Assigning `value` rather than `text` keeps the caret where the system
    // view put it; assigning text alone collapses the selection to the end.
    widget.controller.value = value;
    if (textChanged) {
      widget.onChanged?.call(text);
    }
  }

  @override
  void onTap() {
    widget.onTap?.call();
  }

  @override
  void onSubmitted(String text) {
    widget.onEditingComplete?.call();
    // The controller is the source of truth and has already been given every
    // edit, including the one that was in flight when the action key landed.
    widget.onSubmitted?.call(widget.controller.text);
  }

  @override
  void onFocusChange(bool focused) {
    if (focused && !widget.focusNode.hasFocus) {
      widget.focusNode.requestFocus();
    } else if (!focused && widget.focusNode.hasFocus) {
      widget.focusNode.unfocus();
    }
  }

  @override
  void onContentHeightChanged(double height) {
    // Straight through. Nothing here rebuilds on it: a caller who wants the
    // box to follow the text is the one who decides what to do with the
    // number, and growing this widget from inside it would fight the box
    // `sizedBy` fixes.
    widget.onContentHeightChanged?.call(height);
  }

  @override
  Widget build(BuildContext context) {
    final TextEditingValue value = widget.controller.value;
    final Brightness? keyboardAppearance = widget.keyboardAppearance;
    final TextViewProperties properties = TextViewProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      text: value.text,
      selectionStart: value.selection.isValid ? value.selection.start : value.text.length,
      selectionEnd: value.selection.isValid ? value.selection.end : value.text.length,
      placeholder: widget.placeholder,
      chrome: widget.chrome.toWire(),
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      keyboardType: _keyboardType(widget.keyboardType),
      textInputAction: _textInputAction(widget.textInputAction),
      textCapitalization: _textCapitalization(widget.textCapitalization),
      textAlign: _textAlign(widget.textAlign),
      autocorrect: widget.autocorrect,
      enableSuggestions: widget.enableSuggestions,
      smartDashes: widget.smartDashes,
      smartQuotes: widget.smartQuotes,
      maxLength: widget.maxLengthEnforced ? widget.maxLength : null,
      keyboardAppearance: keyboardAppearance == null
          ? null
          : NativeCodec.brightness(keyboardAppearance),
      maxLines: widget.maxLines,
      minLines: widget.minLines,
      expands: widget.expands,
      scrollEnabled: widget.scrollEnabled,
      fontSize: widget.style?.fontSize,
      fontWeight: NativeCodec.fontWeight(widget.style?.fontWeight),
      letterSpacing: widget.style?.letterSpacing,
      lineHeight: widget.style?.height,
      foregroundColor: NativeCodec.encodeColor(widget.style?.color, context),
      placeholderColor: NativeCodec.encodeColor(widget.placeholderStyle?.color, context),
      placeholderFontSize: widget.placeholderStyle?.fontSize,
      cursorColor: NativeCodec.encodeColor(widget.cursorColor, context),
      backgroundColor: NativeCodec.encodeColor(widget.backgroundColor, context),
      borderColor: NativeCodec.encodeColor(widget.borderColor, context),
      borderWidth: widget.borderWidth,
      borderRadius: widget.borderRadius,
      contentInsets: NativeCodec.insets(widget.padding),
    );

    return Semantics(
      textField: true,
      multiline: true,
      enabled: widget.enabled,
      label: widget.placeholder,
      child: NativeMeasuredView(
        sizedBy: widget.sizedBy,
        child: NativeControlView<TextViewProperties>(
          control: CupertinoNativeControl.textView,
          properties: properties,
          bind: _bind,
          unbind: _unbind,
        ),
      ),
    );
  }

  /// The keyboard the native side raises.
  ///
  /// [TextInputType] is a class rather than an enum and its own `toString` is
  /// not stable enough to parse, so the handful of types that map to a
  /// `UIKeyboardType` are named here and everything else is plain text.
  static NativeKeyboardType _keyboardType(TextInputType type) {
    if (type == TextInputType.number) {
      return NativeKeyboardType.number;
    }
    if (type == TextInputType.phone) {
      return NativeKeyboardType.phone;
    }
    if (type == TextInputType.emailAddress) {
      return NativeKeyboardType.email;
    }
    if (type == TextInputType.url) {
      return NativeKeyboardType.url;
    }
    if (type == TextInputType.visiblePassword) {
      return NativeKeyboardType.visiblePassword;
    }
    if (type == TextInputType.name) {
      return NativeKeyboardType.name;
    }
    if (type == TextInputType.streetAddress) {
      return NativeKeyboardType.streetAddress;
    }
    return NativeKeyboardType.text;
  }

  /// What the keyboard's action key does, or null when the caller named
  /// nothing and the system should pick.
  ///
  /// Null matters more here than it does for the single-line field: a null
  /// action is a Return that inserts a line break, which is what a multiline
  /// field with no stated action should do.
  static NativeTextInputAction? _textInputAction(TextInputAction? action) {
    if (action == null) {
      return null;
    }
    return switch (action) {
      TextInputAction.none => NativeTextInputAction.noAction,
      TextInputAction.unspecified => NativeTextInputAction.unspecified,
      TextInputAction.done => NativeTextInputAction.done,
      TextInputAction.go => NativeTextInputAction.go,
      TextInputAction.search => NativeTextInputAction.search,
      TextInputAction.send => NativeTextInputAction.send,
      TextInputAction.next => NativeTextInputAction.next,
      TextInputAction.previous => NativeTextInputAction.previous,
      TextInputAction.continueAction => NativeTextInputAction.continueAction,
      TextInputAction.join => NativeTextInputAction.join,
      TextInputAction.route => NativeTextInputAction.route,
      TextInputAction.emergencyCall => NativeTextInputAction.emergencyCall,
      TextInputAction.newline => NativeTextInputAction.newline,
    };
  }

  /// How the keyboard capitalises.
  static NativeTextCapitalization _textCapitalization(TextCapitalization capitalization) {
    return switch (capitalization) {
      TextCapitalization.none => NativeTextCapitalization.off,
      TextCapitalization.words => NativeTextCapitalization.words,
      TextCapitalization.sentences => NativeTextCapitalization.sentences,
      TextCapitalization.characters => NativeTextCapitalization.characters,
    };
  }

  /// How the text sits in the view.
  static NativeTextAlign _textAlign(TextAlign align) {
    return switch (align) {
      TextAlign.left => NativeTextAlign.left,
      TextAlign.right => NativeTextAlign.right,
      TextAlign.center => NativeTextAlign.center,
      TextAlign.justify => NativeTextAlign.justify,
      TextAlign.start => NativeTextAlign.start,
      TextAlign.end => NativeTextAlign.end,
    };
  }
}
