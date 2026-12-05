// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../picker.dart';
library;

import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_measured_view.dart';
import '../native_view.dart';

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
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'the rows are built lazily, and a UIPickerView needs them all up front':
          childDelegate is! ListWheelChildListDelegate,
      'a row holds a widget, and a UIPickerView row holds only a string':
          !titlesDescribed,
      'UIPickerView does not loop': looping,
      'diameterRatio is not the default; UIPickerView has one cylinder':
          diameterRatio != 1.07,
      'offAxisFraction is set; UIPickerView has no off-axis mode': offAxisFraction != 0.0,
      'useMagnifier is set; UIPickerView draws its own selection indicator': useMagnifier,
      'magnification is not 1.0': magnification != 1.0,
      'squeeze is not the default': squeeze != 1.45,
      'selectionOverlay is null; UIPickerView always draws its indicator':
          selectionOverlay == null,
    });
  }

  /// The row labels for [delegate], or null if any row is not plain text.
  static List<String>? describeTitles(ListWheelChildDelegate delegate) {
    if (delegate is! ListWheelChildListDelegate) {
      return null;
    }
    final List<String> titles = <String>[];
    for (final Widget child in delegate.children) {
      final String? title = NativeCodec.titleOf(child) ?? _titleOfWrapped(child);
      if (title == null) {
        return null;
      }
      titles.add(title);
    }
    return titles;
  }

  /// The text inside the one-child wrappers a row is normally written with.
  ///
  /// `Center(child: Text('Apple'))` is how the documentation itself writes a
  /// row, and a `UIPickerView` centres its rows anyway, so unwrapping those is
  /// not a liberty — it is reading the same intent the native row already
  /// expresses.
  static String? _titleOfWrapped(Widget child) {
    final Widget? inner = switch (child) {
      Center(:final Widget? child) => child,
      Align(:final Widget? child) => child,
      Padding(:final Widget? child) => child,
      SizedBox(:final Widget? child) => child,
      _ => null,
    };
    if (inner == null) {
      return null;
    }
    return NativeCodec.titleOf(inner) ?? _titleOfWrapped(inner);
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
