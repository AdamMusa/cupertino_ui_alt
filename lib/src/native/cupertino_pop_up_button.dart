// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../switch.dart';
/// @docImport 'cupertino_combo_button.dart';
library;

import 'package:flutter/widgets.dart';

import '../button.dart';
import '../icons.dart';
import '../menu_anchor.dart';
import 'backends/native_pop_up_button.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';
import 'native_menu.dart';
import 'sf_symbols.dart';

/// A button that shows a menu of choices and, unless it pulls down, the one
/// that is chosen.
///
/// On macOS this is a real `NSPopUpButton`. On iOS it is a `UIButton` carrying
/// a real `UIMenu`, which makes it the first thing in this package to put a
/// genuine system menu on an iPhone: UIKit will not pop a menu up at a
/// rectangle, which is why [CupertinoMenuAnchor] still paints its own there,
/// but a menu belongs to a *control*, and a button whose
/// `showsMenuAsPrimaryAction` is set presents one on a single tap — with the
/// system's material, its highlight, its haptics and its dismissal.
///
/// There is no equivalent anywhere in `package:cupertino_ui`.
///
/// ```dart
/// CupertinoPopUpButton(
///   items: <CupertinoNativeMenuItem>[
///     CupertinoNativeMenuItem(title: 'Small'),
///     CupertinoNativeMenuItem(title: 'Medium'),
///     CupertinoNativeMenuItem(title: 'Large'),
///   ],
///   selectedIndex: _size,
///   onSelected: (int index) => setState(() => _size = index),
/// )
/// ```
///
/// ## The two presentations
///
/// With [pullsDown] false — the default, and `NSPopUpButton`'s own — the
/// control tracks a selection: it shows the chosen row and marks that row in
/// the menu. With [pullsDown] true it shows a fixed [title] and [icon] and
/// marks nothing, which is the shape of a Mac's Action button and of an iOS
/// overflow button.
///
/// ## Where a system control cannot say it
///
/// An [icon] on a pop-up — not a pull-down — has no home on `NSPopUpButton`,
/// which draws the selected row's own title and image and has no second place
/// to put one before macOS 15. Those instances keep the Flutter-painted
/// implementation rather than losing the icon; see
/// [NativeCupertinoPopUpButton.fallbackReason]. Everywhere else the control is
/// the system's.
///
/// Only [CupertinoIcons] glyphs that map to an SF Symbol reach the native
/// control; one that does not keeps its glyph in the Flutter-painted form and
/// shows no image on the system control. See [CupertinoSfSymbols.nameFor].
///
/// See also:
///
///  * [CupertinoNativeControl.popUpButton], which records what this needs.
///  * [CupertinoMenuAnchor], for a menu hung off a widget of your own.
///  * [CupertinoComboButton], for a menu *and* a primary action.
class CupertinoPopUpButton extends StatelessWidget {
  /// Creates a button that pops a menu of [items] up.
  ///
  /// [items] is the menu; a pop-up button with no rows has nothing to pop up
  /// and is disabled, which is what [CupertinoComboButton] does with an empty
  /// menu too.
  const CupertinoPopUpButton({
    super.key,
    required this.items,
    this.selectedIndex = 0,
    this.onSelected,
    this.title,
    this.icon,
    this.pullsDown = false,
  }) : assert(
         !pullsDown || title != null || icon != null,
         'A pull-down button needs a title, an icon, or both: it shows a fixed '
         'label rather than the row that was chosen.',
       );

  /// The menu rows, in order.
  ///
  /// The same type a [CupertinoMenuAnchor] uses natively, so a menu written
  /// for one works here unchanged. Separators count towards the indices
  /// [selectedIndex] and [onSelected] use.
  final List<CupertinoNativeMenuItem> items;

  /// Which row is chosen, or -1 for none.
  ///
  /// Defaults to the first row, which is the selection `NSPopUpButton` starts
  /// a non-empty menu with. Ignored when [pullsDown] is true, as AppKit
  /// ignores it for a pull-down.
  ///
  /// This is a controlled value, the way [CupertinoSwitch.value] is: the
  /// control reports the row the user chose through [onSelected] and shows
  /// whatever comes back down here.
  final int selectedIndex;

  /// Called with the index of the row the user chose, counting separators.
  ///
  /// The row's own [CupertinoNativeMenuItem.onPressed] runs after this.
  final ValueChanged<int>? onSelected;

  /// The fixed label, shown only when [pullsDown] is true.
  ///
  /// A pop-up button shows the chosen row instead, which is what
  /// `NSPopUpButton` and `UIButton.changesSelectionAsPrimaryAction` both do
  /// with the title in that presentation.
  final String? title;

  /// The icon beside the label, resolved to an SF Symbol.
  final IconData? icon;

  /// Whether the button pulls its menu down under a fixed title rather than
  /// showing and tracking the chosen row.
  ///
  /// `NSPopUpButton.pullsDown`, whose own default is false.
  final bool pullsDown;

  /// Whether the control has rows to show and anyone to tell about a choice.
  bool get _enabled {
    if (items.isEmpty) {
      return false;
    }
    return onSelected != null ||
        items.any((CupertinoNativeMenuItem item) => item.onPressed != null);
  }

  @override
  Widget build(BuildContext context) {
    final String? symbol = CupertinoSfSymbols.nameFor(icon);

    _ComposedPopUpButton composed({required bool measuring}) {
      return _ComposedPopUpButton(
        title: title,
        icon: icon,
        items: items,
        selectedIndex: selectedIndex,
        pullsDown: pullsDown,
        onSelected: onSelected,
        enabled: _enabled,
        measuring: measuring,
      );
    }

    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.popUpButton,
      fallback: NativeCupertinoPopUpButton.fallbackReason(
        pullsDown: pullsDown,
        title: title,
        symbol: symbol,
      ),
    )) {
      return composed(measuring: false);
    }
    // A platform view has no intrinsic size, and there is no upstream widget
    // to borrow a metric from. The composed fallback is the measure: it lays
    // out, it is never painted, and the system control fills the box it
    // produced. That also means the two paths occupy the same space, so
    // whether a machine can run the control never moves anything else on
    // screen.
    return NativeMeasuredView(
      sizedBy: composed(measuring: true),
      child: NativeCupertinoPopUpButton(
        title: title,
        symbol: symbol,
        items: items,
        selectedIndex: selectedIndex,
        pullsDown: pullsDown,
        enabled: _enabled,
        onSelected: onSelected,
      ),
    );
  }
}

/// The button and its menu, drawn by this package where there is no system
/// control to lend.
///
/// The menu here is still native wherever menus are: on macOS the
/// [CupertinoMenuAnchor] pops a real `NSMenu`.
class _ComposedPopUpButton extends StatelessWidget {
  const _ComposedPopUpButton({
    required this.title,
    required this.icon,
    required this.items,
    required this.selectedIndex,
    required this.pullsDown,
    required this.onSelected,
    required this.enabled,
    required this.measuring,
  });

  final String? title;
  final IconData? icon;
  final List<CupertinoNativeMenuItem> items;
  final int selectedIndex;
  final bool pullsDown;
  final ValueChanged<int>? onSelected;
  final bool enabled;

  /// Whether this tree exists only to be laid out.
  ///
  /// A [CupertinoMenuAnchor] brings an overlay and a controller with it, and
  /// the measuring copy is never painted or hit-tested, so it is built
  /// without them. The geometry is identical either way: the anchor's builder
  /// returns the same [CupertinoButton] this does.
  final bool measuring;

  /// The string on the button.
  ///
  /// A pull-down shows the title it was given; a pop-up shows the chosen row,
  /// and nothing at all when no row is chosen, which is what `NSPopUpButton`
  /// shows for an empty selection.
  String? get _label {
    if (pullsDown) {
      return title;
    }
    if (selectedIndex < 0 || selectedIndex >= items.length) {
      return null;
    }
    final CupertinoNativeMenuItem item = items[selectedIndex];
    return item.isSeparator ? null : item.title;
  }

  /// Whether [item] can be chosen, on the same terms the native side is given
  /// them: a row with no callback of its own is still live when the button
  /// reports selections.
  bool _rowEnabled(CupertinoNativeMenuItem item) {
    return item.enabled && (onSelected != null || item.onPressed != null);
  }

  void _select(int index, CupertinoNativeMenuItem item) {
    // The order the native path uses: the choice is reported, then the row's
    // own callback runs.
    onSelected?.call(index);
    item.onPressed?.call();
  }

  List<Widget> _menuChildren() {
    return <Widget>[
      for (final (int index, CupertinoNativeMenuItem item) in items.indexed)
        if (item.isSeparator)
          const CupertinoMenuDivider()
        else
          CupertinoMenuItem(
            subtitle: item.subtitle == null ? null : Text(item.subtitle!),
            // The check mark a pop-up puts beside the chosen row, which is
            // `UIMenuElement.State.on` natively and, on macOS,
            // NSPopUpButton's own altersStateOfSelectedItem.
            trailing: !pullsDown && index == selectedIndex
                ? const Icon(CupertinoIcons.check_mark, size: 18)
                : null,
            onPressed: _rowEnabled(item) ? () => _select(index, item) : null,
            isDestructiveAction: item.destructive,
            child: Text(item.title),
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final String? label = _label;
    Widget button(VoidCallback? onPressed) {
      return CupertinoButton(
        onPressed: onPressed,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) Icon(icon),
            if (icon != null && label != null) const SizedBox(width: 6),
            if (label != null) Text(label),
            const SizedBox(width: 4),
            // A pull-down points down at the menu it drops; a pop-up uses the
            // two-headed chevron the system puts on a control that both opens
            // a menu and shows a value.
            Icon(
              pullsDown ? CupertinoIcons.chevron_down : CupertinoIcons.chevron_up_chevron_down,
              size: 14,
            ),
          ],
        ),
      );
    }

    if (measuring) {
      return button(null);
    }
    return CupertinoMenuAnchor(
      menuChildren: _menuChildren(),
      builder: (BuildContext context, MenuController controller, Widget? _) {
        return button(
          enabled ? () => controller.isOpen ? controller.close() : controller.open() : null,
        );
      },
    );
  }
}
