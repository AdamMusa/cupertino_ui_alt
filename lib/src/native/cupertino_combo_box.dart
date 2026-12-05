// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../switch.dart';
/// @docImport 'cupertino_pop_up_button.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../button.dart';
import '../icons.dart';
import '../menu_anchor.dart';
import '../text_field.dart';
import 'backends/native_combo_box.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';

/// The size the disclosure chevron is drawn at in the composed box.
///
/// AppKit publishes no metric for a combo box's button: `NSComboBoxCell` draws
/// it inside the bezel and the only property on it is `isButtonBordered`. So
/// this is [CupertinoPopUpButton]'s own composed chevron size rather than a
/// new guess — the two controls wear the same glyph, and reusing the number
/// this package already chose is one approximation instead of two.
const double _kDisclosureGlyphSize = 14.0;

/// The gap between the field's text and that chevron.
///
/// [CupertinoPopUpButton]'s composed form uses the same four points before its
/// chevron, for the same reason.
const double _kDisclosureInset = 4.0;

/// A text field that is also a list: a value can be picked from the rows, or
/// typed when the rows do not hold it.
///
/// On macOS this is a real `NSComboBox`, so the insertion point, the selection,
/// the system edit menu, dictation, the inline completion, and the list's
/// material, keyboard navigation and scrolling are all AppKit's.
///
/// There is no `CupertinoComboBox` in `package:cupertino_ui` — and no combo box
/// in UIKit either — so this widget's API is this package's own.
///
/// ```dart
/// CupertinoComboBox(
///   controller: _city,
///   items: const <String>['Berlin', 'Boston', 'Brisbane'],
///   selectedIndex: _city.text.isEmpty ? -1 : _selected,
///   completes: true,
///   onSelected: (int index) => setState(() => _selected = index),
///   onChanged: (String text) => setState(() => _selected = -1),
/// )
/// ```
///
/// Every default here is `NSComboBox`'s own: no placeholder, no selection,
/// no completion, five visible rows, a bordered disclosure button, an unbordered
/// (that is, bezeled) field, and enabled.
///
/// ## Two reports, and neither is the other
///
/// [onChanged] is the text the user typed. [onSelected] is a row they chose.
/// They are separate because a combo box whose value was typed has **no
/// selection** — `indexOfSelectedItem` is -1 for it — so a parent that keeps
/// both is expected to clear [selectedIndex] when [onChanged] fires, as the
/// example above does. Choosing a row does write that row's text into
/// [controller], because the control's field shows it; it does not report
/// [onChanged] for that, because picking a value and typing it are different
/// acts.
///
/// Like every other native-backed control here, this one is *controlled*: the
/// way [CupertinoSwitch.value] is, the box reports what the user did and shows
/// whatever comes back down. A parent that ignores [onSelected] holds the
/// selection where it put it.
///
/// ## The text belongs to Dart
///
/// The box is driven by a [TextEditingController]: the system control reports
/// every edit, the edit is written into the controller, and the controller's
/// value is pushed back down on the next build. AppKit keeps the caret —
/// assigning `stringValue` moves the insertion point, so the echo of the user's
/// own keystroke is guarded on the native side rather than allowed to jump it.
/// See [NativeCupertinoComboBox].
///
/// ## Where there is no system combo box
///
/// On iOS, on every non-Apple platform, and under `flutter test`, the box is
/// *composed* rather than imitated: a real [CupertinoTextField] with a
/// [CupertinoMenuAnchor]'s menu hung off a disclosure button in its suffix.
/// UIKit has no combo box to wrap — an iOS field with suggestions is a search
/// field over a table, which is a screen rather than a control — so this is
/// what an iPhone gets, and it has to work: typing reports, choosing from the
/// list reports, and [completes] completes.
///
/// Three properties reach `NSComboBox` and are inert in that composed box,
/// which is stated here rather than left to be discovered:
///
///  * [numberOfVisibleItems], because it is a row count against a row height
///    AppKit owns (`NSComboBox.itemHeight`), and [CupertinoMenuItem] computes
///    its own height from the ambient text style. The composed menu scrolls
///    when it runs out of room; it does not stop at this many rows, because
///    turning a count into a height here would be inventing a metric.
///  * [buttonBordered] and [bordered], which are the bezel and the button
///    border `NSComboBoxCell` draws. The composed box always draws
///    [CupertinoTextField]'s own box — a Flutter painting of AppKit's bezel
///    would be a system control in a costume, frozen at whatever it was copied
///    from.
///
/// See also:
///
///  * [CupertinoNativeControl.comboBox], which records what this embeds.
///  * [CupertinoPopUpButton], for a list with no typing in it.
///  * <https://developer.apple.com/design/human-interface-guidelines/combo-boxes/>
class CupertinoComboBox extends StatefulWidget {
  /// Creates a combo box over [items].
  const CupertinoComboBox({
    super.key,
    required this.items,
    this.controller,
    this.onChanged,
    this.onSelected,
    this.onSubmitted,
    this.onPopUpChange,
    this.selectedIndex = -1,
    this.placeholder,
    this.completes = false,
    this.numberOfVisibleItems = 5,
    this.buttonBordered = true,
    this.bordered = false,
    this.enabled = true,
  });

  /// The rows of the list, in order.
  ///
  /// These go down to AppKit through `addItemsWithObjectValues:`, with
  /// `usesDataSource` left false. An empty list is a box with nothing to pop
  /// up, which is still an editable field.
  final List<String> items;

  /// Controls the text in the field. `NSComboBox`'s inherited
  /// `NSTextField.stringValue`.
  ///
  /// Defaults to a controller this widget owns, as [CupertinoTextField]'s does.
  /// Pass one to read the value, to prefill it, or to clear it.
  final TextEditingController? controller;

  /// Called with the text after each edit the user makes, whether typed or
  /// completed. `controlTextDidChange:`.
  ///
  /// The controller has already been given the new text when this fires, so
  /// this is a notification and not the place the text is stored. Not called
  /// when a row is chosen — see [onSelected].
  final ValueChanged<String>? onChanged;

  /// Called with the index of the row the user chose, as an index into [items].
  /// `comboBoxSelectionDidChange:`.
  final ValueChanged<int>? onSelected;

  /// Called when editing ends, by Return, by Tab, or by the field losing focus.
  /// `controlTextDidEndEditing:`.
  final ValueChanged<String>? onSubmitted;

  /// Called when the list opens and again when it closes.
  /// `comboBoxWillPopUp:` and `comboBoxWillDismiss:`.
  final ValueChanged<bool>? onPopUpChange;

  /// Which row is chosen, or -1 for none. `NSComboBox.indexOfSelectedItem`.
  ///
  /// Defaults to -1, which is what a fresh `NSComboBox` reports: a box starts
  /// with no row chosen, unlike a [CupertinoPopUpButton], which starts on its
  /// first row. An index outside [items] selects nothing.
  final int selectedIndex;

  /// The grey text in the empty field. `NSTextField.placeholderString`.
  ///
  /// Defaults to null, which is the property's own default.
  final String? placeholder;

  /// Whether the field completes what is typed from [items].
  /// `NSComboBox.completes`.
  ///
  /// Defaults to false, which is the property's own default. With it on, the
  /// first row that the typed text is a prefix of is filled in and the filled
  /// part is left selected, so the next keystroke replaces it and a backspace
  /// removes it. Completion follows an insertion only — a deletion that
  /// re-completed itself could never delete anything.
  final bool completes;

  /// How many rows the list shows before it scrolls.
  /// `NSComboBox.numberOfVisibleItems`.
  ///
  /// Defaults to 5, which is the value a fresh `NSComboBox` reports.
  /// `NSComboBox.h` does not publish it. Inert in the composed box — see the
  /// class documentation.
  final int numberOfVisibleItems;

  /// Whether the disclosure button has a border.
  /// `NSComboBox.isButtonBordered`.
  ///
  /// Defaults to true, which is the property's own default. Inert in the
  /// composed box — see the class documentation.
  final bool buttonBordered;

  /// Whether the field draws the flat border rather than the bezel.
  /// `NSTextField.isBordered`.
  ///
  /// Defaults to false, which is the property's own default and the state in
  /// which the field wears `NSComboBox`'s bezel instead. `NSCell` treats the
  /// two as one choice, so true really does mean *instead of* the bezel: it is
  /// the flat rectangle this control had in the 1990s. Inert in the composed
  /// box — see the class documentation.
  final bool bordered;

  /// Whether the box can be used. `NSControl.isEnabled`.
  ///
  /// Defaults to true, which is the property's own default.
  final bool enabled;

  @override
  State<CupertinoComboBox> createState() => _CupertinoComboBoxState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IterableProperty<String>('items', items, ifEmpty: null));
    properties.add(IntProperty('selectedIndex', selectedIndex));
    properties.add(StringProperty('placeholder', placeholder, defaultValue: null));
    properties.add(FlagProperty('completes', value: completes, ifTrue: 'completes'));
    properties.add(IntProperty('numberOfVisibleItems', numberOfVisibleItems));
    properties.add(FlagProperty('enabled', value: enabled, ifFalse: 'disabled'));
  }
}

class _CupertinoComboBoxState extends State<CupertinoComboBox> {
  /// The controller this widget owns, when the caller passed none.
  TextEditingController? _controller;

  /// The focus node the *composed* box's field uses.
  ///
  /// Only the composed box has one. `NSComboBox` owns its own first-responder
  /// status, and the end of editing arrives through
  /// `ComboBoxEvents.onSubmitted` there.
  final FocusNode _composedFocusNode = FocusNode();

  /// What the composed field held at the previous edit.
  ///
  /// [CupertinoComboBox.completes] needs to know whether this edit inserted or
  /// deleted, and `onChanged` reports only the result.
  String _previousComposedText = '';

  /// Whether the composed field has already reported this editing session's
  /// end.
  ///
  /// Return reports through the field's own `onSubmitted` and then gives up
  /// focus, which would otherwise report a second time; AppKit posts
  /// `controlTextDidEndEditing:` once either way.
  bool _composedSubmitted = false;

  TextEditingController get _effectiveController => widget.controller ?? _controller!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _controller = TextEditingController();
    }
    _previousComposedText = _effectiveController.text;
    _composedFocusNode.addListener(_handleComposedFocusChanged);
  }

  @override
  void didUpdateWidget(CupertinoComboBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller == null && oldWidget.controller != null) {
      // The caller took their controller away; carry its value into ours so
      // the value the user typed does not vanish on a rebuild.
      _controller = TextEditingController.fromValue(oldWidget.controller!.value);
    } else if (widget.controller != null && _controller != null) {
      _controller!.dispose();
      _controller = null;
    }
    if (widget.controller != oldWidget.controller) {
      // A new controller is a new value, and the completion below reads the
      // previous one to tell an insertion from a deletion.
      _previousComposedText = _effectiveController.text;
    }
  }

  @override
  void dispose() {
    _composedFocusNode.removeListener(_handleComposedFocusChanged);
    _composedFocusNode.dispose();
    _controller?.dispose();
    super.dispose();
  }

  void _handleComposedFocusChanged() {
    if (_composedFocusNode.hasFocus) {
      _composedSubmitted = false;
      return;
    }
    if (_composedSubmitted) {
      return;
    }
    // `controlTextDidEndEditing:` fires for Tab and for a click elsewhere too,
    // not only for Return, so the composed field has to watch its focus to say
    // the same thing.
    widget.onSubmitted?.call(_effectiveController.text);
  }

  void _handleComposedSubmitted(String text) {
    _composedSubmitted = true;
    widget.onSubmitted?.call(text);
  }

  /// What one edit in the composed field does.
  ///
  /// The completion is the whole of the work here: `NSComboBox.completes` fills
  /// the rest of the first matching row in and leaves it selected, and the
  /// composed field has to do that itself or lose the property.
  void _handleComposedChanged(String text) {
    final bool inserted = text.length > _previousComposedText.length;
    _previousComposedText = text;
    if (!widget.completes || !inserted || text.isEmpty) {
      widget.onChanged?.call(text);
      return;
    }
    final String? completed = _completionFor(text);
    if (completed == null) {
      widget.onChanged?.call(text);
      return;
    }
    _previousComposedText = completed;
    _effectiveController.value = TextEditingValue(
      text: completed,
      selection: TextSelection(baseOffset: text.length, extentOffset: completed.length),
    );
    // The completed text, not the typed text: the schema's onChanged is the
    // value the field now holds, "whether typed or completed".
    widget.onChanged?.call(completed);
  }

  /// The first row [text] is a prefix of, or null if it is a prefix of none.
  ///
  /// Case-insensitive, as `NSComboBox`'s own completion is: typing `ber` fills
  /// `Berlin` in.
  String? _completionFor(String text) {
    final String prefix = text.toLowerCase();
    for (final String item in widget.items) {
      if (item.length > text.length && item.toLowerCase().startsWith(prefix)) {
        return item;
      }
    }
    return null;
  }

  /// What choosing a row in the composed menu does.
  ///
  /// The same two things the native path does, in the same order: the row's
  /// value is written into the field — `selectItemAtIndex:` does that on
  /// AppKit's side, and [NativeCupertinoComboBox] writes the controller for the
  /// same reason — and then the choice is reported. No [onChanged] for it; see
  /// the class documentation.
  void _handleComposedSelected(int index) {
    final String item = widget.items[index];
    _previousComposedText = item;
    if (_effectiveController.text != item) {
      _effectiveController.text = item;
    }
    widget.onSelected?.call(index);
  }

  List<Widget> _composedMenuChildren() {
    return <Widget>[
      // No mark against the chosen row. An NSComboBox's list is a table that
      // highlights its selected row rather than a menu that checks it, and
      // CupertinoMenuItem has no highlight to lend; a check mark here would be
      // borrowing NSPopUpButton's convention for a control that does not use
      // it. CupertinoPopUpButton's composed menu does check its row, because
      // NSPopUpButton really does.
      for (final (int index, String item) in widget.items.indexed)
        CupertinoMenuItem(
          onPressed: widget.enabled ? () => _handleComposedSelected(index) : null,
          child: Text(item, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
    ];
  }

  /// The box built out of this package's own widgets.
  ///
  /// This is both the fallback and, in its [measuring] form, the subtree whose
  /// layout fixes the platform view's box. The two differ only in whether they
  /// are wired up: the geometry is identical, which is the whole point.
  ///
  /// The measuring copy holds no controller, no focus node, no menu anchor and
  /// no callbacks, and is pinned to [CupertinoNativeRenderingMode.never] so
  /// that its field does not embed a platform view of its own.
  Widget _composed({required bool measuring}) {
    Widget field(MenuController? menu) {
      return CupertinoTextField(
        controller: measuring ? null : _effectiveController,
        focusNode: measuring ? null : _composedFocusNode,
        placeholder: widget.placeholder,
        enabled: widget.enabled,
        onChanged: measuring ? null : _handleComposedChanged,
        onSubmitted: measuring ? null : _handleComposedSubmitted,
        suffix: Padding(
          padding: const EdgeInsetsDirectional.only(start: _kDisclosureInset),
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            onPressed: menu == null || !widget.enabled || widget.items.isEmpty
                ? null
                : () => menu.isOpen ? menu.close() : menu.open(),
            child: const Icon(CupertinoIcons.chevron_down, size: _kDisclosureGlyphSize),
          ),
        ),
      );
    }

    if (measuring) {
      // The field is itself native-backed, so a measuring copy left on `auto`
      // would embed a platform view inside the invisible subtree whose only
      // job is to be laid out. Pinned to `never` it is the Flutter-painted
      // field instead, and the box does not move: the two occupy the same
      // space, which is the invariant NativeMeasuredView exists to keep.
      return CupertinoNativeRendering(
        mode: CupertinoNativeRenderingMode.never,
        child: field(null),
      );
    }
    return CupertinoMenuAnchor(
      menuChildren: _composedMenuChildren(),
      onOpen: () => widget.onPopUpChange?.call(true),
      onClose: () => widget.onPopUpChange?.call(false),
      builder: (BuildContext context, MenuController menu, Widget? _) => field(menu),
    );
  }

  /// The rows as the native side should read them.
  ///
  /// Empty becomes null rather than an empty array, because nil is what a
  /// widget with no value sends and an `NSComboBox` with no rows is the same
  /// control either way.
  List<String>? get _wireItems =>
      widget.items.isEmpty ? null : List<String>.unmodifiable(widget.items);

  @override
  Widget build(BuildContext context) {
    if (!CupertinoNativeBackend.shouldRenderNatively(context, CupertinoNativeControl.comboBox)) {
      return _composed(measuring: false);
    }
    // The composed box is the measure: it lays out, it is never painted, and
    // the system control fills the box it produced. A platform view has no
    // intrinsic size, and there is no upstream widget to borrow a metric from.
    return NativeMeasuredView(
      sizedBy: _composed(measuring: true),
      child: NativeCupertinoComboBox(
        controller: _effectiveController,
        items: _wireItems,
        selectedIndex: widget.selectedIndex,
        placeholder: widget.placeholder,
        completes: widget.completes,
        numberOfVisibleItems: widget.numberOfVisibleItems,
        buttonBordered: widget.buttonBordered,
        bordered: widget.bordered,
        enabled: widget.enabled,
        onChanged: widget.onChanged,
        onSelected: widget.onSelected,
        onSubmitted: widget.onSubmitted,
        onPopUpChange: widget.onPopUpChange,
      ),
    );
  }
}
