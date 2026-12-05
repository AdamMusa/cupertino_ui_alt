// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_box.dart';
/// @docImport 'native_material.dart';
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../cupertino_box.dart';
import '../ffi/native_bindings.dart';
import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoBox] as a real `NSBox`, behind whatever the box holds.
///
/// Not a public widget: [CupertinoBox] builds this on macOS and paints the box
/// itself everywhere else.
///
/// ## Behind, not around
///
/// Every other backend in this directory *is* the widget it backs. A grouping
/// box, though, contains things, and a platform view cannot be the parent of a
/// Flutter subtree — so this follows [NativeCupertinoBarMaterial] instead: the
/// system view fills the box and the caller's widgets are drawn in front of
/// it, with no attempt to hand them to AppKit.
///
/// Which is why this takes no child. [CupertinoBox] owns the stacking and the
/// padding, because the padding is the part that has to agree with what AppKit
/// would have done, and [contentInset] is where that is settled.
///
/// There is no `fallbackReason`. Every field of [BoxProperties] lands on a real
/// `NSBox` property, so there is no configuration a Mac has to decline; a
/// non-macOS platform gets the painted box because
/// `CupertinoNativeBackend.shouldRenderNatively` already answers false for
/// [CupertinoNativeControl.box] there.
class NativeCupertinoBox extends StatelessWidget {
  /// Creates the native backing for a [CupertinoBox].
  const NativeCupertinoBox({
    super.key,
    required this.title,
    required this.titlePosition,
    required this.style,
    required this.fillColor,
    required this.borderColor,
    required this.borderWidth,
    required this.cornerRadius,
    required this.transparent,
  });

  /// The box's title, or null for none.
  final String? title;

  /// Where the title sits.
  final CupertinoBoxTitlePosition titlePosition;

  /// Which of the three looks to draw.
  final CupertinoBoxStyle style;

  /// The custom style's fill, or null to keep AppKit's own.
  final Color? fillColor;

  /// The custom style's border colour, or null to keep AppKit's own.
  final Color? borderColor;

  /// The custom style's border width, or null to keep AppKit's own.
  final double? borderWidth;

  /// The custom style's corner radius, or null to keep AppKit's own.
  final double? cornerRadius;

  /// Whether the box draws neither fill nor border.
  final bool transparent;

  /// The inset a real `NSBox` of this [style] and [titlePosition] gives what it
  /// contains, or null when there is no box to ask.
  ///
  /// Read from AppKit rather than written down, the same decision #78, #80 and
  /// #82 made for the bar metrics and for the same reason — it is not one
  /// number. Measured on macOS 27, for every box size from 60 by 40 to 900 by
  /// 700 and every title from the empty string to 65 characters:
  ///
  /// | style | title position | left | top | right | bottom |
  /// |---|---|---|---|---|---|
  /// | primary | none | 5 | 5 | 5 | 5 |
  /// | primary | aboveTop, atTop | 5 | 17 | 5 | 5 |
  /// | primary | belowTop | 5 | 10 | 5 | 5 |
  /// | primary | aboveBottom | 5 | 5 | 5 | 10 |
  /// | primary | atBottom, belowBottom | 5 | 5 | 5 | 17 |
  /// | custom | all seven | 6 | 6 | 6 | 6 |
  ///
  /// A primary box moves its top inset from 5 to 17 to make a title band. A
  /// custom box is a flat 6 — `contentViewMargins` plus its one-point border —
  /// and **makes no room for a title at all**, so a titled custom box draws
  /// over its own content. That is AppKit's behaviour, reported rather than
  /// corrected; [CupertinoBox] says as much in its own doc.
  ///
  /// The one thing that does move these numbers is `titleFont`: at 9 points the
  /// title band is 14 and at 36 points it is 46. [CupertinoBox] exposes no
  /// title font for exactly that reason, so the table above is the whole set of
  /// answers.
  ///
  /// Null for [CupertinoBoxStyle.separator], which holds nothing: measured, a
  /// separator installs a content view and then never lays it out.
  static EdgeInsets? contentInset({
    required CupertinoBoxStyle style,
    required CupertinoBoxTitlePosition titlePosition,
  }) {
    double? edge(int which) => NativeBindings.boxContentInset(
      boxType: style.index,
      titlePosition: titlePosition.index,
      edge: which,
    );
    final double? left = edge(0);
    final double? top = edge(1);
    final double? right = edge(2);
    final double? bottom = edge(3);
    // All four or none. A partial answer would pad three sides against AppKit
    // and one against a guess, which is worse than padding all four against
    // the painted box's own layout.
    if (left == null || top == null || right == null || bottom == null) {
      return null;
    }
    return EdgeInsets.fromLTRB(left, top, right, bottom);
  }

  /// The same table, written down, for every platform that has no `NSBox` to
  /// ask — iOS, every non-Apple platform, and `flutter test`.
  ///
  /// This is the painted box's own geometry as well as the native box's
  /// fallback, which is the point: both paths pad a child by the same amount,
  /// so moving a box between platforms moves nothing on screen. The numbers
  /// are AppKit's, measured; see [contentInset] for how.
  ///
  /// [EdgeInsets.zero] for [CupertinoBoxStyle.separator], which holds nothing.
  static EdgeInsets paintedContentInset({
    required CupertinoBoxStyle style,
    required CupertinoBoxTitlePosition titlePosition,
  }) {
    switch (style) {
      case CupertinoBoxStyle.separator:
        return EdgeInsets.zero;
      case CupertinoBoxStyle.custom:
        // A flat 6 on every edge, and no title band at any position. AppKit
        // really does draw a custom box's title over its content.
        return const EdgeInsets.all(6.0);
      case CupertinoBoxStyle.primary:
        return switch (titlePosition) {
          CupertinoBoxTitlePosition.none => const EdgeInsets.all(5.0),
          CupertinoBoxTitlePosition.aboveTop ||
          CupertinoBoxTitlePosition.atTop => const EdgeInsets.fromLTRB(5.0, 17.0, 5.0, 5.0),
          CupertinoBoxTitlePosition.belowTop => const EdgeInsets.fromLTRB(5.0, 10.0, 5.0, 5.0),
          CupertinoBoxTitlePosition.aboveBottom => const EdgeInsets.fromLTRB(5.0, 5.0, 5.0, 10.0),
          CupertinoBoxTitlePosition.atBottom ||
          CupertinoBoxTitlePosition.belowBottom => const EdgeInsets.fromLTRB(5.0, 5.0, 5.0, 17.0),
        };
    }
  }

  /// What a box of this [style] and [titlePosition] insets its content by:
  /// AppKit's answer where there is an AppKit to ask, and
  /// [paintedContentInset] where there is not.
  ///
  /// The one function both paths go through, so that a box cannot pad its child
  /// by one number while the box around it was drawn for another. The same
  /// arrangement as `NativeCupertinoTabBar.boxHeight`, and for the same reason.
  static EdgeInsets resolveContentInset({
    required CupertinoBoxStyle style,
    required CupertinoBoxTitlePosition titlePosition,
  }) {
    return contentInset(style: style, titlePosition: titlePosition) ??
        paintedContentInset(style: style, titlePosition: titlePosition);
  }

  /// The box reports nothing back, so there is no `@FlutterApi` to register and
  /// binding it is only creating the host API.
  NativePropertyPush<BoxProperties> _bind(String suffix) {
    return BoxApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {}

  /// The wire form of [CupertinoBoxStyle].
  ///
  /// A `switch` rather than `values[index]`, so that reordering either enum
  /// stops this compiling instead of quietly drawing a different box. The Swift
  /// side maps by name too, and for a sharper reason: AppKit's own raw values
  /// are 0, 2 and 4.
  static NativeBoxType _type(CupertinoBoxStyle style) {
    return switch (style) {
      CupertinoBoxStyle.primary => NativeBoxType.primary,
      CupertinoBoxStyle.separator => NativeBoxType.separator,
      CupertinoBoxStyle.custom => NativeBoxType.custom,
    };
  }

  /// The wire form of [CupertinoBoxTitlePosition].
  static NativeBoxTitlePosition _titlePosition(CupertinoBoxTitlePosition position) {
    return switch (position) {
      CupertinoBoxTitlePosition.none => NativeBoxTitlePosition.noTitle,
      CupertinoBoxTitlePosition.aboveTop => NativeBoxTitlePosition.aboveTop,
      CupertinoBoxTitlePosition.atTop => NativeBoxTitlePosition.atTop,
      CupertinoBoxTitlePosition.belowTop => NativeBoxTitlePosition.belowTop,
      CupertinoBoxTitlePosition.aboveBottom => NativeBoxTitlePosition.aboveBottom,
      CupertinoBoxTitlePosition.atBottom => NativeBoxTitlePosition.atBottom,
      CupertinoBoxTitlePosition.belowBottom => NativeBoxTitlePosition.belowBottom,
    };
  }

  @override
  Widget build(BuildContext context) {
    final BoxProperties properties = BoxProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      // The empty string and not null, because `NSBox.title` defaults to the
      // literal string "Title" and a box that pushed nothing would show it.
      title: title ?? '',
      titlePosition: _titlePosition(titlePosition),
      type: _type(style),
      fillColor: NativeCodec.encodeColor(fillColor, context),
      borderColor: NativeCodec.encodeColor(borderColor, context),
      borderWidth: borderWidth,
      cornerRadius: cornerRadius,
      transparent: transparent,
    );

    return NativeControlView<BoxProperties>(
      control: CupertinoNativeControl.box,
      // A grouping box is chrome. Everything interactive is in the Flutter
      // subtree in front of it, and the box's own empty space must not swallow
      // a click meant for what is drawn there.
      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
