// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart';

import '../../menu_anchor.dart';
import '../native_menu.dart';
import 'native_label.dart';

/// Reads a [CupertinoMenuAnchor]'s children as the rows of an `NSMenu`.
///
/// An `NSMenu` row holds a title, optionally a second line and an image. A
/// [CupertinoMenuItem] can hold arbitrary widgets in its `child`, `leading`
/// and `trailing`, so the describing is strict: anything that is not plain
/// text and an SF Symbol has no native form, and that menu keeps the one
/// upstream paints.
abstract final class NativeMenuDescriber {
  /// Describes [children], or returns null if `NSMenu` cannot hold them.
  static List<CupertinoNativeMenuItem>? describe(List<Widget> children) {
    final List<CupertinoNativeMenuItem> items = <CupertinoNativeMenuItem>[];
    for (final Widget child in children) {
      final CupertinoNativeMenuItem? item = _describe(child);
      if (item == null) {
        return null;
      }
      items.add(item);
    }
    return items.isEmpty ? null : items;
  }

  static CupertinoNativeMenuItem? _describe(Widget child) {
    if (child is CupertinoMenuDivider) {
      return const CupertinoNativeMenuItem.separator();
    }
    if (child is! CupertinoMenuItem) {
      return null;
    }
    // Read through [NativeLabel]'s wrappers since #66, in all three of the
    // slots below: an `NSMenu` row insets and aligns its title, its second
    // line and its image itself, so a [Padding] or a [Center] around any of
    // them is the same intent said twice. This used to read through nothing.
    final String? title = NativeLabel.titleOf(child.child);
    if (title == null) {
      return null;
    }
    // A leading or trailing widget becomes the row's image, which is where
    // AppKit puts it. Only one of the two can, because a menu row has one
    // image; a row with both has no native form.
    final Widget? glyph = child.leading ?? child.trailing;
    if (child.leading != null && child.trailing != null) {
      return null;
    }
    String? symbol;
    if (glyph != null) {
      symbol = NativeLabel.symbolOf(glyph);
      if (symbol == null) {
        return null;
      }
    }
    String? subtitle;
    if (child.subtitle case final Widget line) {
      subtitle = NativeLabel.titleOf(line);
      if (subtitle == null) {
        return null;
      }
    }
    return CupertinoNativeMenuItem(
      title: title,
      subtitle: subtitle,
      symbol: symbol,
      destructive: child.isDestructiveAction,
      enabled: child.onPressed != null,
      onPressed: child.onPressed,
    );
  }
}
