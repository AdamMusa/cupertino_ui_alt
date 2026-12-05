// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../button.dart';
/// @docImport '../cupertino_icon.dart';
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
// The schema has a NativeButtonStyle of its own, which is the wire form of the
// enum declared below, and both names are needed in this file. The declaration
// in this library wins the unprefixed name, so the generated one is reached
// through a prefix.
import '../generated/cupertino_native.g.dart' as wire show NativeButtonStyle;
import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';
import 'native_label.dart';

/// Which `UIButton.Configuration` a [CupertinoButton] corresponds to.
///
/// [CupertinoButton]'s own style is private to upstream, so the call site in
/// `button.dart` maps it onto this.
enum NativeButtonStyle {
  /// No background, primary foreground colour. `UIButton.Configuration.plain`.
  plain,

  /// Translucent background. `UIButton.Configuration.tinted`.
  tinted,

  /// Solid background. `UIButton.Configuration.filled`.
  filled,
}

/// What a [CupertinoButton]'s child boils down to for a native button.
///
/// `UIButton` and `NSButton` take a title and an image rather than an arbitrary
/// view, and lay the two out themselves. A child that reduces to a title, an
/// image, or an image beside a title therefore has a native form. See
/// [NativeCupertinoButton.describe].
@immutable
class NativeButtonLabel {
  /// A button labelled with text.
  const NativeButtonLabel.title(String this.title)
    : symbol = null,
      symbolLeading = true,
      spacing = 0.0;

  /// A button labelled with an SF Symbol.
  const NativeButtonLabel.symbol(String this.symbol)
    : title = null,
      symbolLeading = true,
      spacing = 0.0;

  /// A button labelled with an SF Symbol beside a title.
  ///
  /// [spacing] is the gap between the two, which the system control draws
  /// itself: the [SizedBox] that asked for it is not laid out on this path.
  const NativeButtonLabel.symbolAndTitle({
    required String this.symbol,
    required String this.title,
    required this.symbolLeading,
    required this.spacing,
  });

  /// The button's title, if it has one.
  final String? title;

  /// The button's SF Symbol, if it has one.
  final String? symbol;

  /// Whether the symbol comes before the title in reading order.
  final bool symbolLeading;

  /// The gap between the symbol and the title.
  final double spacing;

  @override
  bool operator ==(Object other) {
    return other is NativeButtonLabel &&
        other.title == title &&
        other.symbol == symbol &&
        other.symbolLeading == symbolLeading &&
        other.spacing == spacing;
  }

  @override
  int get hashCode => Object.hash(title, symbol, symbolLeading, spacing);
}

/// Renders a [CupertinoButton] as a real `UIButton` (iOS) or `NSButton`
/// (macOS).
///
/// ## What the native button owns, and what Flutter keeps
///
/// The system button draws the background, the corner shape, the label and the
/// press feedback, and it handles its own touches — which is the point of
/// rendering natively, and is why `UIButton`'s own highlight replaces
/// upstream's [CupertinoButton.pressedOpacity] fade on this path. Only the
/// default opacity reaches here: any other value, null included, is a request
/// about the fade that the system button cannot carry out, so it keeps the
/// painter. See [fallbackReason].
///
/// Flutter keeps everything that decides *where* the button is. The box is
/// still measured by laying out the child widget upstream would have built,
/// with the same padding, minimum size and text style, so swapping to a native
/// button never moves anything on screen. The child is laid out and not
/// painted, which costs a layout pass and no raster work.
///
/// Focus also stays in Flutter, via [FocusableActionDetector], so a
/// [CupertinoButton] in the native path still joins the traversal order,
/// still honours [CupertinoButton.focusNode] and [CupertinoButton.autofocus],
/// and is still activated by space or enter.
class NativeCupertinoButton extends StatefulWidget {
  /// Creates the native backing for a [CupertinoButton].
  const NativeCupertinoButton({
    super.key,
    required this.label,
    required this.layoutChild,
    required this.style,
    required this.enabled,
    required this.onPressed,
    required this.onLongPress,
    required this.padding,
    required this.minimumSize,
    required this.textStyle,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.cornerRadius,
    required this.alignment,
    this.focusColor,
    this.focusNode,
    this.onFocusChange,
    this.autofocus = false,
    this.mouseCursor,
  });

  /// The title or symbol the native button draws.
  final NativeButtonLabel label;

  /// The widget whose layout decides the button's size.
  ///
  /// This is the child subtree [CupertinoButton] would have built, padding and
  /// text style included. It is laid out but never painted.
  final Widget layoutChild;

  /// Which `UIButton.Configuration` to use.
  final NativeButtonStyle style;

  /// Whether the button can be pressed.
  final bool enabled;

  /// Called when the button is pressed.
  final VoidCallback? onPressed;

  /// Called when the button is long-pressed.
  final VoidCallback? onLongPress;

  /// The padding between the button's edge and its label.
  final EdgeInsetsGeometry padding;

  /// The smallest box the button may occupy.
  final Size minimumSize;

  /// The resolved text style for the title.
  final TextStyle textStyle;

  /// The label's colour.
  final Color foregroundColor;

  /// The background colour, or null for a button with no background.
  final Color? backgroundColor;

  /// The corner radius. Only a uniform radius reaches here; see
  /// [describe].
  final double cornerRadius;

  /// How the label sits inside the button. One of the nine [Alignment]s
  /// a native content alignment can express.
  final AlignmentGeometry alignment;

  /// The focus ring's colour.
  final Color? focusColor;

  /// {@macro flutter.widgets.Focus.focusNode}
  final FocusNode? focusNode;

  /// Called when the button gains or loses focus.
  final ValueChanged<bool>? onFocusChange;

  /// {@macro flutter.widgets.Focus.autofocus}
  final bool autofocus;

  /// The cursor to show over the button.
  final MouseCursor? mouseCursor;

  /// What [child] reduces to for a native button, or null if it reduces to
  /// nothing a native button can draw.
  ///
  /// `UIButton` and `NSButton` hold a title and an image, and lay them out
  /// themselves. A [Text] becomes the title; a [CupertinoIcon] or an [Icon]
  /// whose glyph has an SF Symbol becomes the image; and a [Row] of the two —
  /// the usual way to write an icon button that also has a label — becomes
  /// both, with the system drawing the gap the [SizedBox] between them asked
  /// for. A child that is none of those, such as a [Container] or anything
  /// custom, has no native form, so those buttons keep upstream's
  /// implementation and look exactly as they do in `package:cupertino_ui`.
  ///
  /// The wrappers [NativeLabel] peels come off first, which they did not
  /// before #66: a `UIButton` pads and centres its own title, so
  /// `CupertinoButton(child: Padding(child: Text('Save')))` used to be the
  /// one place this argument was written down and not applied. They come off
  /// the [Row] too, so a padded row of an icon and a label is still a native
  /// button — but not off the row's own children. See [_describeRow].
  static NativeButtonLabel? describe(Widget child) {
    final Widget label = NativeLabel.unwrap(child);
    if (NativeCodec.titleOf(label) case final String title) {
      return NativeButtonLabel.title(title);
    }
    if (NativeCodec.symbolOf(label) case final String symbol) {
      return NativeButtonLabel.symbol(symbol);
    }
    if (label is Row) {
      return _describeRow(label);
    }
    return null;
  }

  /// A [Row] of an icon and a label, as a native image and title.
  ///
  /// The row has a native form only when it reduces to exactly one symbol and
  /// one title with nothing between them but a gap. Anything else the row puts
  /// in the button — a second label, an [Expanded], a widget with no native
  /// form — means the whole button keeps the painter, because a system control
  /// lays its own content out and cannot reproduce that arrangement.
  ///
  /// A childless [SizedBox] is a gap only where the system control has a gap
  /// to put it: *between* the two parts. One before the first of them or after
  /// the last is a leading or trailing inset, which is content the system
  /// control lays out itself and has nowhere to keep — so that row keeps the
  /// painter, the same answer [MainAxisSize.max] gets just above.
  ///
  /// The row's own children are read through [NativeCodec] and **not** through
  /// [NativeLabel], which is the one place the shared wrapper set of #66 does
  /// not reach, and deliberately. Outside a row a wrapper is decoration the
  /// control re-supplies for itself; inside one it is geometry that moves the
  /// other part. The only horizontal measurement a `UIButton` can be given
  /// here is the single gap between its image and its title, summed from the
  /// childless [SizedBox]es between them — so a `Padding` around the title
  /// would be an inset with nowhere to go, exactly like the leading box the
  /// loop below refuses, and a [SizedBox] *with* a child is a width the
  /// control cannot be told about. Both therefore keep the painter rather
  /// than arriving as something else or as nothing.
  static NativeButtonLabel? _describeRow(Row row) {
    // Only a row that hugs its children can be reproduced: the system control
    // sizes its own content, so a row that stretched to its constraints would
    // put the label somewhere else.
    if (row.mainAxisSize != MainAxisSize.min) {
      return null;
    }
    String? symbol;
    String? title;
    int? symbolAt;
    int? titleAt;
    // Where each childless SizedBox sat, and what it asked for. Collected
    // rather than accumulated, because whether a box is a gap or an inset is
    // not known until both of the other two have been found.
    final List<(int, double)> boxes = <(int, double)>[];
    for (final (int index, Widget part) in row.children.indexed) {
      if (part is SizedBox && part.child == null) {
        boxes.add((index, part.width ?? 0.0));
        continue;
      }
      if (NativeCodec.symbolOf(part) case final String found) {
        if (symbol != null) {
          return null;
        }
        symbol = found;
        symbolAt = index;
        continue;
      }
      if (NativeCodec.titleOf(part) case final String found) {
        if (title != null) {
          return null;
        }
        title = found;
        titleAt = index;
        continue;
      }
      return null;
    }
    if (symbol == null || title == null) {
      return null;
    }
    final int first = symbolAt! < titleAt! ? symbolAt : titleAt;
    final int last = symbolAt < titleAt ? titleAt : symbolAt;
    double spacing = 0.0;
    for (final (int index, double width) in boxes) {
      if (index < first || index > last) {
        // An inset rather than a gap, and a system control has no inset to
        // put it in. Decided by position and not by width: a zero-width box
        // out here would in fact cost nothing, but it is the *shape*
        // symbol-gap-title that has a native form, and a row with a fourth
        // child is not that shape. Refusing the harmless one too costs a rare
        // button its native path; reading an inset as the gap would move
        // something on screen.
        return null;
      }
      // Boxes between the two add up: the system control draws one gap from
      // its own image padding, and two abutting boxes asked for their total.
      spacing += width;
    }
    return NativeButtonLabel.symbolAndTitle(
      symbol: symbol,
      title: title,
      symbolLeading: symbolAt < titleAt,
      spacing: spacing,
    );
  }

  /// Why this configuration cannot be rendered by a system button, or null if
  /// it can.
  static String? fallbackReason({
    required Widget child,
    required BorderRadius? borderRadius,
    required AlignmentGeometry alignment,
    required double? pressedOpacity,
  }) {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'the child is not a Text or an icon with an SF Symbol': describe(child) == null,
      // UIButton.Configuration.background has one cornerRadius, not four.
      'borderRadius has corners that differ': borderRadius != null && !_isUniform(borderRadius),
      // A native button aligns its content on each axis with three stops, so
      // the nine Alignments map and an off-grid Alignment keeps the painter.
      //
      // An AlignmentDirectional is not simply refused, which is what this
      // comment used to claim (#64). `AlignmentGeometry` defines `==` and
      // `hashCode` over the triple (_x, _start, _y) and neither subclass
      // overrides them, so three of the nine directional values -- `center`,
      // `topCenter` and `bottomCenter`, whose `_start` is 0 -- are *equal* to
      // their Alignment counterparts and this lookup finds them. Accepting
      // those is right: start and end mean the same place in the middle of
      // the axis, and the encoding below is this same lookup, so nothing is
      // dropped. The six whose horizontal half is `start` or `end` have a
      // non-zero `_start`, no Alignment equals them, and they are refused --
      // correctly, because `start` is not `left` until a text direction says
      // so and this function is not given one.
      'alignment is not an edge or the centre': !_alignments.containsKey(alignment),
      // A UIButton runs its own press feedback and cannot be told not to, so
      // honouring any other pressedOpacity would mean suppressing that and
      // fading the platform view instead, which is the Flutter-painted
      // behaviour wearing a native label.
      //
      // All three CupertinoButton constructors default this to 0.4, so null is
      // not the unset case here: it is upstream's way of asking for *no* press
      // feedback at all ("If null, opacity will not change on pressed if using
      // your own custom effects is desired", implemented as
      // `_opacityTween.end = widget.pressedOpacity ?? 1.0`). That makes null
      // the most important of the three values to refuse -- a weaker 0.3 at
      // least still fades -- so it is compared as a value rather than guarded
      // against.
      'pressedOpacity differs from the default, and a UIButton has its own press feedback':
          pressedOpacity != 0.4,
    });
  }

  static bool _isUniform(BorderRadius radius) {
    return radius.topLeft == radius.topRight &&
        radius.topLeft == radius.bottomLeft &&
        radius.topLeft == radius.bottomRight &&
        radius.topLeft.x == radius.topLeft.y;
  }

  /// The alignments a native button's content alignment can express.
  ///
  /// `UIButton` aligns its content on each axis independently, with three stops
  /// per axis, so these nine [Alignment]s map exactly and nothing else does.
  /// This is both the encoding and, through [fallbackReason], the test for
  /// whether an alignment has a native form at all.
  static final Map<AlignmentGeometry, NativeButtonAlignment> _alignments =
      <AlignmentGeometry, NativeButtonAlignment>{
        Alignment.topLeft: NativeButtonAlignment.topLeft,
        Alignment.topCenter: NativeButtonAlignment.topCenter,
        Alignment.topRight: NativeButtonAlignment.topRight,
        Alignment.centerLeft: NativeButtonAlignment.centerLeft,
        Alignment.center: NativeButtonAlignment.center,
        Alignment.centerRight: NativeButtonAlignment.centerRight,
        Alignment.bottomLeft: NativeButtonAlignment.bottomLeft,
        Alignment.bottomCenter: NativeButtonAlignment.bottomCenter,
        Alignment.bottomRight: NativeButtonAlignment.bottomRight,
      };

  @override
  State<NativeCupertinoButton> createState() => _NativeCupertinoButtonState();
}

class _NativeCupertinoButtonState extends State<NativeCupertinoButton>
    implements ButtonEvents {
  bool _focused = false;

  NativePropertyPush<ButtonProperties> _bind(String suffix) {
    ButtonEvents.setUp(this, messageChannelSuffix: suffix);
    return ButtonApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    ButtonEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onPressed() {
    widget.onPressed?.call();
  }

  @override
  void onLongPress() {
    widget.onLongPress?.call();
  }

  void _handleShowFocusHighlight(bool focused) {
    if (_focused == focused) {
      return;
    }
    setState(() => _focused = focused);
  }

  void _activate(Intent _) => widget.onPressed?.call();

  late final Map<Type, Action<Intent>> _actions = <Type, Action<Intent>>{
    ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: _activate),
  };

  /// The wire form of [NativeCupertinoButton.style].
  ///
  /// Mapped case by case rather than by name: the two enums happen to spell
  /// their three cases the same way today, and a `switch` is what makes a case
  /// added to either one a compile error instead of a style that silently
  /// falls back to plain.
  static wire.NativeButtonStyle _style(NativeButtonStyle style) {
    return switch (style) {
      NativeButtonStyle.plain => wire.NativeButtonStyle.plain,
      NativeButtonStyle.tinted => wire.NativeButtonStyle.tinted,
      NativeButtonStyle.filled => wire.NativeButtonStyle.filled,
    };
  }

  @override
  Widget build(BuildContext context) {
    final TextDirection textDirection = Directionality.of(context);
    final EdgeInsets padding = widget.padding.resolve(textDirection);
    final ButtonProperties properties = ButtonProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(textDirection),
      title: widget.label.title,
      symbol: widget.label.symbol,
      symbolLeading: widget.label.symbolLeading,
      symbolSpacing: widget.label.spacing,
      style: _style(widget.style),
      alignment: NativeCupertinoButton._alignments[widget.alignment],
      enabled: widget.enabled,
      focused: _focused,
      longPressable: widget.onLongPress != null,
      fontSize: widget.textStyle.fontSize,
      fontWeight: NativeCodec.fontWeight(widget.textStyle.fontWeight ?? FontWeight.w400),
      letterSpacing: widget.textStyle.letterSpacing,
      foregroundColor: NativeCodec.encodeColor(widget.foregroundColor, context),
      backgroundColor: NativeCodec.encodeColor(widget.backgroundColor, context),
      focusColor: NativeCodec.encodeColor(widget.focusColor, context),
      cornerRadius: widget.cornerRadius,
      contentInsets: NativeCodec.insets(padding),
    );

    return FocusableActionDetector(
      actions: _actions,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onFocusChange: widget.onFocusChange,
      onShowFocusHighlight: _handleShowFocusHighlight,
      enabled: widget.enabled,
      mouseCursor: widget.mouseCursor ?? MouseCursor.defer,
      child: Semantics(
        button: true,
        enabled: widget.enabled,
        label: widget.label.title,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: widget.minimumSize.width,
            minHeight: widget.minimumSize.height,
          ),
          child: Stack(
            fit: StackFit.passthrough,
            children: <Widget>[
              // Lays out to exactly the size upstream's tree would have, and
              // paints nothing: RenderOpacity skips its child entirely at zero
              // alpha, so this costs a layout pass and no raster work. Keeping
              // the real subtree here rather than measuring the string with a
              // TextPainter means the size follows from the same widgets
              // upstream uses, including the padding and the text scaler.
              Opacity(
                opacity: 0.0,
                child: IgnorePointer(
                  child: Padding(
                    padding: padding,
                    child: Align(
                      alignment: widget.alignment,
                      widthFactor: 1.0,
                      heightFactor: 1.0,
                      child: widget.layoutChild,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: NativeControlView<ButtonProperties>(
                  control: CupertinoNativeControl.button,
                  properties: properties,
                  bind: _bind,
                  unbind: _unbind,
                  hitTestBehavior: widget.enabled
                      ? PlatformViewHitTestBehavior.opaque
                      : PlatformViewHitTestBehavior.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
