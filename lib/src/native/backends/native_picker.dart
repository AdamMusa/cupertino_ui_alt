// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../date_picker.dart';
/// @docImport 'native_menu_anchor.dart';
library;

import 'package:flutter/widgets.dart';

import '../../colors.dart';
import '../../picker.dart';
import '../generated/cupertino_native.g.dart';
import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_measured_view.dart';
import '../native_view.dart';
import 'native_label.dart';

/// Renders a [CupertinoPicker] as a real `UIPickerView`.
///
/// Not a public widget. iOS only: AppKit has no wheel picker, so on macOS
/// [CupertinoPicker] keeps painting itself.
///
/// The arrangement here is unusual and deliberate. A [CupertinoPicker] is
/// driven and observed through a [FixedExtentScrollController], which nothing
/// native can be attached to — a caller may hold one, read
/// [FixedExtentScrollController.selectedItem] from it, or animate it. So
/// upstream's [ListWheelScrollView] is kept, laid out and unpainted, with the
/// controller still attached to it; the `UIPickerView` sits over the top and
/// is what the user touches. A turn of the native wheel jumps the Flutter one,
/// which drives upstream's own listener, which is what fires
/// [CupertinoPicker.onSelectedItemChanged] and the selection haptics. The
/// controller therefore stays the single source of truth and keeps working
/// exactly as its documentation says, while the wheel the user sees and feels
/// is the system's.
class NativeCupertinoPicker extends StatefulWidget {
  /// Creates the native backing for a [CupertinoPicker].
  const NativeCupertinoPicker({
    super.key,
    required this.titles,
    required this.selectedIndex,
    required this.onSelectedIndexChanged,
    required this.itemExtent,
    required this.sizedBy,
    this.textStyle,
    this.backgroundColor,
  });

  /// The row labels, in order.
  final List<String> titles;

  /// The row the wheel is resting on.
  final int selectedIndex;

  /// Called with the row the user turned the wheel to.
  final ValueChanged<int> onSelectedIndexChanged;

  /// The row height, in logical pixels.
  final double itemExtent;

  /// The Flutter-painted subtree whose layout fixes this picker's size, and
  /// which keeps owning the scroll controller.
  final Widget sizedBy;

  /// The style the Flutter-painted picker would have used for a row.
  final TextStyle? textStyle;

  /// The colour painted behind the rows.
  final Color? backgroundColor;

  /// Why this configuration cannot be rendered by a `UIPickerView`, or null if
  /// it can.
  ///
  /// A `UIPickerView` draws its own cylinder, its own selection indicator and
  /// its own row dimming, and exposes none of it. Every knob upstream offers
  /// for that geometry is therefore a reason to keep the painter: a caller who
  /// moved [CupertinoPicker.diameterRatio] or turned the magnifier on asked
  /// for a particular shape, and the system wheel has one shape.
  ///
  /// This is also what keeps [CupertinoDatePicker]'s internal columns on the
  /// Flutter path when it falls back: every one of them sets the magnifier and
  /// an off-axis fraction.
  static String? fallbackReason({
    required Object? childDelegate,
    required bool looping,
    required double diameterRatio,
    required double offAxisFraction,
    required bool useMagnifier,
    required double magnification,
    required double squeeze,
    required Object? selectionOverlay,
    required bool titlesDescribed,
  }) {
    // [describeTitles] refuses an empty list, so `titlesDescribed` is false
    // here for both an unreadable row and no rows at all. Told apart so that
    // the reason a caller reads says which it was, and so that the two cannot
    // both fire -- see the gates on the four delegate-shaped entries below.
    final bool listed = childDelegate is ListWheelChildListDelegate;
    final bool noRows =
        childDelegate is ListWheelChildListDelegate && childDelegate.children.isEmpty;
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      // Four delegate-shaped reasons, two of which used to fire for delegates
      // they were not true of (#64).
      //
      // `ListWheelChildLoopingListDelegate` extends `ListWheelChildDelegate`
      // rather than `ListWheelChildListDelegate`, so it failed the `listed`
      // test and was told its rows "are built lazily" -- false, it is holding
      // every one of them. Looping is its true reason, and now its only one.
      // `looping` and the delegate's type are the same fact from two
      // directions and the call site derives the flag from exactly this class,
      // so the gate reads the flag rather than testing the type twice.
      //
      // The last entry was worse, because it fired for *every* delegate the
      // type test refused. [describeTitles] answers null on the type alone, so
      // `titlesDescribed` is false for a looping delegate and for a builder
      // delegate whose every row may be a plain [Text] -- and both were told a
      // row "holds a widget", which nothing here has looked at. It is gated on
      // `listed` now, which is the only case where that is something known.
      'UIPickerView does not loop': looping,
      'the rows are built lazily, and a UIPickerView needs them all up front':
          !listed && !looping,
      'there are no rows, and a UIPickerView with none has nothing to select': noRows,
      'a row holds a widget, and a UIPickerView row holds only a string':
          !titlesDescribed && !noRows && listed,
      'diameterRatio is not the default; UIPickerView has one cylinder':
          diameterRatio != 1.07,
      'offAxisFraction is set; UIPickerView has no off-axis mode': offAxisFraction != 0.0,
      'useMagnifier is set; UIPickerView draws its own selection indicator': useMagnifier,
      'magnification is not 1.0': magnification != 1.0,
      'squeeze is not the default': squeeze != 1.45,
      // Both directions of the same property, because its default is a widget
      // rather than null. A caller who asked for *no* highlight cannot be
      // given one, because UIPickerView always draws its own; a caller who
      // asked for their *own* highlight cannot be given that either, because
      // the Flutter subtree that would paint it is laid out at opacity 0 on
      // this path. Only the standard highlight is the one the system wheel
      // already draws.
      //
      // [CupertinoDatePicker] asks the same question with the opposite
      // polarity -- `datePickerFallbackReason` refuses any non-null
      // `selectionOverlayBuilder` -- and both are right: that one takes a
      // *builder* whose null means "use the standard highlight", so it has no
      // "no highlight at all" case for the first of these two entries to
      // mirror, and no default instance for the second.
      'selectionOverlay is null; UIPickerView always draws its indicator':
          selectionOverlay == null,
      'selectionOverlay is not the standard one; UIPickerView draws its own':
          selectionOverlay != null && !_isDefaultSelectionOverlay(selectionOverlay),
    });
  }

  /// Whether [overlay] is the highlight a [CupertinoPicker] draws when its
  /// caller asked for nothing in particular.
  ///
  /// The type alone is not enough. [CupertinoPickerDefaultSelectionOverlay]
  /// takes a background colour and the two cap-edge flags, and an instance
  /// with any of the three moved is as custom as a hand-written box: a pink
  /// highlight, or the uncapped one a multi-column picker is built from, is
  /// still something `UIPickerView` cannot be asked to draw. So the
  /// expressible case is that class with all three of its defaults, and
  /// nothing else.
  ///
  /// [CupertinoDatePicker] is the proof that the type is not enough: its own
  /// columns are given `_startSelectionOverlay`, `_centerSelectionOverlay` and
  /// `_endSelectionOverlay`, which are three instances of this class with the
  /// cap edges turned off so the highlights join up across the columns. A bare
  /// type test would have called all three "the default".
  static bool _isDefaultSelectionOverlay(Object overlay) {
    return overlay is CupertinoPickerDefaultSelectionOverlay &&
        overlay.background == CupertinoColors.tertiarySystemFill &&
        overlay.capStartEdge &&
        overlay.capEndEdge;
  }

  /// The row labels for [delegate], or null if there are no rows or any row is
  /// not plain text.
  ///
  /// Refusing the empty list is the same answer [NativeMenuDescriber.describe]
  /// gives, and for the same reason: a system control with nothing in it is
  /// not worth being a platform view, and a `UIPickerView` with no rows has
  /// nothing to select, so [CupertinoPicker.onSelectedItemChanged] could never
  /// fire. [CupertinoPicker] is the only one of the list-taking widgets that
  /// permits it — it has no assert on `children` — and upstream's painted form
  /// draws an empty wheel, which is what this keeps.
  static List<String>? describeTitles(ListWheelChildDelegate delegate) {
    if (delegate is! ListWheelChildListDelegate) {
      return null;
    }
    if (delegate.children.isEmpty) {
      return null;
    }
    final List<String> titles = <String>[];
    for (final Widget child in delegate.children) {
      // `Center(child: Text('Apple'))` is how the documentation itself writes
      // a row, and a `UIPickerView` centres its rows anyway, so reading
      // through the wrappers is not a liberty — it is reading the same intent
      // the native row already expresses. The set is [NativeLabel]'s, shared
      // with the four sibling describers since #66, and it is the same four
      // this function used to spell out for itself.
      final String? title = NativeLabel.titleOf(child);
      if (title == null) {
        return null;
      }
      titles.add(title);
    }
    return titles;
  }

  @override
  State<NativeCupertinoPicker> createState() => _NativeCupertinoPickerState();
}

/// Stateful only so that the object registered to receive the wheel's events
/// outlives a rebuild. The widget itself is replaced on every build, and the
/// registration is made once, when the platform view is created.
class _NativeCupertinoPickerState extends State<NativeCupertinoPicker>
    implements PickerEvents {
  NativePropertyPush<PickerProperties> _bind(String suffix) {
    PickerEvents.setUp(this, messageChannelSuffix: suffix);
    return PickerApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    PickerEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onSelectedIndexChanged(int index) {
    widget.onSelectedIndexChanged(index);
  }

  @override
  Widget build(BuildContext context) {
    final PickerProperties properties = PickerProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      titles: widget.titles,
      selectedIndex: widget.selectedIndex,
      itemExtent: widget.itemExtent,
      fontSize: widget.textStyle?.fontSize,
      fontWeight: NativeCodec.fontWeight(widget.textStyle?.fontWeight),
      foregroundColor: NativeCodec.encodeColor(widget.textStyle?.color, context),
      backgroundColor: NativeCodec.encodeColor(widget.backgroundColor, context),
    );

    return NativeMeasuredView(
      sizedBy: widget.sizedBy,
      child: NativeControlView<PickerProperties>(
        control: CupertinoNativeControl.picker,
        properties: properties,
        bind: _bind,
        unbind: _unbind,
      ),
    );
  }
}
