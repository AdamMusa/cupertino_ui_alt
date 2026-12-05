// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'button.dart';
import 'colors.dart';
import 'icons.dart';
import 'localizations.dart';
import 'native/backends/native_text_field.dart';
import 'native/native_backend.dart';
import 'native/native_control.dart';
import 'text_field.dart';
import 'theme.dart';

export 'package:flutter/services.dart' show SmartDashesType, SmartQuotesType;

// The fraction of the height of the search text field after which its contents
// completely fade out when resized on scroll.
//
// Eyeballed on an iPhone 15 simulator running iOS 17.5.
const double _kMinHeightBeforeTotalTransparency = 4 / 5;

// The maximum icon size of the prefix icon of a focused search field before it
// is hidden in higher accessibility text scale modes.
//
// Eyeballed on an iPhone 15 simulator running iOS 17.5.
const double _kMaxPrefixIconSize = 30.0;

/// A [CupertinoTextField] that mimics the look and behavior of UIKit's
/// `UISearchTextField`.
///
/// This control defaults to showing the basic parts of a `UISearchTextField`,
/// like the 'Search' placeholder, prefix-ed Search icon, and suffix-ed
/// X-Mark icon.
///
/// To control the text that is displayed in the text field, use the
/// [controller]. For example, to set the initial value of the text field, use
/// a [controller] that already contains some text such as:
///
/// <callout-box>
///
/// This examples shows how to provide initial text to a [CupertinoSearchTextField]
/// using the [controller] property.
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro cupertino_ui.dartpad_guide}
///
/// {@example /example/lib/search_field/cupertino_search_field.0.dart#body}
///
/// </callout-box>
///
/// It is recommended to pass a [ValueChanged<String>] to both [onChanged] and
/// [onSubmitted] parameters in order to be notified once the value of the
/// field changes or is submitted by the keyboard:
///
/// <callout-box>
///
/// This examples shows how to be notified of field changes or submitted text from
/// a [CupertinoSearchTextField].
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro cupertino_ui.dartpad_guide}
///
/// {@example /example/lib/search_field/cupertino_search_field.1.dart#body}
///
/// </callout-box>
///
/// See also:
///
///  * <https://developer.apple.com/design/human-interface-guidelines/ios/bars/search-bars/>
class CupertinoSearchTextField extends StatefulWidget {
  /// Creates a [CupertinoTextField] that mimics the look and behavior of
  /// UIKit's `UISearchTextField`.
  ///
  /// Similar to [CupertinoTextField], to provide a prefilled text entry, pass
  /// in a [TextEditingController] with an initial value to the [controller]
  /// parameter.
  ///
  /// The [onChanged] parameter takes a [ValueChanged<String>] which is invoked
  /// upon a change in the text field's value.
  ///
  /// The [onSubmitted] parameter takes a [ValueChanged<String>] which is
  /// invoked when the keyboard submits.
  ///
  /// To provide a hint placeholder text that appears when the text entry is
  /// empty, pass a [String] to the [placeholder] parameter. This defaults to
  /// 'Search'.
  // TODO(DanielEdrisian): Localize the 'Search' placeholder.
  ///
  /// The [style] and [placeholderStyle] properties allow changing the style of
  /// the text and placeholder of the text field. [placeholderStyle] defaults
  /// to the gray [CupertinoColors.secondaryLabel] iOS color.
  ///
  /// To set the text field's background color and border radius, pass a
  /// [BoxDecoration] to the [decoration] parameter. This defaults to the
  /// default translucent tertiarySystemFill iOS color and 9 px corner radius.
  // TODO(DanielEdrisian): Must make border radius continuous, see
  // https://github.com/flutter/flutter/issues/13914.
  ///
  /// The [itemColor] and [itemSize] properties allow changing the icon color
  /// and icon size of the search icon (prefix) and X-Mark (suffix).
  /// They default to [CupertinoColors.secondaryLabel] and `20.0`.
  ///
  /// The [padding], [prefixInsets], and [suffixInsets] let you set the padding
  /// insets for text, the search icon (prefix), and the X-Mark icon (suffix).
  /// They default to values that replicate the `UISearchTextField` look. These
  /// default fields were determined using the comparison tool in
  /// https://github.com/flutter/platform_tests/.
  ///
  /// To customize the prefix icon, pass a [Widget] to [prefixIcon]. This
  /// defaults to the search icon.
  ///
  /// To customize the suffix icon, pass an [Icon] to [suffixIcon]. This
  /// defaults to the X-Mark.
  ///
  /// To dictate when the X-Mark (suffix) should be visible, a.k.a. only on when
  /// editing, not editing, on always, or on never, pass a
  /// [OverlayVisibilityMode] to [suffixMode]. This defaults to only on when
  /// editing.
  ///
  /// To customize the X-Mark (suffix) action, pass a [VoidCallback] to
  /// [onSuffixTap]. This defaults to clearing the text.
  const CupertinoSearchTextField({
    super.key,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.style,
    this.placeholder,
    this.placeholderStyle,
    this.decoration,
    this.backgroundColor,
    this.borderRadius,
    this.keyboardType = TextInputType.text,
    this.padding = const EdgeInsetsDirectional.fromSTEB(5.5, 8, 5.5, 8),
    this.itemColor = CupertinoColors.secondaryLabel,
    this.itemSize = 20.0,
    this.prefixInsets = const EdgeInsetsDirectional.fromSTEB(6, 8, 0, 8),
    this.prefixIcon = const Icon(CupertinoIcons.search),
    this.suffixInsets = const EdgeInsetsDirectional.fromSTEB(0, 8, 5, 8),
    this.suffixIcon = const Icon(CupertinoIcons.xmark_circle_fill),
    this.suffixMode = OverlayVisibilityMode.editing,
    this.onSuffixTap,
    this.restorationId,
    this.focusNode,
    this.smartQuotesType,
    this.smartDashesType,
    this.enableIMEPersonalizedLearning = true,
    this.autofocus = false,
    this.onTap,
    this.autocorrect = true,
    this.enabled,
    this.cursorWidth = 2.0,
    this.cursorHeight,
    this.cursorRadius = const Radius.circular(2.0),
    this.cursorOpacityAnimates = true,
    this.cursorColor,
  }) : assert(
         !((decoration != null) && (backgroundColor != null)),
         'Cannot provide both a background color and a decoration\n'
         'The backgroundColor argument is just a shorthand for '
         '"decoration: BoxDecoration(color: backgroundColor)".\n'
         'To use both a backgroundColor and other decoration properties, set the color in the BoxDecoration instead.',
       ),
       assert(
         !((decoration != null) && (borderRadius != null)),
         'Cannot provide both a border radius and a decoration\n'
         'The borderRadius argument is just a shorthand for '
         '"decoration: BoxDecoration(borderRadius: borderRadius)".\n'
         'To use both a radius and other decoration properties, set the radius in the BoxDecoration instead.',
       );

  /// Controls the text being edited.
  ///
  /// Similar to [CupertinoTextField], to provide a prefilled text entry, pass
  /// in a [TextEditingController] with an initial value to the [controller]
  /// parameter. Defaults to creating its own [TextEditingController].
  final TextEditingController? controller;

  /// Invoked upon user input.
  final ValueChanged<String>? onChanged;

  /// Invoked upon keyboard submission.
  final ValueChanged<String>? onSubmitted;

  /// Allows changing the style of the text.
  ///
  /// Defaults to the gray [CupertinoColors.secondaryLabel] iOS color.
  final TextStyle? style;

  /// A hint placeholder text that appears when the text entry is empty.
  ///
  /// Defaults to 'Search' localized in each supported language.
  final String? placeholder;

  /// Sets the style of the placeholder of the text field.
  ///
  /// Defaults to the gray [CupertinoColors.secondaryLabel] iOS color.
  final TextStyle? placeholderStyle;

  /// Sets the decoration for the text field.
  ///
  /// This property is automatically set using the [backgroundColor] and
  /// [borderRadius] properties, which both have default values. Therefore,
  /// [decoration] has a default value upon building the widget. It is designed
  /// to mimic the look of a `UISearchTextField`.
  final BoxDecoration? decoration;

  /// Set the [decoration] property's background color.
  ///
  /// Can't be set along with the [decoration]. Defaults to the translucent
  /// [CupertinoColors.tertiarySystemFill] iOS color.
  final Color? backgroundColor;

  /// Sets the [decoration] property's border radius.
  ///
  /// Can't be set along with the [decoration]. Defaults to 9 px circular
  /// corner radius.
  // TODO(DanielEdrisian): Must make border radius continuous, see
  // https://github.com/flutter/flutter/issues/13914.
  final BorderRadius? borderRadius;

  /// The keyboard type for this search field.
  ///
  /// Defaults to [TextInputType.text].
  final TextInputType? keyboardType;

  /// Sets the padding insets for the text and placeholder.
  ///
  /// Defaults to padding that replicates the `UISearchTextField` look. The
  /// inset values were determined using the comparison tool in
  /// https://github.com/flutter/platform_tests/.
  final EdgeInsetsGeometry padding;

  /// Sets the color for the suffix and prefix icons.
  ///
  /// Defaults to [CupertinoColors.secondaryLabel].
  final Color itemColor;

  /// Sets the base icon size for the suffix and prefix icons.
  ///
  /// The size of the icon is scaled using the accessibility font scale
  /// settings. Defaults to `20.0`.
  final double itemSize;

  /// Sets the padding insets for the suffix.
  ///
  /// Defaults to padding that replicates the `UISearchTextField` suffix look.
  /// The inset values were determined using the comparison tool in
  /// https://github.com/flutter/platform_tests/.
  final EdgeInsetsGeometry prefixInsets;

  /// Sets a prefix widget.
  ///
  /// Defaults to an [Icon] widget with the [CupertinoIcons.search] icon.
  final Widget prefixIcon;

  /// Sets the padding insets for the prefix.
  ///
  /// Defaults to padding that replicates the `UISearchTextField` prefix look.
  /// The inset values were determined using the comparison tool in
  /// https://github.com/flutter/platform_tests/.
  final EdgeInsetsGeometry suffixInsets;

  /// Sets the suffix widget's icon.
  ///
  /// Defaults to the X-Mark [CupertinoIcons.xmark_circle_fill]. "To change the
  /// functionality of the suffix icon, provide a custom onSuffixTap callback
  /// and specify an intuitive suffixIcon.
  final Icon suffixIcon;

  /// Dictates when the X-Mark (suffix) should be visible.
  ///
  /// Defaults to only on when editing.
  final OverlayVisibilityMode suffixMode;

  /// Sets the X-Mark (suffix) action.
  ///
  /// Defaults to clearing the text. The suffix action is customizable
  /// so that users can override it with other functionality, that isn't
  /// necessarily clearing text.
  final VoidCallback? onSuffixTap;

  /// {@macro cupertino_ui.textfield.restorationId}
  final String? restorationId;

  /// {@macro flutter.widgets.Focus.focusNode}
  final FocusNode? focusNode;

  /// {@macro flutter.widgets.editableText.autofocus}
  final bool autofocus;

  /// {@macro cupertino_ui.textfield.onTap}
  final VoidCallback? onTap;

  /// Whether to enable autocorrection.
  ///
  /// Defaults to true.
  final bool autocorrect;

  /// Whether to allow the platform to automatically format quotes.
  ///
  /// This flag only affects iOS, where it is equivalent to [`UITextSmartQuotesType`](https://developer.apple.com/documentation/uikit/uitextsmartquotestype?language=objc).
  ///
  /// When set to [SmartQuotesType.enabled], it passes
  /// [`UITextSmartQuotesTypeYes`](https://developer.apple.com/documentation/uikit/uitextsmartquotestype/uitextsmartquotestypeyes?language=objc),
  /// and when set to [SmartQuotesType.disabled], it passes
  /// [`UITextSmartQuotesTypeNo`](https://developer.apple.com/documentation/uikit/uitextsmartquotestype/uitextsmartquotestypeno?language=objc).
  ///
  /// If set to null, [SmartQuotesType.enabled] will be used.
  ///
  /// As an example of what this does, a standard vertical double quote
  /// character will be automatically replaced by a left or right double quote
  /// depending on its position in a word.
  ///
  /// Defaults to null.
  ///
  /// See also:
  ///
  ///  * [smartDashesType]
  ///  * <https://developer.apple.com/documentation/uikit/uitextinputtraits>
  final SmartQuotesType? smartQuotesType;

  /// Whether to allow the platform to automatically format dashes.
  ///
  /// This flag only affects iOS versions 11 and above, where it is equivalent to [`UITextSmartDashesType`](https://developer.apple.com/documentation/uikit/uitextsmartdashestype?language=objc).
  ///
  /// When set to [SmartDashesType.enabled], it passes
  /// [`UITextSmartDashesTypeYes`](https://developer.apple.com/documentation/uikit/uitextsmartdashestype/uitextsmartdashestypeyes?language=objc),
  /// and when set to [SmartDashesType.disabled], it passes
  /// [`UITextSmartDashesTypeNo`](https://developer.apple.com/documentation/uikit/uitextsmartdashestype/uitextsmartdashestypeno?language=objc).
  ///
  /// If set to null, [SmartDashesType.enabled] will be used.
  ///
  /// As an example of what this does, two consecutive hyphen characters will be
  /// automatically replaced with one en dash, and three consecutive hyphens
  /// will become one em dash.
  ///
  /// Defaults to null.
  ///
  /// See also:
  ///
  ///  * [smartQuotesType]
  ///  * <https://developer.apple.com/documentation/uikit/uitextinputtraits>
  final SmartDashesType? smartDashesType;

  /// {@macro flutter.services.TextInputConfiguration.enableIMEPersonalizedLearning}
  final bool enableIMEPersonalizedLearning;

  /// Disables the text field when false.
  ///
  /// Text fields in disabled states have a light grey background and don't
  /// respond to touch events including the [prefixIcon] and [suffixIcon] button.
  final bool? enabled;

  /// {@macro flutter.widgets.editableText.cursorWidth}
  final double cursorWidth;

  /// {@macro flutter.widgets.editableText.cursorHeight}
  final double? cursorHeight;

  /// {@macro flutter.widgets.editableText.cursorRadius}
  final Radius cursorRadius;

  /// {@macro flutter.widgets.editableText.cursorOpacityAnimates}
  final bool cursorOpacityAnimates;

  /// The color to use when painting the cursor.
  final Color? cursorColor;

  @override
  State<StatefulWidget> createState() => _CupertinoSearchTextFieldState();
}

class _CupertinoSearchTextFieldState extends State<CupertinoSearchTextField> with RestorationMixin {
  /// Default value for the border radius. Radius value was determined using the
  /// comparison tool in https://github.com/flutter/platform_tests/.
  final BorderRadius _kDefaultBorderRadius = const BorderRadius.all(Radius.circular(9.0));

  RestorableTextEditingController? _controller;
  FocusNode? _focusNode;

  TextEditingController get _effectiveController => widget.controller ?? _controller!.value;
  FocusNode get _effectiveFocusNode => widget.focusNode ?? _focusNode!;

  ScrollNotificationObserverState? _scrollNotificationObserver;
  late double _scaledIconSize;
  double _fadeExtent = 0.0;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _createLocalController();
    }
    if (widget.focusNode == null) {
      _focusNode = FocusNode();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scrollNotificationObserver?.removeListener(_handleScrollNotification);
    _scrollNotificationObserver = ScrollNotificationObserver.maybeOf(context);
    _scrollNotificationObserver?.addListener(_handleScrollNotification);
  }

  @override
  void didUpdateWidget(CupertinoSearchTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller == null && oldWidget.controller != null) {
      _createLocalController(oldWidget.controller!.value);
    } else if (widget.controller != null && oldWidget.controller == null) {
      unregisterFromRestoration(_controller!);
      _controller!.dispose();
      _controller = null;
    }
    if (widget.focusNode == null && oldWidget.focusNode != null) {
      _focusNode = FocusNode();
    } else if (widget.focusNode != null && oldWidget.focusNode == null) {
      _focusNode!.dispose();
      _focusNode = null;
    }
  }

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    if (_controller != null) {
      _registerController();
    }
  }

  @override
  void dispose() {
    if (_scrollNotificationObserver != null) {
      _scrollNotificationObserver!.removeListener(_handleScrollNotification);
      _scrollNotificationObserver = null;
    }
    if (widget.focusNode == null) {
      _focusNode?.dispose();
    }
    if (widget.controller == null) {
      _controller?.dispose();
    }
    super.dispose();
  }

  void _registerController() {
    assert(_controller != null);
    registerForRestoration(_controller!, 'controller');
  }

  void _createLocalController([TextEditingValue? value]) {
    assert(_controller == null);
    _controller = value == null
        ? RestorableTextEditingController()
        : RestorableTextEditingController.fromValue(value);
    if (!restorePending) {
      _registerController();
    }
  }

  @override
  String? get restorationId => widget.restorationId;

  void _defaultOnSuffixTap() {
    final bool textChanged = _effectiveController.text.isNotEmpty;
    _effectiveController.clear();
    if (widget.onChanged != null && textChanged) {
      widget.onChanged!(_effectiveController.text);
    }
  }

  void _handleScrollNotification(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification) {
      final double currentHeight = context.size?.height ?? 0.0;
      setState(() {
        _fadeExtent = _calculateScrollOpacity(
          currentHeight,
          _scaledIconSize + math.max(widget.prefixInsets.vertical, widget.suffixInsets.vertical),
        );
      });
    }
  }

  static double _calculateScrollOpacity(double currentHeight, double maxHeight) {
    final double thresholdHeight = maxHeight * _kMinHeightBeforeTotalTransparency;
    if (currentHeight >= maxHeight) {
      return 0.0;
    } else if (currentHeight <= thresholdHeight) {
      return 1.0;
    } else {
      final double range = maxHeight - thresholdHeight;
      final double progress = (currentHeight - thresholdHeight) / range;
      return 1.0 - progress;
    }
  }

  // Animate the top padding so that the contents of the search field
  // move upwards when the search text field is resized on scroll.
  EdgeInsetsGeometry _animatedInsets(BuildContext context, EdgeInsetsGeometry insets) {
    final EdgeInsets currentInsets = insets.resolve(Directionality.of(context));
    final EdgeInsetsGeometry? animatedInsets = EdgeInsetsGeometry.lerp(
      insets,
      currentInsets.copyWith(top: currentInsets.top / 2),
      _fadeExtent,
    );
    return animatedInsets ?? insets;
  }

  /// The real `UISearchTextField`/`NSSearchField` for this field, or null when
  /// it should keep painting itself.
  ///
  /// Not routed through [CupertinoTextField]'s own native path, because the
  /// system search field brings its own magnifier glyph and its own clear
  /// button: handing it [prefix] and [suffix] as well would show each of them
  /// twice. Those widgets are still built — they are what the box is measured
  /// from, so a native search field is exactly as tall as the painted one,
  /// icons and insets included.
  Widget? _buildNative(
    BuildContext context, {
    required BoxDecoration decoration,
    required String placeholder,
    required TextStyle placeholderStyle,
    required Widget prefix,
    required Widget suffix,
  }) {
    // The three questions a search field has that a text field does not --
    // its two icons and the behaviour behind the clear button -- and then
    // every question the two share. cursorWidth, cursorHeight and
    // restorationId used to be asked on both sides of this `??`, with a
    // different wording for restorationId and with the values handed down
    // below hardcoded to their defaults, so the same property had two answers
    // and only one of them was explained. They are asked once now, by the
    // function whose wording explains them, and the real values reach it.
    final String? fallback =
        NativeCupertinoTextField.searchFallbackReason(
          onSuffixTap: widget.onSuffixTap,
          prefixIcon: widget.prefixIcon,
          suffixIcon: widget.suffixIcon,
          backgroundColor: widget.backgroundColor,
          borderRadius: widget.borderRadius,
          decoration: widget.decoration,
          itemColor: widget.itemColor,
          itemSize: widget.itemSize,
        ) ??
        NativeCupertinoTextField.fallbackReason(
          // A search field is a UISearchTextField or an NSSearchField, both
          // single-line, so there is no text view for it to route to.
          multiline: false,
          searchStyle: true,
          inputFormatters: null,
          maxLines: 1,
          minLines: null,
          expands: false,
          prefix: null,
          suffix: null,
          strutStyle: null,
          selectionControls: null,
          contextMenuBuilder: null,
          spellCheckConfiguration: null,
          magnifierConfiguration: null,
          contentInsertionConfiguration: null,
          undoController: null,
          scrollController: null,
          restorationId: widget.restorationId,
          showCursor: null,
          cursorWidth: widget.cursorWidth,
          cursorHeight: widget.cursorHeight,
          enableInteractiveSelection: true,
          obscuringCharacter: null,
          textAlignVertical: null,
          decoration: decoration,
          defaultContextMenu: true,
        );
    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.searchTextField,
      fallback: fallback,
    )) {
      return null;
    }

    final TextStyle textStyle = CupertinoTheme.of(context).textTheme.textStyle.merge(widget.style);
    final EdgeInsets padding = _animatedInsets(
      context,
      widget.padding,
    ).resolve(Directionality.of(context));

    return NativeCupertinoTextField(
      controller: _effectiveController,
      focusNode: _effectiveFocusNode,
      enabled: widget.enabled ?? true,
      readOnly: false,
      obscureText: false,
      autofocus: widget.autofocus,
      keyboardType: widget.keyboardType ?? TextInputType.text,
      textInputAction: TextInputAction.search,
      textCapitalization: TextCapitalization.none,
      textAlign: TextAlign.start,
      autocorrect: widget.autocorrect,
      enableSuggestions: true,
      // Resolved the way upstream resolves them, which it does inside
      // `CupertinoTextField`'s constructor: null is enabled, and the
      // `obscureText` half of that default cannot arise here.
      smartDashes: (widget.smartDashesType ?? SmartDashesType.enabled) == SmartDashesType.enabled,
      smartQuotes: (widget.smartQuotesType ?? SmartQuotesType.enabled) == SmartQuotesType.enabled,
      searchStyle: true,
      // A search field's box is the system's own: UISearchTextField and
      // NSSearchField draw theirs and have no way to be told otherwise, and
      // both platform views return before reading any of the decoration when
      // the field is a search field. A caller who named a box of their own is
      // refused above rather than ignored, so what is sent below is always
      // upstream's own default approximation -- sent anyway, because one
      // struct serves both kinds of field, and read by neither.
      chrome: NativeTextFieldChrome.system,
      placeholder: placeholder,
      placeholderStyle: placeholderStyle,
      style: textStyle,
      cursorColor: widget.cursorColor,
      backgroundColor: decoration.color,
      // Resolved rather than matched on, for the reason the same read in
      // `lib/src/text_field.dart` gives: a BorderRadiusDirectional has no
      // topLeft until it is, and matching only BorderRadius dropped its
      // rounding in silence. Every radius whose corners disagree has already
      // been refused, so whichever corner is read is the radius.
      borderRadius: decoration.borderRadius?.resolve(Directionality.of(context)).topLeft.x,
      padding: padding,
      clearButtonMode: widget.suffixMode,
      autofillHints: const <String>[],
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      onTap: widget.onTap,
      // The painted icons and insets, laid out and not painted, so the native
      // field is the height upstream's would have been.
      sizedBy: Container(
        decoration: decoration,
        child: Padding(
          padding: padding,
          child: Row(
            children: <Widget>[
              prefix,
              Expanded(child: Text('\u200b', style: textStyle, maxLines: 1)),
              suffix,
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String placeholder =
        widget.placeholder ?? CupertinoLocalizations.of(context).searchTextFieldPlaceholderLabel;
    final Color defaultPlaceholderColor = CupertinoDynamicColor.resolve(
      CupertinoColors.secondaryLabel,
      context,
    );
    final TextStyle placeholderStyle =
        widget.placeholderStyle ??
        TextStyle(
          color: defaultPlaceholderColor.withAlpha(
            (255 * (defaultPlaceholderColor.a * (1 - _fadeExtent))).round(),
          ),
        );

    // The icon size will be scaled by a factor of the accessibility text scale,
    // to follow the behavior of `UISearchTextField`.
    _scaledIconSize = MediaQuery.textScalerOf(context).scale(widget.itemSize);

    // If decoration was not provided, create a decoration with the provided
    // background color and border radius.
    final BoxDecoration decoration =
        widget.decoration ??
        BoxDecoration(
          color: widget.backgroundColor ?? CupertinoColors.tertiarySystemFill,
          borderRadius: widget.borderRadius ?? _kDefaultBorderRadius,
        );

    final Color iconColor = CupertinoDynamicColor.resolve(widget.itemColor, context);
    final suffixIconThemeData = IconThemeData(color: iconColor, size: _scaledIconSize);
    final prefixIconThemeData = IconThemeData(
      color: iconColor,
      size: _scaledIconSize >= _kMaxPrefixIconSize && _effectiveFocusNode.hasFocus
          ? 0.0
          : _scaledIconSize,
    );

    final Widget prefix = Opacity(
      opacity: 1.0 - _fadeExtent,
      child: Padding(
        padding: _animatedInsets(context, widget.prefixInsets),
        child: IconTheme(data: prefixIconThemeData, child: widget.prefixIcon),
      ),
    );

    final Widget suffix = Opacity(
      opacity: 1.0 - _fadeExtent,
      child: Padding(
        padding: _animatedInsets(context, widget.suffixInsets),
        child: CupertinoButton(
          onPressed: widget.onSuffixTap ?? _defaultOnSuffixTap,
          minSize: 0,
          padding: EdgeInsets.zero,
          child: IconTheme(data: suffixIconThemeData, child: widget.suffixIcon),
        ),
      ),
    );

    if (_buildNative(
      context,
      decoration: decoration,
      placeholder: placeholder,
      placeholderStyle: placeholderStyle,
      prefix: prefix,
      suffix: suffix,
    ) case final Widget native) {
      return native;
    }

    return CupertinoTextField(
      controller: _effectiveController,
      decoration: decoration,
      style: widget.style,
      prefix: prefix,
      suffix: suffix,
      keyboardType: widget.keyboardType,
      onTap: widget.onTap,
      enabled: widget.enabled ?? true,
      cursorWidth: widget.cursorWidth,
      cursorHeight: widget.cursorHeight,
      cursorRadius: widget.cursorRadius,
      cursorOpacityAnimates: widget.cursorOpacityAnimates,
      cursorColor: widget.cursorColor,
      suffixMode: widget.suffixMode,
      placeholder: placeholder,
      placeholderStyle: placeholderStyle,
      padding: _animatedInsets(context, widget.padding),
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      focusNode: _effectiveFocusNode,
      autofocus: widget.autofocus,
      autocorrect: widget.autocorrect,
      smartQuotesType: widget.smartQuotesType,
      smartDashesType: widget.smartDashesType,
      enableIMEPersonalizedLearning: widget.enableIMEPersonalizedLearning,
      textInputAction: TextInputAction.search,
    );
  }
}
