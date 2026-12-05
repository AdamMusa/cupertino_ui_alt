// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../menu_anchor.dart';
library;

import 'dart:io' show Platform;

import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'generated/cupertino_native.g.dart';
import 'native_backend.dart';
import 'native_codec.dart';

/// One row of a native menu, reduced to what `NSMenu` can hold.
@immutable
class CupertinoNativeMenuItem {
  /// Describes one menu row.
  const CupertinoNativeMenuItem({
    required this.title,
    this.subtitle,
    this.symbol,
    this.destructive = false,
    this.enabled = true,
    this.onPressed,
  }) : isSeparator = false;

  /// Describes a separator row.
  const CupertinoNativeMenuItem.separator()
    : title = '',
      subtitle = null,
      symbol = null,
      destructive = false,
      enabled = false,
      onPressed = null,
      isSeparator = true;

  /// The row's label.
  final String title;

  /// The smaller second line, if any. `NSMenuItem.subtitle`, macOS 14.4 and
  /// later; dropped by older releases, which have nowhere to put it.
  final String? subtitle;

  /// The SF Symbol shown beside the label, if any.
  final String? symbol;

  /// Whether the row is a destructive choice, drawn in red.
  final bool destructive;

  /// Whether the row can be chosen.
  final bool enabled;

  /// What to run when the row is chosen.
  final VoidCallback? onPressed;

  /// Whether this is a separator rather than a row.
  final bool isSeparator;

  /// This row as the native side reads it. The callback does not travel.
  ///
  /// A row with nowhere to send its choice arrives disabled, because choosing
  /// it could not do anything. Where that choice can go depends on the control
  /// that owns the menu, so [reportsSelection] says which kind this is: false
  /// for a menu whose only sink is the row's own [onPressed]
  /// — `CupertinoMenuAnchor`, `CupertinoComboButton` — and true for a control
  /// that reports the chosen row itself, as `CupertinoPopUpButton` does
  /// through its `onSelected`. There a row carrying no callback is still a row
  /// the user can choose.
  NativeMenuItem toNative({bool reportsSelection = false}) {
    return NativeMenuItem(
      separator: isSeparator,
      title: title,
      subtitle: subtitle,
      symbol: symbol,
      destructive: destructive,
      enabled: enabled && (isSeparator || onPressed != null || reportsSelection),
    );
  }
}

/// Pops up native menus and routes the choice back to Dart.
abstract final class CupertinoNativeMenuChannel {
  static final MenuApi _api = MenuApi();

  /// Pops a menu up at [anchorRect] and completes with the index of the row
  /// chosen, or null if the menu was dismissed without one.
  ///
  /// [anchorRect] is in logical pixels, measured from the top-left of the
  /// Flutter view, which is what the native side converts from.
  static Future<int?> show({
    required int id,
    required List<CupertinoNativeMenuItem> items,
    required Rect anchorRect,

    /// The appearance the system modal is pinned to, or null to leave it alone.
    ///
    /// Null is the normal case and the point of it: the system's own alert
    /// follows the system's appearance, and forcing one on it because the app
    /// did not name a brightness is the kind of invented default that makes a
    /// native control stop looking native. Only a `CupertinoTheme` that was
    /// given an explicit brightness sends one.
    Brightness? brightness,
  }) {
    return _api.show(
      NativeMenuRequest(
        id: id,
        items: items.map((CupertinoNativeMenuItem i) => i.toNative()).toList(growable: false),
        anchor: NativeRect(
          x: anchorRect.left,
          y: anchorRect.top,
          width: anchorRect.width,
          height: anchorRect.height,
        ),
        brightness: brightness == null ? null : NativeCodec.brightness(brightness),
      ),
    );
  }

  /// Takes down the menu popped up under [id], if it is still open.
  static Future<void> dismiss(int id) => _api.dismiss(id);
}

/// Pops [items] up as a real `NSMenu` for as long as it is in the tree, and
/// paints nothing itself.
///
/// This is how [CupertinoMenuAnchor] renders natively. The anchor — the button
/// the menu hangs off — stays the Flutter widget it was; only the menu itself
/// is replaced, which is the part AppKit does better than any painted
/// imitation can: keyboard navigation, type-to-select, scrolling for a long
/// menu, the real menu material, and the submenu timing the rest of the system
/// uses.
class NativeMenuPresenter extends StatefulWidget {
  /// Creates a presenter for [items] anchored at [anchorRect].
  const NativeMenuPresenter({
    super.key,
    required this.items,
    required this.anchorRect,
    required this.onDismissed,
  });

  /// The rows to show.
  final List<CupertinoNativeMenuItem> items;

  /// Where the menu should appear, in logical pixels from the top-left of the
  /// Flutter view.
  final Rect anchorRect;

  /// Called when the native menu closes, whether or not a row was chosen, so
  /// the Flutter [MenuController] can be put back in its closed state.
  final VoidCallback onDismissed;

  @override
  State<NativeMenuPresenter> createState() => _NativeMenuPresenterState();
}

class _NativeMenuPresenterState extends State<NativeMenuPresenter> {
  static int _nextId = 1;

  final int _id = _nextId++;
  bool _shown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shown) {
      return;
    }
    _shown = true;
    // After the frame, not during it. NSMenu.popUp runs a nested modal event
    // loop that owns the main thread until the menu closes, so starting it
    // from inside a build stops Flutter mid-frame with the tap that opened
    // the menu still unresolved in the gesture arena. The next click is then
    // spent finishing that gesture instead of opening the menu, which is a
    // button that needs two clicks from the second time on.
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) {
        _show();
      }
    });
  }

  Future<void> _show() async {
    final int? index = await CupertinoNativeMenuChannel.show(
      id: _id,
      items: widget.items,
      anchorRect: widget.anchorRect,
      brightness: CupertinoTheme.maybeBrightnessOf(context),
    );
    // The menu has closed either way, so the anchor is told first and the
    // chosen row's callback runs after — the order a Flutter menu uses, where
    // an item closes the menu before acting.
    widget.onDismissed();
    if (index == null || index < 0 || index >= widget.items.length) {
      return;
    }
    widget.items[index].onPressed?.call();
  }

  @override
  void dispose() {
    CupertinoNativeMenuChannel.dismiss(_id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Whether a native menu can be popped up here.
///
/// macOS only, and not for want of effort on iOS. AppKit can pop a menu up at
/// a point — `NSMenu.popUp(positioning:at:in:)` — and that is the whole API a
/// [CupertinoMenuAnchor] needs. UIKit has no equivalent: a `UIMenu` is shown
/// by a `UIButton` whose `showsMenuAsPrimaryAction` is set, or by a
/// `UIContextMenuInteraction`, and in both cases the menu belongs to a native
/// view rather than to a point. There is no public way to ask iOS to show a
/// menu at a rectangle, so on iOS [CupertinoMenuAnchor] keeps the menu
/// upstream paints.
bool cupertinoNativeMenusAvailable(BuildContext context) {
  if (!CupertinoNativeBackend.isAvailable) {
    return false;
  }
  if (!Platform.isMacOS) {
    return false;
  }
  final CupertinoNativeRendering? scope = CupertinoNativeRendering.maybeOf(context);
  return scope == null || scope.mode != CupertinoNativeRenderingMode.never;
}
