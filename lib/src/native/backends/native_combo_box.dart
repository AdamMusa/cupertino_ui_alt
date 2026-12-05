// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_combo_box.dart';
/// @docImport 'native_text_field.dart';
library;

import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoComboBox] as a real `NSComboBox`.
///
/// Not a public widget: [CupertinoComboBox] builds it on macOS and composes a
/// field and a menu out of this package's own widgets everywhere else.
///
/// The division of labour is [NativeCupertinoTextField]'s, because a combo box
/// *is* a text field — `NSComboBox` is an `NSTextField` subclass — and the
/// editing problem is the same one: AppKit owns the caret, the selection, the
/// edit and services menus, dictation and the completion, and Dart owns the
/// value. Every edit is reported up through `ComboBoxEvents.onChanged`, written
/// into [controller], and pushed back down on the next build — guarded on the
/// native side, so the echo of the user's own keystroke never moves the caret.
///
/// There is no `fallbackReason` here. All eleven fields of `ComboBoxProperties`
/// land on `NSComboBox` or on the `NSTextField` it inherits from, and every one
/// of them is older than this plugin's macOS 11 floor, so there is no
/// configuration of this widget that a system combo box cannot express. The
/// non-macOS path is not a fallback for that reason — it is
/// `CupertinoNativeBackend.shouldRenderNatively` answering false because the
/// control is not in the platform's set at all.
///
/// Selection inside the text is the one piece of [NativeCupertinoTextField]'s
/// contract this control does not carry: `ComboBoxProperties` has no selection
/// range, so Dart cannot place the caret in a combo box the way it can in a
/// text field. A combo box holds one short line and nothing in this package
/// wants to select inside one; if that changes, the two fields belong in the
/// schema rather than being worked around.
class NativeCupertinoComboBox extends StatefulWidget {
  /// Creates the native backing for a [CupertinoComboBox].
  const NativeCupertinoComboBox({
    super.key,
    required this.controller,
    required this.items,
    required this.selectedIndex,
    required this.placeholder,
    required this.completes,
    required this.numberOfVisibleItems,
    required this.buttonBordered,
    required this.bordered,
    required this.enabled,
    required this.onChanged,
    required this.onSelected,
    required this.onSubmitted,
    required this.onPopUpChange,
  });

  /// The controller that holds the value. Never null on this path:
  /// [CupertinoComboBox] always has an effective controller.
  final TextEditingController controller;

  /// The rows of the list, or null for none. `addItemsWithObjectValues:`.
  final List<String>? items;

  /// Which row is chosen, or -1 for none. `NSComboBox.indexOfSelectedItem`.
  final int selectedIndex;

  /// The grey text in the empty field. `NSTextField.placeholderString`.
  final String? placeholder;

  /// Whether the field completes what is typed. `NSComboBox.completes`.
  final bool completes;

  /// How many rows the list shows before it scrolls.
  /// `NSComboBox.numberOfVisibleItems`.
  final int numberOfVisibleItems;

  /// Whether the disclosure button has a border.
  /// `NSComboBox.isButtonBordered`.
  final bool buttonBordered;

  /// Whether the field draws a flat border instead of its bezel.
  /// `NSTextField.isBordered`.
  final bool bordered;

  /// Whether the box can be used. `NSControl.isEnabled`.
  final bool enabled;

  /// Called with the text after each edit. `controlTextDidChange:`.
  final ValueChanged<String>? onChanged;

  /// Called with the index of the row the user chose.
  /// `comboBoxSelectionDidChange:`.
  final ValueChanged<int>? onSelected;

  /// Called when editing ends. `controlTextDidEndEditing:`.
  final ValueChanged<String>? onSubmitted;

  /// Called when the list opens and again when it closes.
  /// `comboBoxWillPopUp:` and `comboBoxWillDismiss:`.
  final ValueChanged<bool>? onPopUpChange;

  @override
  State<NativeCupertinoComboBox> createState() => _NativeCupertinoComboBoxState();
}

class _NativeCupertinoComboBoxState extends State<NativeCupertinoComboBox>
    implements ComboBoxEvents {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(NativeCupertinoComboBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    super.dispose();
  }

  NativePropertyPush<ComboBoxProperties> _bind(String suffix) {
    ComboBoxEvents.setUp(this, messageChannelSuffix: suffix);
    return ComboBoxApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    ComboBoxEvents.setUp(null, messageChannelSuffix: suffix);
  }

  void _handleControllerChanged() {
    // A rebuild pushes the new text down. The native side ignores a value the
    // field already holds, so the echo of its own edit costs nothing and moves
    // no caret.
    setState(() {});
  }

  @override
  void onChanged(String text) {
    // Only a user edit reaches here: assigning `stringValue` does not post
    // `NSControlTextDidChangeNotification`. So a report that matches the
    // controller is the echo of a change that came from Dart, and the parent
    // has already heard about that one.
    if (widget.controller.text == text) {
      return;
    }
    widget.controller.text = text;
    widget.onChanged?.call(text);
  }

  @override
  void onSelected(int index) {
    // The index addresses the list this widget sent. A stale one can still
    // arrive if the items changed while the list was open, so it is
    // range-checked rather than trusted.
    final List<String>? items = widget.items;
    if (items == null || index < 0 || index >= items.length) {
      return;
    }
    // `selectItemAtIndex:` writes the row's value into the field, and
    // `controlTextDidChange:` is not promised to follow it, so the controller
    // is given that value here rather than left to disagree with what the box
    // shows. If the text notification does arrive, the guard in [onChanged]
    // swallows it.
    //
    // No onChanged for the parent, though: typing a value and choosing one are
    // different acts, and only the second leaves the box with a selection. See
    // [CupertinoComboBox.onSelected].
    final String item = items[index];
    if (widget.controller.text != item) {
      widget.controller.text = item;
    }
    widget.onSelected?.call(index);
  }

  @override
  void onSubmitted(String text) {
    // The controller is the source of truth and has already been given every
    // edit, including the one that was in flight when Return landed.
    widget.onSubmitted?.call(widget.controller.text);
  }

  @override
  void onPopUpChange(bool open) {
    widget.onPopUpChange?.call(open);
  }

  @override
  Widget build(BuildContext context) {
    final ComboBoxProperties properties = ComboBoxProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      text: widget.controller.text,
      placeholder: widget.placeholder,
      items: widget.items,
      selectedIndex: widget.selectedIndex,
      completes: widget.completes,
      numberOfVisibleItems: widget.numberOfVisibleItems,
      buttonBordered: widget.buttonBordered,
      bordered: widget.bordered,
      enabled: widget.enabled,
    );

    // No semanticsLabel. An `NSComboBox` is a field and a disclosure button in
    // one view and publishes an accessibility element for each, as well as the
    // list's own rows while it is open; naming the platform view would flatten
    // those into one label that fits none of them.
    return NativeControlView<ComboBoxProperties>(
      control: CupertinoNativeControl.comboBox,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
