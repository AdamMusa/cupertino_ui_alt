// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../text_field.dart';
/// @docImport '../../search_field.dart';
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
// The schema's own NativeTextFieldChrome carries the same name as the
// widget-facing one declared below, which [CupertinoTextField] already uses,
// so the wire form is reached through a prefix.
import '../generated/cupertino_native.g.dart' as wire;
import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_measured_view.dart';
import '../native_view.dart';
// For the bar above the keyboard, which a focused field carries as its own
// `inputAccessoryView` rather than as a widget of its own. Its items are a
// toolbar's items, encoded by the toolbar's own backend so that an accessory
// item and a toolbar item cannot reach UIKit two different ways.
import '../cupertino_keyboard_accessory.dart';
import '../cupertino_toolbar.dart' show CupertinoToolbarItem;
import 'native_toolbar.dart' show NativeCupertinoToolbar;
// For CupertinoSearchTextField's own default itemColor, which
// searchFallbackReason compares against. The fork's CupertinoColors is the one
// the widget's default is written in, so this is the class the comparison has
// to use -- package:flutter's own would never compare equal to it.
import '../../colors.dart';
// For the two glyphs CupertinoSearchTextField defaults its icons to, which
// searchFallbackReason compares against.
import '../../icons.dart';
// For OverlayVisibilityMode, which CupertinoTextField hands down as the mode
// itself rather than as an index, so the conversion can be exhaustive.
import '../../text_field.dart' show OverlayVisibilityMode;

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

  /// This chrome as the native side reads it.
  wire.NativeTextFieldChrome toWire() {
    return switch (this) {
      NativeTextFieldChrome.system => wire.NativeTextFieldChrome.system,
      NativeTextFieldChrome.none => wire.NativeTextFieldChrome.plain,
      NativeTextFieldChrome.custom => wire.NativeTextFieldChrome.custom,
    };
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
    required this.smartDashes,
    required this.smartQuotes,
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
    this.clearButtonMode = OverlayVisibilityMode.never,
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

  /// Whether the system turns "--" into a dash and straight quotes into curly
  /// ones, from upstream's `smartDashesType` and `smartQuotesType`.
  ///
  /// Carried rather than left to the platform, because the two platforms
  /// disagree with each other and macOS disagrees with upstream. Measured:
  /// `UITextField` leaves both at `.default`, which the keyboard usually
  /// reads as "on"; a macOS field editor defaults both to **false**, so the
  /// AppKit field was substituting nothing at all. Neither honoured an
  /// explicit `SmartQuotesType.disabled`.
  final bool smartDashes;

  /// The quotes half of [smartDashes].
  final bool smartQuotes;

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

  /// When to show the clear button.
  final OverlayVisibilityMode clearButtonMode;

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
  ///
  /// Reported by the native field through `TextFieldEvents.onTap`, because the
  /// tap lands on the system control and never reaches Flutter's gesture
  /// arena.
  final VoidCallback? onTap;

  /// Why this configuration cannot be rendered by a system text field, or null
  /// if it can.
  ///
  /// The list is long because [CupertinoTextField]'s surface is, and every
  /// entry is a property the system field has no way to honour. A field
  /// configured with any of them keeps upstream's [EditableText] and behaves
  /// exactly as it does upstream, rather than quietly losing the property.
  ///
  /// [multiline] says the caller is routing to [NativeCupertinoTextView]
  /// rather than to a system text field, which is what `maxLines != 1` means
  /// now that there is a `UITextView` behind it. The three line-count entries
  /// below stop being reasons in that case; every other entry still is,
  /// because a text view can express no more of them than a text field can.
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
    required bool multiline,
    required bool searchStyle,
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
    // The corners of the decoration's radius, read under both text directions
    // and asked two questions below. See [_cornerRadii].
    final List<Radius> corners = _cornerRadii(decoration?.borderRadius);
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'inputFormatters run in Dart, and UITextField accepts or rejects an edit '
          'synchronously': inputFormatters != null,
      // A multi-line field is a UITextView, which is a different control with
      // a different contract, so it does not belong behind this one -- but it
      // is no longer a reason to stay on the Flutter path either. When
      // [multiline] is true the caller has already decided to route to
      // NativeCupertinoTextView, and these three are that control's to honour.
      'maxLines is not 1; a system text field is single-line':
          !multiline && maxLines != 1,
      'minLines is set': !multiline && minLines != null,
      'expands is set': !multiline && expands,
      // A search field is single-line on both platforms: UISearchTextField
      // and NSSearchField are both text fields, and neither has a multi-line
      // form to route to.
      'a search field cannot be multi-line': multiline && searchStyle,
      'prefix is a widget, and leftView cannot hold one': prefix != null,
      'suffix is a widget, and rightView cannot hold one': suffix != null,
      'strutStyle is set; the system field has one line metric': strutStyle != null,
      'selectionControls is set; the system field draws its own handles':
          selectionControls != null,
      'contextMenuBuilder is custom; the system field has its own edit menu':
          !defaultContextMenu && contextMenuBuilder != null,
      // The other half of "not the default builder", and not the same answer.
      // A null builder is upstream's way of saying *no* edit menu: measured in
      // the SDK, EditableText hands a null builder to TextSelectionOverlay,
      // whose showToolbar returns before inserting anything, so no toolbar is
      // ever shown. TextFieldProperties has no context-menu member, so a
      // suppressed menu cannot be asked for -- a system field shows the system
      // edit menu and there is nothing to turn it off with.
      'contextMenuBuilder is null, which suppresses the edit menu; the system '
          'field has no way to be told that': !defaultContextMenu && contextMenuBuilder == null,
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
      // A decoration the native field cannot express. The wire carries four
      // things — a flat backgroundColor, a borderColor, a borderWidth and one
      // borderRadius — so a fill, a uniform `Border` and one circular corner
      // radius are expressible, which is exactly what the default decoration
      // is. Everything else below is a shape those four cannot draw.
      'decoration has a gradient, an image or a shadow':
          decoration != null &&
          (decoration.gradient != null ||
              decoration.image != null ||
              decoration.boxShadow != null),
      'decoration has a backgroundBlendMode; the fill crosses the wire as one '
          'flat colour': decoration?.backgroundBlendMode != null,
      'decoration is a circle; the system field is a rounded rectangle':
          decoration?.shape == BoxShape.circle,
      'decoration has a non-uniform border': decoration?.border != null &&
          !decoration!.border!.isUniform,
      // Not refused for being directional any more. That entry existed
      // because upstream's own build method read the border as
      // `widget.decoration?.border as Border?` and threw on a
      // `BorderDirectional` — so there was no painted rendering of one for a
      // native rendering to match. #70 fixed the cast, both classes render,
      // and the call sites read a uniform one of either. What is left is a
      // third-party `BoxBorder` subclass, which nothing here can take apart.
      'decoration has a border that is neither a Border nor a '
              'BorderDirectional':
          decoration?.border != null &&
          decoration!.border is! Border &&
          decoration.border is! BorderDirectional,
      // The radius, by contrast, *is* resolved by the call sites, so only the
      // part the one wire radius cannot carry is refused — and the two halves
      // of "uniform" are two entries, so the reason says which one failed.
      'decoration has corner radii that differ; the system field has one '
          'corner radius': corners.toSet().length > 1,
      'decoration has an elliptical corner radius; the system field\'s corners '
          'are circular': corners.any((Radius radius) => radius.x != radius.y),
    });
  }

  /// The four corners of [radius], under both text directions.
  ///
  /// [BoxDecoration.borderRadius] is a [BorderRadiusGeometry], so what arrives
  /// may be a [BorderRadiusDirectional] — which has no `topLeft` until it is
  /// resolved — or, through `+`, something assembled from one of each, which
  /// resolves to different corners each way round. Only one radius crosses the
  /// wire, so the question is whether the four corners agree; and whether they
  /// agree does not depend on which direction names which corner, which is why
  /// this function can answer it without being told the direction.
  ///
  /// Both resolutions are read all the same, and the caller's test has to hold
  /// for every corner in the list. For a [BorderRadius] or a
  /// [BorderRadiusDirectional] the second resolution is the first permuted and
  /// adds nothing; for an assembled one it is the case where uniformity holds
  /// in one direction and not the other, and refusing that is right — this
  /// function is static and does not know which direction the field is in.
  static List<Radius> _cornerRadii(BorderRadiusGeometry? radius) {
    if (radius == null) {
      return const <Radius>[];
    }
    final List<Radius> corners = <Radius>[];
    for (final TextDirection direction in TextDirection.values) {
      final BorderRadius resolved = radius.resolve(direction);
      corners.add(resolved.topLeft);
      corners.add(resolved.topRight);
      corners.add(resolved.bottomLeft);
      corners.add(resolved.bottomRight);
    }
    return corners;
  }

  /// Why this configuration cannot be rendered by a system *search* field, or
  /// null if it can.
  ///
  /// [CupertinoSearchTextField] reaches this same backend through a door of
  /// its own, with properties [CupertinoTextField] does not have — and so with
  /// questions [fallbackReason] cannot be asked. It answers these first and
  /// then delegates the rest.
  ///
  /// Every one of them comes back to the same fact: a system search field
  /// brings its own box, its own magnifier on the left and its own clear
  /// button on the right, and draws all three in its own colour at its own
  /// size. That is why the search field's native path hands down no `leftView`
  /// or `rightView` — doing that would draw each glyph twice — and the
  /// consequence is that a caller who replaced either icon, in appearance or
  /// in behaviour, asked for something no system search field can be told.
  ///
  /// The two icons are still built on the native path: they are what the box
  /// is measured from, so a native search field is exactly as tall as the
  /// painted one would have been.
  ///
  /// The box is the same story, measured in the Swift rather than assumed.
  /// Both platform views **return before reading any of the decoration** when
  /// the field is a search field:
  ///
  ///  * `ios/Classes/Views/NativeTextFieldView.swift` sets `borderStyle =
  ///    .roundedRect` and returns;
  ///  * `macos/Classes/Views/NativeTextFieldView.swift` turns the bezel on and
  ///    returns.
  ///
  /// So `backgroundColor`, `borderRadius` and a `decoration` crossed the wire
  /// to code that reads none of them — and they got past [fallbackReason],
  /// which is where this was first looked for, because a plain fill, a uniform
  /// border and a uniform radius really are expressible *for a text field*.
  ///
  /// `itemColor` and `itemSize` fail one step earlier: they are not on the
  /// wire at all. They reach the two icons through an `IconTheme` the painted
  /// path installs, and the native path has no icons of its own to theme, so
  /// the values never left Dart.
  ///
  /// All five are refused here instead. That costs a search field with a
  /// background colour its native form, which is a real cost for a very
  /// ordinary argument — but the alternative is the colour being dropped,
  /// which is the thing this package exists not to do. See #70.
  static String? searchFallbackReason({
    required Object? onSuffixTap,
    required Widget prefixIcon,
    required Widget suffixIcon,
    required Color? backgroundColor,
    required Object? borderRadius,
    required Object? decoration,
    required Color itemColor,
    required double itemSize,
  }) {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      // UISearchTextField's clear button clears the field, which is exactly
      // what the default suffix does. A caller who put their own behaviour on
      // it means something else by that button.
      'onSuffixTap replaces the clear button\'s behaviour': onSuffixTap != null,
      'prefixIcon is not the search field\'s own magnifier; the system field '
          'draws that glyph itself': !isSystemSearchIcon(prefixIcon, CupertinoIcons.search),
      'suffixIcon is not the search field\'s own clear button; the system field '
          'draws that glyph itself':
          !isSystemSearchIcon(suffixIcon, CupertinoIcons.xmark_circle_fill),
      // The three ways to name a box of your own. decoration excludes each of
      // the other two by the widget's own asserts, but backgroundColor and
      // borderRadius may be named together, so two of these can fire at once.
      'backgroundColor is set; the box is the system search field\'s own':
          backgroundColor != null,
      'borderRadius is set; the box is the system search field\'s own':
          borderRadius != null,
      'decoration is set; the box is the system search field\'s own':
          decoration != null,
      // Compared against the constructor's own defaults rather than against
      // null, because both arguments are non-nullable and always have a value.
      'itemColor is not the default; the system draws its glyphs in its own '
          'colour': itemColor != CupertinoColors.secondaryLabel,
      'itemSize is not the default; the system draws its glyphs at its own '
          'size': itemSize != 20.0,
    });
  }

  /// Whether [icon] is the [glyph] [CupertinoSearchTextField]'s constructor
  /// puts there itself, wearing nothing the caller added.
  ///
  /// Compared field by field, which is not how it looks like it should be
  /// written. `prefixIcon == const Icon(CupertinoIcons.search)` reads correctly
  /// and is always false: [Icon] does not override `==`, so equality is
  /// identity, and const *widget* instances are not canonicalised here.
  /// Measured both ways on this toolchain — `identical` and `==` are both false
  /// for two syntactically identical `const Icon`s in the same function under
  /// `flutter test`, and both are true under `flutter test
  /// --no-track-widget-creation`. The widget-creation transformer gives every
  /// widget constructor call its own creation location and that location is
  /// part of the constant, so the two are two objects. An `==` here would
  /// therefore refuse every search field in debug and accept them all in
  /// release, which is worse than either. A plain const class, and [IconData]
  /// itself, do canonicalise; it is only the widget.
  ///
  /// Every other field has to be null rather than merely equal to the
  /// default's, because the magnifier a system search field draws is the
  /// system's: the same glyph recoloured, resized or shadowed is as
  /// inexpressible as a different glyph.
  static bool isSystemSearchIcon(Widget icon, IconData glyph) {
    return icon is Icon &&
        icon.icon == glyph &&
        icon.key == null &&
        icon.size == null &&
        icon.fill == null &&
        icon.weight == null &&
        icon.grade == null &&
        icon.opticalSize == null &&
        icon.color == null &&
        icon.shadows == null &&
        icon.semanticLabel == null &&
        icon.textDirection == null &&
        icon.applyTextScaling == null &&
        icon.blendMode == null &&
        icon.fontWeight == null;
  }

  @override
  State<NativeCupertinoTextField> createState() => _NativeCupertinoTextFieldState();
}

class _NativeCupertinoTextFieldState extends State<NativeCupertinoTextField>
    implements TextFieldEvents {
  /// The live platform view's host API, or null before it exists.
  ///
  /// Held whole rather than as its `setProperties` alone, because this field is
  /// the one control with methods of its own: Flutter's focus moving is told to
  /// the native field through [TextFieldApi.focus] and
  /// [TextFieldApi.unfocus].
  TextFieldApi? _api;

  /// The value the native field last reported.
  ///
  /// Kept so an echo of the native side's own edit is not treated as a change
  /// coming from Dart, which is what would otherwise fire [onChanged] twice.
  TextEditingValue? _lastFromNative;

  /// Which revision of the caller's text the native field has been sent.
  ///
  /// Bumped in [_handleControllerChanged] only when the change is not the
  /// echo of a keystroke the field originated, so the platform view can tell
  /// "the caller assigned this" from "this is my own edit coming back". See
  /// #76 and [TextFieldProperties.textRevision].
  int _textRevision = 0;

  /// The accessory bar this field has been given to carry, if any.
  ///
  /// Read in [build], because it is an inherited dependency, and kept so that
  /// [_handleFocusChanged] can claim and release it without a rebuild. Null
  /// where there is no [CupertinoKeyboardAccessory] above this field, and on
  /// AppKit, where there is no keyboard for a bar to sit above.
  CupertinoKeyboardAccessoryHandle? _accessory;

  /// Whether this field is the one drawing the accessory bar right now.
  bool _claimed = false;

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
    _releaseAccessory();
    widget.controller.removeListener(_handleControllerChanged);
    widget.focusNode.removeListener(_handleFocusChanged);
    super.dispose();
  }

  NativePropertyPush<TextFieldProperties> _bind(String suffix) {
    TextFieldEvents.setUp(this, messageChannelSuffix: suffix);
    final TextFieldApi api = TextFieldApi(messageChannelSuffix: suffix);
    _api = api;
    // The native field only exists now, so an autofocus — or a focus node that
    // was already holding focus when it was built — is honoured here.
    if (widget.autofocus || widget.focusNode.hasFocus) {
      api.focus();
      // A field built already focused never gets a focus *change*, so the bar
      // has to be claimed here too.
      _claimAccessory();
    }
    return api.setProperties;
  }

  void _unbind(String suffix) {
    TextFieldEvents.setUp(null, messageChannelSuffix: suffix);
    _api = null;
  }

  void _handleControllerChanged() {
    // An echo must not push. This used to rebuild unconditionally, on the
    // reasoning that "the native side ignores a value it already holds, so an
    // echo of its own edit costs nothing" -- which holds only while the user
    // types slower than the round trip. Type faster and the echo for 'hell'
    // reaches a field that now holds 'hello75', the native guard sees two
    // different strings, and the stale one is assigned over the newer. Three
    // of seven characters measured lost on an iPhone 17e; the painted field
    // took all seven from the same injection. See #76.
    //
    // The field already holds this text, so there is nothing to send: the
    // rebuild existed only to send it. Skipping it also removes one widget
    // rebuild per keystroke.
    if (widget.controller.value == _lastFromNative) {
      return;
    }
    _textRevision += 1;
    setState(() {});
  }

  void _handleFocusChanged() {
    if (widget.focusNode.hasFocus) {
      _api?.focus();
      _claimAccessory();
    } else {
      _api?.unfocus();
      _releaseAccessory();
    }
  }

  /// Takes the accessory bar, so [CupertinoKeyboardAccessory] stops composing
  /// one: this field's `inputAccessoryView` is a real `UIToolbar` and UIKit is
  /// drawing it above the keyboard.
  void _claimAccessory() {
    final CupertinoKeyboardAccessoryHandle? accessory = _accessory;
    if (accessory == null || _claimed) {
      return;
    }
    _claimed = true;
    accessory.claim(this);
  }

  /// Gives the bar back. Called on losing focus and on the way out, and it has
  /// to be both: a field disposed while focused would otherwise leave the
  /// composed bar suppressed with nothing drawing one.
  void _releaseAccessory() {
    final CupertinoKeyboardAccessoryHandle? accessory = _accessory;
    if (accessory == null || !_claimed) {
      return;
    }
    _claimed = false;
    accessory.release(this);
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
    // field put it; assigning text alone collapses the selection to the end.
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
    // edit, including the one that was in flight when the return key landed.
    widget.onSubmitted?.call(widget.controller.text);
  }

  @override
  void onAccessoryItemPressed(int index) {
    // Routed through the handle rather than read out of a local copy of the
    // items, so the range check and the "spacers never report" rule live in one
    // place, shared with the composed bar.
    _accessory?.pressed(index);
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
  Widget build(BuildContext context) {
    // AppKit has no keyboard for a bar to sit above, so the properties are not
    // sent there and nothing is claimed; `CupertinoKeyboardAccessory` composes
    // nothing on a Mac either, because the window inset is always zero. The
    // platform views read the two properties and ignore them, which is belt
    // and braces for exactly this.
    final CupertinoKeyboardAccessoryHandle? accessory = CupertinoNativeBackend.isAppKit
        ? null
        : CupertinoKeyboardAccessory.maybeOf(context);
    if (accessory != _accessory) {
      // The subtree moved under a different bar, or out from under one. Give
      // the old one back before taking the new.
      _releaseAccessory();
      _accessory = accessory;
      if (widget.focusNode.hasFocus) {
        _claimAccessory();
      }
    }
    final TextEditingValue value = widget.controller.value;
    final Brightness? keyboardAppearance = widget.keyboardAppearance;
    final TextFieldProperties properties = TextFieldProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      text: value.text,
      textRevision: _textRevision,
      inputAccessoryItems: accessory == null
          ? null
          : <NativeToolbarItem>[
              for (final CupertinoToolbarItem item in accessory.items)
                NativeCupertinoToolbar.slot(item),
            ],
      inputAccessoryTintColor: accessory == null
          ? null
          : NativeCodec.encodeColor(accessory.itemColor, context),
      selectionStart: value.selection.isValid ? value.selection.start : value.text.length,
      selectionEnd: value.selection.isValid ? value.selection.end : value.text.length,
      placeholder: widget.placeholder,
      searchStyle: widget.searchStyle,
      chrome: widget.chrome.toWire(),
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      obscureText: widget.obscureText,
      keyboardType: _keyboardType(widget.keyboardType),
      textInputAction: _textInputAction(widget.textInputAction),
      textCapitalization: _textCapitalization(widget.textCapitalization),
      textAlign: _textAlign(widget.textAlign),
      autocorrect: widget.autocorrect,
      enableSuggestions: widget.enableSuggestions,
      smartDashes: widget.smartDashes,
      smartQuotes: widget.smartQuotes,
      maxLength: widget.maxLengthEnforced ? widget.maxLength : null,
      clearButtonMode: _clearButtonMode(widget.clearButtonMode),
      keyboardAppearance: keyboardAppearance == null
          ? null
          : NativeCodec.brightness(keyboardAppearance),
      autofillHint: _autofillHint(widget.autofillHints),
      fontSize: widget.style?.fontSize,
      fontWeight: NativeCodec.fontWeight(widget.style?.fontWeight),
      letterSpacing: widget.style?.letterSpacing,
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

    return Focus(
      // The caller's node, attached to the focus tree. Without this it is
      // attached to nothing: `focusNode.requestFocus()` cannot find a scope to
      // ask, so it returns having done nothing, `_handleFocusChanged` never
      // fires, and the native field is never told to become first responder.
      // Measured rather than reasoned about -- see #75, where a painted field
      // raised a 328-point keyboard from the same call and a native one
      // reported `hasFocus == false`.
      //
      // The whole native path hangs off this one widget. Both directions of
      // the focus mirror -- Flutter asking the system field for first
      // responder, and `onFocusChange` telling Flutter the system took it --
      // run through the node's listeners, and neither ran before.
      //
      // No `onKeyEvent`: a key that reaches here reached the Flutter view
      // rather than the platform view, so it is not a keystroke the system
      // field is handling, and swallowing it would break the traversal this
      // node exists to enable.
      focusNode: widget.focusNode,
      // Both this and `_bind`'s direct `api.focus()` stay, and that is not a
      // duplicate. They cover the two orders the first frame can happen in:
      // this one gives the *Flutter* node focus, which is what a `FocusScope`
      // and the traversal see, while `_bind`'s call reaches the native field
      // when the platform view is created after the node already took focus
      // and the listener found `_api` still null. `becomeFirstResponder` twice
      // is harmless; a field that never becomes first responder is not.
      autofocus: widget.autofocus,
      // `includeSemantics: false` because the Semantics below is this field's
      // own, and a focus node's node would wrap rather than merge with it.
      includeSemantics: false,
      child: Semantics(
        textField: true,
        enabled: widget.enabled,
        label: widget.placeholder,
        child: NativeMeasuredView(
          sizedBy: widget.sizedBy,
          child: NativeControlView<TextFieldProperties>(
            control: widget.searchStyle
                ? CupertinoNativeControl.searchTextField
                : CupertinoNativeControl.textField,
            properties: properties,
            bind: _bind,
            unbind: _unbind,
          ),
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

  /// How the text sits in the field.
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

  /// When the clear button appears.
  ///
  /// Exhaustive over [OverlayVisibilityMode], so a case added upstream stops
  /// this compiling rather than silently becoming `never`. It used to switch
  /// over `OverlayVisibilityMode.index`, which could do neither.
  static NativeOverlayVisibilityMode _clearButtonMode(OverlayVisibilityMode mode) {
    return switch (mode) {
      OverlayVisibilityMode.never => NativeOverlayVisibilityMode.never,
      OverlayVisibilityMode.editing => NativeOverlayVisibilityMode.editing,
      OverlayVisibilityMode.notEditing => NativeOverlayVisibilityMode.notEditing,
      OverlayVisibilityMode.always => NativeOverlayVisibilityMode.always,
    };
  }

  /// The first autofill hint the native side knows, or null.
  ///
  /// `UITextField` takes one `textContentType`, not a list, so the first hint
  /// that maps wins — which matches how Flutter's own engine treats the list.
  static NativeAutofillHint? _autofillHint(List<String> hints) {
    for (final String hint in hints) {
      if (_autofillHints[hint] case final NativeAutofillHint mapped) {
        return mapped;
      }
    }
    return null;
  }

  /// The [AutofillHints] values that have a `UITextContentType`.
  ///
  /// All thirty `AutofillHints` values that have a `UITextContentType`, which
  /// is what `NativeAutofillHint` mirrors. A hint outside this map gets no
  /// content type at all, rather than a content type for something adjacent:
  /// a `streetAddressLine1` field filled with a whole address would be worse
  /// than one the system leaves alone.
  static const Map<String, NativeAutofillHint> _autofillHints = <String, NativeAutofillHint>{
    'name': NativeAutofillHint.name,
    'namePrefix': NativeAutofillHint.namePrefix,
    'givenName': NativeAutofillHint.givenName,
    'middleName': NativeAutofillHint.middleName,
    'familyName': NativeAutofillHint.familyName,
    'nameSuffix': NativeAutofillHint.nameSuffix,
    'nickname': NativeAutofillHint.nickname,
    'jobTitle': NativeAutofillHint.jobTitle,
    'organizationName': NativeAutofillHint.organizationName,
    'location': NativeAutofillHint.location,
    'fullStreetAddress': NativeAutofillHint.fullStreetAddress,
    'streetAddressLine1': NativeAutofillHint.streetAddressLine1,
    'streetAddressLine2': NativeAutofillHint.streetAddressLine2,
    'addressCity': NativeAutofillHint.addressCity,
    'addressState': NativeAutofillHint.addressState,
    'addressCityAndState': NativeAutofillHint.addressCityAndState,
    'countryName': NativeAutofillHint.countryName,
    'postalCode': NativeAutofillHint.postalCode,
    'telephoneNumber': NativeAutofillHint.telephoneNumber,
    'email': NativeAutofillHint.email,
    'url': NativeAutofillHint.url,
    'creditCardNumber': NativeAutofillHint.creditCardNumber,
    'username': NativeAutofillHint.username,
    'password': NativeAutofillHint.password,
    'newPassword': NativeAutofillHint.newPassword,
    'oneTimeCode': NativeAutofillHint.oneTimeCode,
    'birthday': NativeAutofillHint.birthday,
    'birthdayDay': NativeAutofillHint.birthdayDay,
    'birthdayMonth': NativeAutofillHint.birthdayMonth,
    'birthdayYear': NativeAutofillHint.birthdayYear,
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
