// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../text_field.dart';
/// @docImport '../../search_field.dart';
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_measured_view.dart';
import '../native_view.dart';

/// Which box a native text field should draw around itself.
enum NativeTextFieldChrome {
  /// The system field's own: `UITextField.borderStyle = .roundedRect`, and a
  /// bezeled `NSTextField` with the system focus ring.
  ///
  /// This is what [CupertinoTextField]'s default decoration is an imitation
  /// of, so a field that kept that default gets the real thing instead —
  /// including, on iOS 26 and macOS 26, the material the system field adopts
  /// there without this package knowing anything about it. That is the whole
  /// argument for rendering natively, and painting Flutter's rounded
  /// rectangle onto a system field would have thrown it away.
  system,

  /// No box at all, for [CupertinoTextField.borderless].
  none,

  /// The caller's own decoration, drawn on the field's layer.
  ///
  /// A caller who passed a decoration asked for that box specifically, so the
  /// system bezel would be the wrong answer and is turned off.
  custom;

  /// Which chrome [decoration] asks for, given whether it is the default one.
  static NativeTextFieldChrome of({
    required Object? decoration,
    required bool isDefault,
  }) {
    if (decoration == null) {
      return NativeTextFieldChrome.none;
    }
    return isDefault ? NativeTextFieldChrome.system : NativeTextFieldChrome.custom;
  }
}

/// Renders a [CupertinoTextField] as a real `UITextField` (iOS) or
/// `NSTextField` (macOS).
///
/// Not a public widget.
///
/// A text field is the one control where the Flutter widget is not only a
/// painter: it owns an editing value, a selection, a composing range and an
/// autofill contract. So the division of labour here is explicit.
///
/// The system field owns the editing: the caret, the selection, the keyboard,
/// the selection toolbar, dictation, the magnifier, stylus handwriting, the
/// password manager's AutoFill sheet and the strong-password suggestion. Those
/// are the parts Flutter reimplements and cannot reach — a Flutter text field
/// can never offer the real AutoFill sheet, because that sheet is offered by
/// `UITextField` to `textContentType`, not by an app.
///
/// Flutter keeps the contract: the [TextEditingController] stays the single
/// source of truth, [CupertinoTextField.onChanged] and
/// [CupertinoTextField.onSubmitted] fire from it, and the [FocusNode] still
/// says who has focus. Every keystroke the system field takes is reported back
/// and written into the controller, and anything written into the controller
/// from Dart is pushed down — guarded on the native side, so a value that is
/// already there never resets the caret.
class NativeCupertinoTextField extends StatefulWidget {
  /// Creates the native backing for a [CupertinoTextField].
  const NativeCupertinoTextField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.sizedBy,
    required this.enabled,
    required this.readOnly,
    required this.obscureText,
    required this.autofocus,
    required this.keyboardType,
    required this.textInputAction,
    required this.textCapitalization,
    required this.textAlign,
    required this.autocorrect,
    required this.enableSuggestions,
    required this.searchStyle,
    required this.chrome,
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
    this.clearButtonMode = 0,
    this.keyboardAppearance,
    this.autofillHints = const <String>[],
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.onTap,
  });

  /// The controller that holds the text. Never null on this path:
  /// [CupertinoTextField] always has an effective controller.
  final TextEditingController controller;

  /// The node that holds focus for this field.
  final FocusNode focusNode;

  /// The Flutter-painted subtree whose layout fixes this field's size.
  final Widget sizedBy;

  /// Whether the field accepts input at all.
  final bool enabled;

  /// Whether the text can be selected but not changed.
  final bool readOnly;

  /// Whether to hide the text. Maps to `isSecureTextEntry`.
  final bool obscureText;

  /// Whether to take focus as soon as the field appears.
  final bool autofocus;

  /// The keyboard to raise.
  final TextInputType keyboardType;

  /// What the keyboard's action key should say and do.
  final TextInputAction? textInputAction;

  /// How the keyboard should capitalise.
  final TextCapitalization textCapitalization;

  /// How the text sits in the field.
  final TextAlign textAlign;

  /// Whether to autocorrect.
  final bool autocorrect;

  /// Whether to offer predictive suggestions.
  final bool enableSuggestions;

  /// Whether to use `UISearchTextField` / `NSSearchField` rather than the
  /// plain field.
  ///
  /// This is what makes [CupertinoSearchTextField] native: the search variants
  /// bring the magnifier glyph, the clear button and — on iOS 26 — the search
  /// field's own glass, none of which has to be configured.
  final bool searchStyle;

  /// Which chrome the field should wear.
  final NativeTextFieldChrome chrome;

  /// The grey hint shown while the field is empty.
  final String? placeholder;

  /// The style of that hint.
  final TextStyle? placeholderStyle;

  /// The style of the text itself.
  final TextStyle? style;

  /// The caret colour. Maps to `tintColor`.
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
  final EdgeInsets padding;

  /// The most characters the field accepts, enforced by the system field.
  final int? maxLength;

  /// Whether [maxLength] is a hard stop rather than advisory.
  final bool maxLengthEnforced;

  /// When to show the clear button: 0 never, 1 editing, 2 not editing,
  /// 3 always. Matches `OverlayVisibilityMode.index`.
  final int clearButtonMode;

  /// Whether the keyboard should be light or dark.
  final Brightness? keyboardAppearance;

  /// Flutter's autofill hints, mapped to `textContentType` natively.
  final List<String> autofillHints;

  /// Called with the text after every edit.
  final ValueChanged<String>? onChanged;

  /// Called when the user triggers the keyboard's action key.
  final ValueChanged<String>? onSubmitted;

  /// Called when editing finishes.
  final VoidCallback? onEditingComplete;

  /// Called when the field is tapped.
  final VoidCallback? onTap;

  /// Why this configuration cannot be rendered by a system text field, or null
  /// if it can.
  ///
  /// The list is long because [CupertinoTextField]'s surface is, and every
  /// entry is a property the system field has no way to honour. A field
  /// configured with any of them keeps upstream's [EditableText] and behaves
  /// exactly as it does upstream, rather than quietly losing the property.
  ///
  /// `inputFormatters` is the important one. A formatter is a Dart function
  /// that may rewrite the text on every keystroke, and `UITextField` decides
  /// whether to accept an edit synchronously, inside
  /// `shouldChangeCharactersIn`. Nothing can run Dart there. Reporting the
  /// edit, formatting it and pushing the result back would show the
  /// unformatted text for a frame on every key, so a field with formatters
  /// stays on the Flutter path. [CupertinoTextField.maxLength] is exempt: it
  /// becomes a native character limit rather than a formatter.
  static String? fallbackReason({
    required Object? inputFormatters,
    required int? maxLines,
    required int? minLines,
    required bool expands,
    required Object? prefix,
    required Object? suffix,
    required Object? strutStyle,
    required Object? selectionControls,
    required Object? contextMenuBuilder,
    required Object? spellCheckConfiguration,
    required Object? magnifierConfiguration,
    required Object? contentInsertionConfiguration,
    required Object? undoController,
    required Object? scrollController,
    required Object? restorationId,
    required bool? showCursor,
    required double cursorWidth,
    required double? cursorHeight,
    required bool enableInteractiveSelection,
    required Object? obscuringCharacter,
    required Object? textAlignVertical,
    required BoxDecoration? decoration,
    required bool defaultContextMenu,
  }) {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'inputFormatters run in Dart, and UITextField accepts or rejects an edit '
          'synchronously': inputFormatters != null,
      // A multi-line field is a UITextView, which is a different control with
      // a different contract; it does not belong behind this one.
      'maxLines is not 1; a system text field is single-line': maxLines != 1,
      'minLines is set': minLines != null,
      'expands is set': expands,
      'prefix is a widget, and leftView cannot hold one': prefix != null,
      'suffix is a widget, and rightView cannot hold one': suffix != null,
      'strutStyle is set; the system field has one line metric': strutStyle != null,
      'selectionControls is set; the system field draws its own handles':
          selectionControls != null,
      'contextMenuBuilder is custom; the system field has its own edit menu':
          !defaultContextMenu && contextMenuBuilder != null,
      'spellCheckConfiguration is set; the system field spell-checks itself':
          spellCheckConfiguration != null,
      'magnifierConfiguration is set; the system field has its own loupe':
          magnifierConfiguration != null,
      'contentInsertionConfiguration is set': contentInsertionConfiguration != null,
      'undoController is set; the system field owns its own undo stack':
          undoController != null,
      'scrollController is set; nothing can be attached to the system field\'s '
          'scrolling': scrollController != null,
      'restorationId is set; state restoration goes through EditableText':
          restorationId != null,
      'showCursor is set explicitly': showCursor != null,
      'cursorWidth is not the default': cursorWidth != 2.0,
      'cursorHeight is set': cursorHeight != null,
      'enableInteractiveSelection is off': !enableInteractiveSelection,
      'obscuringCharacter is not the default; the system field has one bullet':
          obscuringCharacter != null && obscuringCharacter != '•',
      'textAlignVertical is set; the system field centres its one line':
          textAlignVertical != null,
      // A decoration the native field cannot express: a gradient, an image, a
      // shadow, or a border whose sides differ. A uniform border and a fill
      // are expressible and are what the default decoration is.
      'decoration has a gradient, an image or a shadow':
          decoration != null &&
          (decoration.gradient != null ||
              decoration.image != null ||
              decoration.boxShadow != null),
      'decoration has a non-uniform border': decoration?.border != null &&
          !decoration!.border!.isUniform,
    });
  }

  @override
  State<NativeCupertinoTextField> createState() => _NativeCupertinoTextFieldState();
}

class _NativeCupertinoTextFieldState extends State<NativeCupertinoTextField> {
  MethodChannel? _channel;

  /// The value the native field last reported.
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
  void didUpdateWidget(NativeCupertinoTextField oldWidget) {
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

  void _handleControllerChanged() {
    // A rebuild pushes the new text down; the native side ignores a value it
    // already holds, so an echo of its own edit costs nothing.
    setState(() {});
  }

  void _handleFocusChanged() {
    if (widget.focusNode.hasFocus) {
      _channel?.invokeMethod<void>('focus');
    } else {
      _channel?.invokeMethod<void>('unfocus');
    }
  }

  void _handleEvent(String event, Object? arguments) {
    switch (event) {
      case 'onChanged':
        if (arguments case final Map<Object?, Object?> map) {
          _applyNativeValue(map);
        }
      case 'onSubmitted':
        widget.onEditingComplete?.call();
        widget.onSubmitted?.call(widget.controller.text);
      case 'onFocusChange':
        if (arguments case final bool focused) {
          if (focused && !widget.focusNode.hasFocus) {
            widget.focusNode.requestFocus();
          } else if (!focused && widget.focusNode.hasFocus) {
            widget.focusNode.unfocus();
          }
        }
      case 'onTap':
        widget.onTap?.call();
    }
  }

  void _applyNativeValue(Map<Object?, Object?> map) {
    final String text = map['text'] as String? ?? '';
    final int start = map['selectionStart'] as int? ?? text.length;
    final int end = map['selectionEnd'] as int? ?? start;
    final TextEditingValue value = TextEditingValue(
      text: text,
      selection: TextSelection(
        baseOffset: start.clamp(0, text.length),
        extentOffset: end.clamp(0, text.length),
      ),
    );
    if (value == _lastFromNative) {
      return;
    }
    _lastFromNative = value;
    final bool textChanged = widget.controller.text != text;
    // Assigning `value` rather than `text` keeps the caret where the system
    // field put it; assigning text alone collapses the selection to the end.
    widget.controller.value = value;
    if (textChanged) {
      widget.onChanged?.call(text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextEditingValue value = widget.controller.value;
    final Map<String, Object?> properties = <String, Object?>{
      ...NativeCodec.themeProperties(context),
      'text': value.text,
      'selectionStart': value.selection.isValid ? value.selection.start : value.text.length,
      'selectionEnd': value.selection.isValid ? value.selection.end : value.text.length,
      'placeholder': widget.placeholder,
      'searchStyle': widget.searchStyle,
      'chrome': widget.chrome.name,
      'enabled': widget.enabled,
      'readOnly': widget.readOnly,
      'obscureText': widget.obscureText,
      'keyboardType': _keyboardTypeName(widget.keyboardType),
      'textInputAction': widget.textInputAction?.name,
      'textCapitalization': widget.textCapitalization.name,
      'textAlign': widget.textAlign.name,
      'textDirection': NativeCodec.encodeTextDirection(Directionality.of(context)),
      'autocorrect': widget.autocorrect,
      'enableSuggestions': widget.enableSuggestions,
      'maxLength': widget.maxLengthEnforced ? widget.maxLength : null,
      'clearButtonMode': widget.clearButtonMode,
      'keyboardAppearance': widget.keyboardAppearance?.name,
      'autofillHint': _contentType(widget.autofillHints),
      'fontSize': widget.style?.fontSize,
      'fontWeight': widget.style?.fontWeight?.index,
      'letterSpacing': widget.style?.letterSpacing,
      'foregroundColor': NativeCodec.encodeColor(widget.style?.color, context),
      'placeholderColor': NativeCodec.encodeColor(widget.placeholderStyle?.color, context),
      'placeholderFontSize': widget.placeholderStyle?.fontSize,
      'cursorColor': NativeCodec.encodeColor(widget.cursorColor, context),
      'backgroundColor': NativeCodec.encodeColor(widget.backgroundColor, context),
      'borderColor': NativeCodec.encodeColor(widget.borderColor, context),
      'borderWidth': widget.borderWidth,
      'borderRadius': widget.borderRadius,
      'contentInsets': <double>[
        widget.padding.left,
        widget.padding.top,
        widget.padding.right,
        widget.padding.bottom,
      ],
    };

    return Semantics(
      textField: true,
      enabled: widget.enabled,
      label: widget.placeholder,
      child: NativeMeasuredView(
        sizedBy: widget.sizedBy,
        child: NativeControlView(
          control: widget.searchStyle
              ? CupertinoNativeControl.searchTextField
              : CupertinoNativeControl.textField,
          properties: properties,
          onEvent: _handleEvent,
          onCreated: (MethodChannel channel) {
            _channel = channel;
            if (widget.autofocus || widget.focusNode.hasFocus) {
              channel.invokeMethod<void>('focus');
            }
          },
        ),
      ),
    );
  }

  /// The keyboard name the native side switches on.
  ///
  /// [TextInputType]'s own `toString` is not stable enough to parse, so the
  /// handful of types that map to a `UIKeyboardType` are named here.
  static String _keyboardTypeName(TextInputType type) {
    if (type == TextInputType.number) {
      return 'number';
    }
    if (type == TextInputType.phone) {
      return 'phone';
    }
    if (type == TextInputType.emailAddress) {
      return 'email';
    }
    if (type == TextInputType.url) {
      return 'url';
    }
    if (type == TextInputType.visiblePassword) {
      return 'visiblePassword';
    }
    if (type == TextInputType.name) {
      return 'name';
    }
    if (type == TextInputType.streetAddress) {
      return 'streetAddress';
    }
    return 'text';
  }

  /// The first autofill hint the native side knows, or null.
  ///
  /// `UITextField` takes one `textContentType`, not a list, so the first hint
  /// that maps wins — which matches how Flutter's own engine treats the list.
  static String? _contentType(List<String> hints) {
    for (final String hint in hints) {
      if (_contentTypes.contains(hint)) {
        return hint;
      }
    }
    return null;
  }

  /// The [AutofillHints] values that have a `UITextContentType`.
  static const Set<String> _contentTypes = <String>{
    'name',
    'namePrefix',
    'givenName',
    'middleName',
    'familyName',
    'nameSuffix',
    'nickname',
    'jobTitle',
    'organizationName',
    'location',
    'fullStreetAddress',
    'streetAddressLine1',
    'streetAddressLine2',
    'addressCity',
    'addressState',
    'addressCityAndState',
    'countryName',
    'postalCode',
    'telephoneNumber',
    'email',
    'url',
    'creditCardNumber',
    'username',
    'password',
    'newPassword',
    'oneTimeCode',
    'birthday',
    'birthdayDay',
    'birthdayMonth',
    'birthdayYear',
  };
}

/// Marks the subtree in which a [CupertinoTextField] should be backed by the
/// system's *search* field rather than its plain one.
///
/// [CupertinoSearchTextField] builds a [CupertinoTextField] and wraps it in
/// one of these. It is a scope rather than a parameter so that
/// [CupertinoTextField]'s constructor stays character for character the one
/// `package:cupertino_ui` declares — this package adds backends, not API.
class NativeSearchFieldScope extends InheritedWidget {
  /// Marks [child]'s text field as a search field.
  const NativeSearchFieldScope({super.key, required super.child});

  /// Whether [context] is inside one.
  static bool of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<NativeSearchFieldScope>() != null;
  }

  @override
  bool updateShouldNotify(NativeSearchFieldScope oldWidget) => false;
}
