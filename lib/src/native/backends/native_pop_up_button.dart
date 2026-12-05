// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../menu_anchor.dart';
/// @docImport '../cupertino_pop_up_button.dart';
library;

import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_menu.dart';
import '../native_view.dart';

/// Renders a [CupertinoPopUpButton] as a real `NSPopUpButton` (macOS) or as a
/// `UIButton` carrying a real `UIMenu` (iOS).
///
/// Not a public widget: [CupertinoPopUpButton] builds it when the running
/// system can supply the control, and composes a button and a
/// [CupertinoMenuAnchor] otherwise.
class NativeCupertinoPopUpButton extends StatefulWidget {
  /// Creates the native backing for a [CupertinoPopUpButton].
  const NativeCupertinoPopUpButton({
    super.key,
    required this.title,
    required this.symbol,
    required this.items,
    required this.selectedIndex,
    required this.pullsDown,
    required this.enabled,
    required this.onSelected,
  });

  /// The fixed label, used only in the pull-down presentation.
  final String? title;

  /// The SF Symbol on the button, if any.
  final String? symbol;

  /// The menu rows, in order.
  final List<CupertinoNativeMenuItem> items;

  /// Which row is chosen, or -1 for none.
  final int selectedIndex;

  /// Whether the button pulls its menu down under a fixed title.
  final bool pullsDown;

  /// Whether the control can be used.
  final bool enabled;

  /// Called with the index of the row the user chose, separators counted.
  final ValueChanged<int>? onSelected;

  /// Why this configuration cannot be rendered by a system control, or null if
  /// it can.
  ///
  /// `NSPopUpButton` in its pop-up presentation draws the selected row — that
  /// row's title *and* that row's image — so the button has no image of its
  /// own to show. The property that would turn that off,
  /// `NSPopUpButtonCell.usesItemFromMenu`, is reachable from macOS 15 and the
  /// floor here is 11, and turning it off would stop the control showing the
  /// selection, which is the presentation itself. So rather than dropping the
  /// icon, those instances keep the Flutter-painted implementation.
  ///
  /// UIKit has no such constraint: a `UIButton` keeps the image its
  /// configuration carries while UIKit writes the chosen row into the title,
  /// so an iPhone renders this configuration natively.
  ///
  /// The second reason is about the other presentation, and about a gap
  /// between what the widget's assert admits and what the two views can draw.
  /// A pull-down shows a label of its own, built from [title] and [symbol]:
  /// `UIButton.Configuration.title` plus `.image` on iOS, and the hidden
  /// first `NSMenuItem` that `usesItemFromMenu` reads on macOS. Both set the
  /// image only when there is a symbol name — and `symbol` is
  /// `CupertinoSfSymbols.nameFor(icon)`, which is null for a glyph no SF
  /// Symbol draws. So an icon-only pull-down whose icon happens to be one of
  /// those arrives with no title and no symbol, and both platforms draw an
  /// empty label: a blank button that still takes taps. [title] is a
  /// parameter so that case can be told apart from a titled pull-down, which
  /// is fine.
  static String? fallbackReason({
    required bool pullsDown,
    required String? title,
    required String? symbol,
  }) {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'icon has no NSPopUpButton equivalent in the pop-up presentation, where '
              'the control draws the selected row':
          CupertinoNativeBackend.isAppKit && !pullsDown && symbol != null,
      // Deliberately not conditioned on there being an icon. The widget's
      // assert makes "a pull-down with neither" unreachable today, and if
      // that ever changed this reason would still be the right answer: a
      // pull-down with nothing to put in its label has nothing to draw.
      'a pull-down has no title, and no SF Symbol draws its icon, so its label '
              'would be empty':
          pullsDown && title == null && symbol == null,
    });
  }

  @override
  State<NativeCupertinoPopUpButton> createState() => _NativeCupertinoPopUpButtonState();
}

class _NativeCupertinoPopUpButtonState extends State<NativeCupertinoPopUpButton>
    implements PopUpButtonEvents {
  NativePropertyPush<PopUpButtonProperties> _bind(String suffix) {
    PopUpButtonEvents.setUp(this, messageChannelSuffix: suffix);
    return PopUpButtonApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    PopUpButtonEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onItemSelected(int index) {
    // The index addresses the list this widget sent, separators counted,
    // rather than the native menu's view of it — and the two differ on both
    // platforms. AppKit prepends a pull-down's label as a row of its own, and
    // UIKit has no separator element at all, so a separator run becomes a
    // nested inline `UIMenu`. Neither moves the index, because neither side
    // reads it off the menu: see the two views' menu builders.
    //
    // A stale index can still arrive if the menu was open while the items
    // changed, so it is range-checked rather than trusted.
    if (index < 0 || index >= widget.items.length) {
      return;
    }
    final CupertinoNativeMenuItem item = widget.items[index];
    if (item.isSeparator || !item.enabled) {
      return;
    }
    widget.onSelected?.call(index);
    item.onPressed?.call();
  }

  /// The rows as the native side reads them.
  ///
  /// `reportsSelection` is what makes this different from a menu anchor's
  /// rows: a pop-up button reports the choice through
  /// [NativeCupertinoPopUpButton.onSelected], so a row carrying no callback of
  /// its own is still a row the user can choose.
  List<NativeMenuItem> _rows() {
    final bool reportsSelection = widget.onSelected != null;
    return <NativeMenuItem>[
      for (final CupertinoNativeMenuItem item in widget.items)
        item.toNative(reportsSelection: reportsSelection),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final PopUpButtonProperties properties = PopUpButtonProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      title: widget.title,
      symbol: widget.symbol,
      items: _rows(),
      selectedIndex: widget.selectedIndex,
      pullsDown: widget.pullsDown,
      enabled: widget.enabled,
    );

    return NativeControlView<PopUpButtonProperties>(
      control: CupertinoNativeControl.popUpButton,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
      semanticsLabel: widget.title,
    );
  }
}
