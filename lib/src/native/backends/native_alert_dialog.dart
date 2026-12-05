// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../route.dart';
library;

import 'package:flutter/widgets.dart';

import '../../dialog.dart';
import '../native_alert.dart';
import 'native_label.dart';

/// Reads a [CupertinoAlertDialog] or [CupertinoActionSheet] as a system alert.
///
/// A `UIAlertController` holds a title, a message and a list of titled
/// buttons. That is a lot less than a [CupertinoAlertDialog] can hold — its
/// `content` is an arbitrary widget, and so is each action's child — so the
/// describing here is strict: anything that is not plain text has no native
/// form, and that instance keeps the Flutter-painted alert. A dialog with a
/// text field, a progress bar or an image in it still works, and still looks
/// exactly as it does upstream.
abstract final class NativeAlertDescriber {
  /// Describes [dialog], or returns null if the system cannot present it.
  static CupertinoNativeAlert? describeDialog(CupertinoAlertDialog dialog) {
    final String? title = _textOf(dialog.title);
    final String? message = _textOf(dialog.content);
    if (dialog.title != null && title == null) {
      return null;
    }
    if (dialog.content != null && message == null) {
      return null;
    }
    final List<CupertinoNativeAlertAction>? actions = _describeActions(dialog.actions);
    if (actions == null) {
      return null;
    }
    // A dialog with no buttons cannot be dismissed by a UIAlertController,
    // which always needs a way out. Upstream's can be dismissed by its
    // barrier, so that one stays.
    if (actions.isEmpty) {
      return null;
    }
    return CupertinoNativeAlert(
      style: CupertinoNativeAlertStyle.alert,
      title: title,
      message: message,
      actions: actions,
    );
  }

  /// Describes [sheet], or returns null if the system cannot present it.
  static CupertinoNativeAlert? describeActionSheet(CupertinoActionSheet sheet) {
    final String? title = _textOf(sheet.title);
    final String? message = _textOf(sheet.message);
    if (sheet.title != null && title == null) {
      return null;
    }
    if (sheet.message != null && message == null) {
      return null;
    }
    final List<CupertinoNativeAlertAction>? actions = _describeActions(
      sheet.actions ?? const <Widget>[],
    );
    if (actions == null) {
      return null;
    }
    List<CupertinoNativeAlertAction> all = actions;
    if (sheet.cancelButton case final Widget cancel) {
      final CupertinoNativeAlertAction? described = _describeAction(cancel, forceCancel: true);
      if (described == null) {
        return null;
      }
      // UIAlertController puts the cancel action at the bottom itself,
      // detached from the rest, which is where upstream draws it too — so the
      // order sent down is the logical one and the system does the placing.
      all = <CupertinoNativeAlertAction>[...actions, described];
    }
    if (all.isEmpty) {
      return null;
    }
    return CupertinoNativeAlert(
      style: CupertinoNativeAlertStyle.actionSheet,
      title: title,
      message: message,
      actions: all,
    );
  }

  static List<CupertinoNativeAlertAction>? _describeActions(List<Widget> children) {
    final List<CupertinoNativeAlertAction> actions = <CupertinoNativeAlertAction>[];
    for (final Widget child in children) {
      final CupertinoNativeAlertAction? action = _describeAction(child);
      if (action == null) {
        return null;
      }
      actions.add(action);
    }
    return actions;
  }

  static CupertinoNativeAlertAction? _describeAction(Widget child, {bool forceCancel = false}) {
    if (forceCancel && _isDestructive(child)) {
      // `UIAlertAction.Style` is a closed set of three -- default, cancel and
      // destructive -- so "destructive *and* cancel" is a fourth thing with no
      // native form. Upstream's painted sheet resolves `systemRed` for it
      // whether or not it is the cancel button, so sending the nearest style
      // would throw the caller's own `isDestructiveAction` away. Returning
      // null refuses the action, and one refused action keeps the whole sheet
      // painted -- which is the one place it is drawn the way the caller asked.
      //
      // Reachable only through [CupertinoActionSheet.cancelButton], which is
      // the only thing that sets `forceCancel`: a [CupertinoAlertDialog] has
      // no cancel slot, and its actions are all ordinary ones, so a
      // destructive action in a dialog is still described as destructive.
      // Either action widget may fill that slot, though, so both kinds are
      // read here.
      return null;
    }
    switch (child) {
      case CupertinoDialogAction(
        :final Widget child,
        :final VoidCallback? onPressed,
        :final bool isDefaultAction,
        :final bool isDestructiveAction,
      ):
        final String? title = _textOf(child);
        if (title == null) {
          return null;
        }
        return CupertinoNativeAlertAction(
          title: title,
          style: _style(
            isDestructive: isDestructiveAction,
            isCancel: forceCancel,
          ),
          enabled: onPressed != null,
          preferred: isDefaultAction,
          onPressed: onPressed,
        );
      case CupertinoActionSheetAction(
        :final Widget child,
        :final VoidCallback onPressed,
        :final bool isDefaultAction,
        :final bool isDestructiveAction,
      ):
        final String? title = _textOf(child);
        if (title == null) {
          return null;
        }
        return CupertinoNativeAlertAction(
          title: title,
          style: _style(
            isDestructive: isDestructiveAction,
            // An action sheet's cancelButton is its cancel action whether or
            // not the caller also marked it as the default one.
            isCancel: forceCancel,
          ),
          enabled: true,
          preferred: isDefaultAction && !forceCancel,
          onPressed: onPressed,
        );
      default:
        return null;
    }
  }

  /// Whether [child] is an alert or sheet action its caller marked dangerous.
  ///
  /// Both action widgets carry the flag and either can be a sheet's cancel
  /// button, so the combination [_describeAction] refuses has to be read off
  /// either of them. Anything else is not an action at all, and the switch
  /// below refuses it for its own reasons.
  static bool _isDestructive(Widget child) {
    return switch (child) {
      CupertinoDialogAction(:final bool isDestructiveAction) => isDestructiveAction,
      CupertinoActionSheetAction(:final bool isDestructiveAction) => isDestructiveAction,
      _ => false,
    };
  }

  static CupertinoNativeAlertActionStyle _style({
    required bool isDestructive,
    required bool isCancel,
  }) {
    // Cancel first, and the order is not a precedence: the one configuration
    // that would need one -- a destructive cancel button -- never reaches
    // here, because [_describeAction] refuses it rather than pick a winner.
    if (isCancel) {
      return CupertinoNativeAlertActionStyle.cancel;
    }
    if (isDestructive) {
      return CupertinoNativeAlertActionStyle.destructive;
    }
    return CupertinoNativeAlertActionStyle.normal;
  }

  /// The plain string [widget] shows, through the wrappers a caller normally
  /// writes around it.
  ///
  /// `Text('OK')` is the usual form; `Padding(child: Text('OK'))` says the same
  /// thing, and a native button pads itself anyway. [NativeLabel] holds the
  /// set, shared with the four sibling describers since #66; this used to
  /// carry its own, which was the widest of the five, and the three entries it
  /// has lost are [Flexible], [Expanded] and [DefaultTextStyle] — see
  /// [NativeLabel.unwrap] for why each of them goes.
  ///
  /// The null here is the one thing [NativeLabel] does not do: a
  /// [CupertinoAlertDialog]'s title and content are optional, and "there was
  /// no widget" and "the widget had no native form" are told apart by the
  /// callers above.
  static String? _textOf(Widget? widget) {
    return widget == null ? null : NativeLabel.titleOf(widget);
  }
}
