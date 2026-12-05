// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../button.dart';
/// @docImport '../../icons.dart';
library;

import 'package:flutter/widgets.dart';

import '../cupertino_toolbar.dart';
import '../generated/cupertino_native.g.dart';
import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';
import '../sf_symbols.dart';

/// Renders a [CupertinoToolbar] as a real `UIToolbar` holding real
/// `UIBarButtonItem`s.
///
/// Not a public widget: [CupertinoToolbar] builds it on iOS and composes the
/// bar from [CupertinoButton]s everywhere else, AppKit's `NSToolbar` belonging
/// to a window rather than to a view.
class NativeCupertinoToolbar extends StatefulWidget {
  /// Creates the native backing for a [CupertinoToolbar].
  const NativeCupertinoToolbar({
    super.key,
    required this.items,
    required this.itemColor,
    required this.backgroundColor,
    required this.translucent,
  });

  /// The slots, in order, spacers included. `UIToolbar.items`.
  final List<CupertinoToolbarItem> items;

  /// The colour of the items. `UIToolbar.tintColor`.
  final Color? itemColor;

  /// The bar's own background. `UIToolbar.barTintColor`.
  final Color? backgroundColor;

  /// Whether the background is the system material. `UIToolbar.isTranslucent`.
  final bool translucent;

  /// Why this configuration cannot be rendered by a system toolbar, or null if
  /// it can.
  ///
  /// Every field the schema carries lands on `UIToolbar` or on
  /// `UIBarButtonItem`, so the only thing that can push a whole bar back to the
  /// composed form is an item UIKit would draw as nothing. That happens for an
  /// item whose [CupertinoToolbarItem.icon] has no SF Symbol — 15 of
  /// [CupertinoIcons]' glyphs do not, and an [IconData] from another font never
  /// does — and which has no label to fall back on: `UIBarItem` would then hold
  /// neither a title nor an image, and the bar would show a gap that still
  /// takes taps.
  ///
  /// An item that has both a label and an unmappable icon is not that case. It
  /// renders natively with the label alone, which is a labelled button and not
  /// a blank one; see [CupertinoToolbar]'s own doc.
  static String? fallbackReason({required List<CupertinoToolbarItem> items}) {
    bool blank(CupertinoToolbarItem item) {
      if (item.kind != CupertinoToolbarItemKind.button || item.label != null) {
        return false;
      }
      return !CupertinoSfSymbols.has(item.icon);
    }

    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'an item has no label and an icon with no SF Symbol, which would reach '
              'UIBarButtonItem as a blank item':
          items.any(blank),
    });
  }

  /// One slot as the native side reads it.
  ///
  /// A spacer carries nothing but its kind and, for a fixed space, its width:
  /// leaving the rest null is what tells the native side this slot has no
  /// title, no image and no enabled state of its own.
  ///
  /// Static and public because the bar above the keyboard is the same bar:
  /// `CupertinoKeyboardAccessory` sends its items through here so that an
  /// accessory item and a toolbar item cannot be encoded two different ways.
  /// The platform views build a `UIBarButtonItem` from either with one piece of
  /// Swift, for the same reason.
  static NativeToolbarItem slot(CupertinoToolbarItem item) {
    switch (item.kind) {
      case CupertinoToolbarItemKind.flexibleSpace:
        return NativeToolbarItem(kind: NativeToolbarItemKind.flexibleSpace);
      case CupertinoToolbarItemKind.fixedSpace:
        return NativeToolbarItem(
          kind: NativeToolbarItemKind.fixedSpace,
          width: item.width,
        );
      case CupertinoToolbarItemKind.button:
        return NativeToolbarItem(
          kind: NativeToolbarItemKind.button,
          title: item.label,
          symbol: CupertinoSfSymbols.nameFor(item.icon),
          style: switch (item.style) {
            CupertinoToolbarItemStyle.plain => NativeToolbarItemStyle.plain,
            CupertinoToolbarItemStyle.done => NativeToolbarItemStyle.done,
          },
          // A null callback disables the item, which is where `isEnabled`
          // lives: `UIToolbar` has none of its own.
          enabled: item.onPressed != null,
        );
    }
  }

  @override
  State<NativeCupertinoToolbar> createState() => _NativeCupertinoToolbarState();
}

class _NativeCupertinoToolbarState extends State<NativeCupertinoToolbar> implements ToolbarEvents {
  NativePropertyPush<ToolbarProperties> _bind(String suffix) {
    ToolbarEvents.setUp(this, messageChannelSuffix: suffix);
    return ToolbarApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    ToolbarEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onItemPressed(int index) {
    // The index addresses the list this widget sent, spacers counted. The
    // native side carries it on the item's own `tag` rather than looking the
    // tapped item up in `UIToolbar.items`, so the two cannot disagree — but a
    // tap can still arrive from a bar built out of items that have since
    // changed, so it is range-checked rather than trusted.
    if (index < 0 || index >= widget.items.length) {
      return;
    }
    final CupertinoToolbarItem item = widget.items[index];
    if (item.kind != CupertinoToolbarItemKind.button) {
      return;
    }
    item.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final ToolbarProperties properties = ToolbarProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      items: <NativeToolbarItem>[
        for (final CupertinoToolbarItem item in widget.items) NativeCupertinoToolbar.slot(item),
      ],
      translucent: widget.translucent,
      tintColor: NativeCodec.encodeColor(widget.itemColor, context),
      barTintColor: NativeCodec.encodeColor(widget.backgroundColor, context),
    );

    return NativeControlView<ToolbarProperties>(
      control: CupertinoNativeControl.toolbar,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
