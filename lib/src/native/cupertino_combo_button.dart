// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../menu_anchor.dart';
library;

import 'package:flutter/widgets.dart';

import '../button.dart';
import '../colors.dart';
import '../icons.dart';
import '../menu_anchor.dart';
import '../theme.dart';
import 'backends/native_combo_button.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';
import 'native_menu.dart';
import 'sf_symbols.dart';

/// How a [CupertinoComboButton] presents its primary action and its menu.
///
/// `NSComboButtonStyle`.
enum CupertinoComboButtonStyle {
  /// Two segments: the title performs the primary action, and a chevron
  /// segment beside it opens the menu. AppKit's own default, and the shape
  /// every Mac app has somewhere — a Save button whose menu offers Save As, a
  /// Run button whose menu picks the scheme.
  split,

  /// One segment: the whole button opens the menu, and the primary action
  /// never fires.
  unified,
}

/// A button with a primary action *and* a menu.
///
/// On macOS 13 and later this is a real `NSComboButton`: AppKit draws the
/// divider, the chevron and the pressed state of each half, and runs its own
/// menu. There is no equivalent anywhere in `package:cupertino_ui`, and
/// composing one out of two [CupertinoButton]s gets none of those details
/// right.
///
/// ```dart
/// CupertinoComboButton(
///   title: 'Save',
///   onPressed: _save,
///   items: <CupertinoNativeMenuItem>[
///     CupertinoNativeMenuItem(title: 'Save As…', onPressed: _saveAs),
///     CupertinoNativeMenuItem(title: 'Export…', onPressed: _export),
///   ],
/// )
/// ```
///
/// ## Where there is no `NSComboButton`
///
/// On iOS, and on macOS 11 and 12, this composes the control out of two
/// [CupertinoButton]s with a chevron and a [CupertinoMenuAnchor], and that is
/// a composition rather than a system control: the seam between the halves is
/// drawn by this package, not by the system.
///
/// It is still the right fallback. The alternative — presenting a menu-only
/// button — would be the control's name without the control's behaviour,
/// because the primary action is the whole point of a split button. UIKit
/// genuinely has no split button: a `UIButton` can hold a `UIMenu`, but
/// `showsMenuAsPrimaryAction` is all-or-nothing, so setting it means the
/// primary action never fires. That is [CupertinoComboButtonStyle.unified] and
/// nothing else.
///
/// The menu itself is native wherever menus are: on macOS the fallback's
/// [CupertinoMenuAnchor] still pops a real `NSMenu`.
///
/// See also:
///
///  * [CupertinoNativeControl.comboButton], which records the version this
///    needs.
///  * [CupertinoMenuAnchor], for a menu with no primary action.
class CupertinoComboButton extends StatelessWidget {
  /// Creates a button with a primary action and a menu.
  ///
  /// [items] is required and is the menu; a combo button with no rows has a
  /// disabled chevron, which is what AppKit does with an empty menu.
  const CupertinoComboButton({
    super.key,
    this.title,
    this.icon,
    required this.items,
    this.onPressed,
    this.style = CupertinoComboButtonStyle.split,
  }) : assert(
         title != null || icon != null,
         'A combo button needs a title, an icon, or both.',
       );

  /// The label on the primary half.
  final String? title;

  /// The icon on the primary half, resolved to an SF Symbol.
  ///
  /// Only [CupertinoIcons] glyphs that map to an SF Symbol reach the native
  /// control; one that does not keeps its glyph in the composed fallback and
  /// shows no image on `NSComboButton`. See [CupertinoSfSymbols.nameFor].
  final IconData? icon;

  /// The menu rows, in order.
  ///
  /// The same type a [CupertinoMenuAnchor] uses natively, so a menu written
  /// for one works here unchanged.
  final List<CupertinoNativeMenuItem> items;

  /// The primary action.
  ///
  /// Null disables the primary half, which is what AppKit does when a combo
  /// button's `action` is nil. The menu half stays live, so a button can be a
  /// menu with a disabled label.
  final VoidCallback? onPressed;

  /// Which of AppKit's two presentations to use.
  final CupertinoComboButtonStyle style;

  @override
  Widget build(BuildContext context) {
    _ComposedComboButton composed({required bool measuring}) {
      return _ComposedComboButton(
        title: title,
        icon: icon,
        items: items,
        style: style,
        onPressed: onPressed,
        measuring: measuring,
      );
    }

    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.comboButton,
    )) {
      return composed(measuring: false);
    }
    // A platform view has no intrinsic size, and there is no upstream widget
    // to borrow a metric from. The composed fallback is the measure: it lays
    // out, it is never painted, and the native control fills the box it
    // produced. That also means the two paths occupy the same space, so
    // whether a Mac is old enough for NSComboButton never moves anything
    // else on screen.
    return NativeMeasuredView(
      sizedBy: composed(measuring: true),
      child: NativeCupertinoComboButton(
        title: title,
        symbol: CupertinoSfSymbols.nameFor(icon),
        items: items,
        style: style,
        onPressed: onPressed,
      ),
    );
  }
}

/// The two halves, drawn by this package where AppKit has no control to lend.
class _ComposedComboButton extends StatelessWidget {
  const _ComposedComboButton({
    required this.title,
    required this.icon,
    required this.items,
    required this.style,
    required this.onPressed,
    required this.measuring,
  });

  final String? title;
  final IconData? icon;
  final List<CupertinoNativeMenuItem> items;
  final CupertinoComboButtonStyle style;
  final VoidCallback? onPressed;

  /// Whether this tree exists only to be laid out.
  ///
  /// A [CupertinoMenuAnchor] brings an overlay and a controller with it, and
  /// the measuring copy is never painted or hit-tested, so it is built
  /// without them. The geometry is identical either way: the anchor's builder
  /// returns the same [CupertinoButton] this does.
  final bool measuring;

  List<Widget> _menuChildren() {
    return <Widget>[
      for (final CupertinoNativeMenuItem item in items)
        if (item.isSeparator)
          const CupertinoMenuDivider()
        else
          CupertinoMenuItem(
            subtitle: item.subtitle == null ? null : Text(item.subtitle!),
            onPressed: item.enabled ? item.onPressed : null,
            isDestructiveAction: item.destructive,
            child: Text(item.title),
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final Color divider = CupertinoColors.separator.resolveFrom(context);
    final Widget label = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (icon != null) Icon(icon),
        if (icon != null && title != null) const SizedBox(width: 6),
        // One line, truncated rather than wrapped: NSComboButton's own label
        // truncates in a narrow slot, and a split button whose title wraps to
        // two lines is taller than the control it stands in for, which would
        // move everything around it.
        if (title != null)
          Flexible(
            child: Text(title!, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
    );

    Widget chevronButton(VoidCallback? onPressed) {
      return CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        onPressed: onPressed,
        child: const Icon(CupertinoIcons.chevron_down, size: 14),
      );
    }

    final Widget menuHalf = measuring
        ? chevronButton(null)
        : CupertinoMenuAnchor(
            menuChildren: _menuChildren(),
            builder: (BuildContext context, MenuController controller, Widget? _) {
              return chevronButton(
                items.isEmpty
                    ? null
                    : () => controller.isOpen ? controller.close() : controller.open(),
              );
            },
          );

    // The unified style gives the whole button to the menu, so there is no
    // seam to draw and no primary half to disable.
    if (style == CupertinoComboButtonStyle.unified) {
      Widget unifiedButton(VoidCallback? onPressed) {
        return CupertinoButton(
          onPressed: onPressed,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              label,
              const SizedBox(width: 4),
              const Icon(CupertinoIcons.chevron_down, size: 14),
            ],
          ),
        );
      }

      if (measuring) {
        return unifiedButton(null);
      }
      return CupertinoMenuAnchor(
        menuChildren: _menuChildren(),
        builder: (BuildContext context, MenuController controller, Widget? _) {
          return unifiedButton(
            items.isEmpty
                ? null
                : () => controller.isOpen ? controller.close() : controller.open(),
          );
        },
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: CupertinoTheme.of(context).primaryColor.withValues(alpha: 0.12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CupertinoButton(onPressed: onPressed, child: label),
          Container(width: 1, height: 20, color: divider),
          menuHalf,
        ],
      ),
    );
  }
}
