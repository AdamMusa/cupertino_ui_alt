// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_combo_button.dart';
library;

import 'package:flutter/widgets.dart';

import '../cupertino_combo_button.dart';
import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_menu.dart';
import '../native_view.dart';

/// Renders a [CupertinoComboButton] as a real `NSComboButton`.
///
/// Not a public widget: [CupertinoComboButton] builds it when the running
/// macOS can supply the class, and composes its two halves out of
/// [CupertinoButton]s otherwise.
class NativeCupertinoComboButton extends StatefulWidget {
  /// Creates the native backing for a [CupertinoComboButton].
  const NativeCupertinoComboButton({
    super.key,
    required this.title,
    required this.symbol,
    required this.items,
    required this.style,
    required this.onPressed,
  });

  /// The label on the primary half.
  final String? title;

  /// The SF Symbol shown on the primary half, if any.
  final String? symbol;

  /// The menu rows, in the order the chevron half shows them.
  final List<CupertinoNativeMenuItem> items;

  /// Which of AppKit's two presentations to use.
  final CupertinoComboButtonStyle style;

  /// The primary action. Null disables the primary half, which is what AppKit
  /// does when `action` is nil.
  final VoidCallback? onPressed;

  @override
  State<NativeCupertinoComboButton> createState() => _NativeCupertinoComboButtonState();
}

class _NativeCupertinoComboButtonState extends State<NativeCupertinoComboButton>
    implements ComboButtonEvents {
  NativePropertyPush<ComboButtonProperties> _bind(String suffix) {
    ComboButtonEvents.setUp(this, messageChannelSuffix: suffix);
    return ComboButtonApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    ComboButtonEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onPressed() {
    widget.onPressed?.call();
  }

  @override
  void onItemSelected(int index) {
    // The index addresses the list this widget sent, separators counted, so it
    // is the list's own index and not AppKit's filtered view of it. A stale
    // index can still arrive if the menu was open while the items changed, so
    // it is range-checked rather than trusted.
    if (index < 0 || index >= widget.items.length) {
      return;
    }
    final CupertinoNativeMenuItem item = widget.items[index];
    if (item.isSeparator || !item.enabled) {
      return;
    }
    item.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final ComboButtonProperties properties = ComboButtonProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      title: widget.title,
      symbol: widget.symbol,
      style: switch (widget.style) {
        CupertinoComboButtonStyle.split => NativeComboButtonStyle.split,
        CupertinoComboButtonStyle.unified => NativeComboButtonStyle.unified,
      },
      enabled: widget.onPressed != null,
      items: widget.items
          .map((CupertinoNativeMenuItem i) => i.toNative())
          .toList(growable: false),
    );

    return NativeControlView<ComboButtonProperties>(
      control: CupertinoNativeControl.comboButton,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
      semanticsLabel: widget.title,
    );
  }
}
