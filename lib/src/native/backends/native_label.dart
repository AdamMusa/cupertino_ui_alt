// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../button.dart';
/// @docImport '../../picker.dart';
/// @docImport 'native_alert_dialog.dart';
/// @docImport 'native_button.dart';
/// @docImport 'native_menu_anchor.dart';
/// @docImport 'native_picker.dart';
/// @docImport 'native_segmented_control.dart';
/// @docImport 'native_tab_bar.dart';
library;

import 'package:flutter/widgets.dart';

import '../native_codec.dart';

/// The package's one answer to "does a wrapper around my label cost me the
/// native control?".
///
/// Five describers have to pull a string or a symbol out of a child that may
/// be wrapped — [NativeAlertDescriber], [NativeCupertinoPicker.describeTitles],
/// [NativeSegment.describe], [NativeCupertinoButton.describe] and
/// [NativeMenuDescriber] — and before #66 each carried its own idea of what
/// counted as one. The alert read through six wrappers, the picker through
/// four, and the other three through none, so the same
/// `Padding(child: Text('Save'))` went native inside a `CupertinoDialogAction`
/// and kept the painter inside a [CupertinoButton]. The set lives here now,
/// written once and read by all five.
///
/// A describer may have a narrower set, but it has to say why:
/// [NativeCupertinoButton.describe] stops at the edge of a [Row] and
/// [NativeCupertinoTabBar.describe] reads through nothing, and both say so
/// where they do it.
abstract final class NativeLabel {
  /// What [widget] wraps, with the decoration peeled off.
  ///
  /// The set is [Center], [Align], [Padding] and [SizedBox], and what they
  /// have in common is that the native form supplies their effect for itself:
  /// a `UIButton` pads and aligns its own title and sizes itself from its
  /// content, so a `Padding` around the caller's [Text] is not information the
  /// native form loses — it is the same intent, said twice.
  ///
  /// Three wrappers are deliberately **not** in the set.
  ///
  /// [Flexible] and [Expanded] are participation in a parent [Flex] rather
  /// than decoration, and [Expanded] is refused in its own right rather than
  /// left to fall out of `Expanded extends Flexible`. The stronger reason is
  /// that the painted path does not accept them at all: a [ParentDataWidget]
  /// whose enclosing render object is not a [RenderFlex] throws, and nothing
  /// in a dialog, a sheet, a wheel row or a button label is a [Flex]. Reading
  /// through them meant the native path described a tree the Flutter path
  /// crashes on — the two paths disagreed about whether the widget worked at
  /// all. The test 'the painted path throws on a Flexible action child' in
  /// `test/native/describers_test.dart` pumps one and pins the exception.
  ///
  /// [DefaultTextStyle] is not in the set either, and this is where #66's
  /// proposal was wrong. It reads like decoration, but it is the one wrapper
  /// that carries a *property* rather than a geometry, and no backend in this
  /// package takes its font from the child: [CupertinoButton] sends the text
  /// style it resolved from the theme and the size style, [CupertinoPicker]
  /// sends `CupertinoTheme.of(context).textTheme.pickerTextStyle`, the
  /// segmented controls send `DefaultTextStyle.of(context).style` read above
  /// the child, and a `UIAlertController` and an `NSMenu` draw in the system
  /// font and cannot be told otherwise. So reading through it would send the
  /// label and drop the style the caller asked for — and in the button's case
  /// visibly, since `layoutChild` keeps the caller's own subtree and would
  /// measure a box for a font the native control never draws. A caller who
  /// restyled a label is asking for something the system control cannot
  /// express, which is exactly the case that keeps the painter.
  ///
  /// Returns [widget] unchanged when it is not a wrapper, and returns the
  /// empty wrapper itself when one has no child — a `Center()` describes to
  /// nothing either way, and the caller gets that answer from
  /// [NativeCodec.titleOf] rather than from a null here.
  static Widget unwrap(Widget widget) {
    Widget current = widget;
    while (true) {
      final Widget? inner = switch (current) {
        // Center is an Align, so the first pattern is redundant to the
        // compiler and not to a reader checking this list against #66.
        Center(:final Widget? child) => child,
        Align(:final Widget? child) => child,
        Padding(:final Widget? child) => child,
        SizedBox(:final Widget? child) => child,
        _ => null,
      };
      if (inner == null) {
        return current;
      }
      current = inner;
    }
  }

  /// The plain string [widget] shows, through the wrappers [unwrap] peels.
  static String? titleOf(Widget widget) => NativeCodec.titleOf(unwrap(widget));

  /// The SF Symbol [widget] draws, through the wrappers [unwrap] peels.
  static String? symbolOf(Widget widget) => NativeCodec.symbolOf(unwrap(widget));
}
