// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../segmented_control.dart';
/// @docImport '../../sliding_segmented_control.dart';
/// @docImport 'native_tab_bar.dart';
library;

import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
// The schema's own NativeSegment and NativeSegmentedStyle carry the same names
// as the widget-facing ones declared below, which a caller of this file
// already uses. The wire forms are therefore reached through a prefix rather
// than renaming an API upstream's widgets pass through.
import '../generated/cupertino_native.g.dart' as wire;
import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_measured_view.dart';
import '../native_view.dart';
import 'native_label.dart';

/// Which of the two segmented-control looks a native control is standing in
/// for.
enum NativeSegmentedStyle {
  /// [CupertinoSlidingSegmentedControl]: the control iOS has shipped since
  /// iOS 13, a sliding thumb inside a filled track.
  ///
  /// `UISegmentedControl`'s only style, and `NSSegmentedControl`'s
  /// `.automatic`.
  sliding,

  /// [CupertinoSegmentedControl]: the bordered look iOS used up to iOS 12.
  ///
  /// AppKit still draws it — `NSSegmentedControl.roundRect` — so macOS gets
  /// the real thing. UIKit does not: iOS 13 replaced the bordered style
  /// outright, and `UISegmentedControl` has no way back to it. On iOS this
  /// therefore renders as the current system segmented control, which is what
  /// iOS itself shows an app that asks for one.
  bordered;

  /// This style as the native side reads it.
  wire.NativeSegmentedStyle toWire() {
    return switch (this) {
      NativeSegmentedStyle.sliding => wire.NativeSegmentedStyle.sliding,
      NativeSegmentedStyle.bordered => wire.NativeSegmentedStyle.bordered,
    };
  }
}

/// One segment's content, reduced to what a system control can hold.
@immutable
class NativeSegment {
  /// Creates a segment described by a title, a symbol, or both.
  const NativeSegment({this.title, this.symbol, required this.enabled})
    : assert(title != null || symbol != null);

  /// The segment's label text, if it shows text.
  final String? title;

  /// The segment's SF Symbol name, if it shows an icon.
  final String? symbol;

  /// Whether the segment can be selected by the user.
  final bool enabled;

  /// Describes [child] as a segment, or returns null if a system segment
  /// cannot hold it.
  ///
  /// A `UISegmentedControl` segment holds a string or an image, nothing else.
  /// Anything richer — a [Row], a [Container], a [Text.rich] — has no native
  /// form, and a control that dropped it would be showing something the
  /// caller did not ask for.
  ///
  /// Read through [NativeLabel]'s wrappers since #66: a system segment centres
  /// and insets its own label, so a [Padding] or a [Center] around the
  /// caller's [Text] says nothing the control is not doing anyway. This used
  /// to read through nothing, which made
  /// `CupertinoSegmentedControl(children: {0: Center(child: Text('Day'))})`
  /// keep the painter while the same child in a dialog action went native.
  static NativeSegment? describe(Widget child, {required bool enabled}) {
    if (NativeLabel.titleOf(child) case final String title) {
      return NativeSegment(title: title, enabled: enabled);
    }
    if (NativeLabel.symbolOf(child) case final String symbol) {
      return NativeSegment(symbol: symbol, enabled: enabled);
    }
    return null;
  }

  /// This segment as the native side reads it.
  wire.NativeSegment toWire() {
    return wire.NativeSegment(title: title, symbol: symbol, enabled: enabled);
  }

  @override
  bool operator ==(Object other) {
    return other is NativeSegment &&
        other.title == title &&
        other.symbol == symbol &&
        other.enabled == enabled;
  }

  @override
  int get hashCode => Object.hash(title, symbol, enabled);
}

/// Renders a segmented control as a real `UISegmentedControl` (iOS) or
/// `NSSegmentedControl` (macOS).
///
/// Not a public widget. [CupertinoSegmentedControl] and
/// [CupertinoSlidingSegmentedControl] build this in place of their own render
/// object when [CupertinoNativeBackend.shouldRenderNatively] says so.
///
/// The size comes from [sizedBy], the subtree upstream would have built: a
/// segmented control's width is derived from its widest segment, and
/// [NativeMeasuredView] keeps that arithmetic where upstream put it rather
/// than restating it in Swift.
class NativeCupertinoSegmentedControl extends StatefulWidget {
  /// Creates the native backing for a segmented control.
  const NativeCupertinoSegmentedControl({
    super.key,
    required this.segments,
    required this.selectedIndex,
    required this.onValueChanged,
    required this.style,
    required this.sizedBy,
    this.momentary = false,
    this.proportionalWidth = false,
    this.thumbColor,
    this.backgroundColor,
    this.borderColor,
    this.foregroundColor,
    this.selectedForegroundColor,
    this.disabledForegroundColor,
    this.textStyle,
  });

  /// The segments, in the order they appear.
  final List<NativeSegment> segments;

  /// The index of the selected segment, or null when none is.
  final int? selectedIndex;

  /// Called with the index the user picked.
  final ValueChanged<int> onValueChanged;

  /// Which look this control is standing in for.
  final NativeSegmentedStyle style;

  /// The Flutter-painted subtree whose layout fixes this control's size.
  final Widget sizedBy;

  /// Whether a tap selects the segment or only flashes it.
  ///
  /// Maps to `UISegmentedControl.isMomentary` and
  /// `NSSegmentedControl.trackingMode = .momentary`.
  final bool momentary;

  /// Whether each segment is as wide as its own content rather than as wide as
  /// the widest.
  ///
  /// Maps to `apportionsSegmentWidthsByContent` and
  /// `NSSegmentedControl.segmentDistribution = .fit`.
  final bool proportionalWidth;

  /// The colour of the selected segment's thumb.
  final Color? thumbColor;

  /// The colour of the track behind the segments.
  final Color? backgroundColor;

  /// The border colour, for the bordered style on macOS.
  final Color? borderColor;

  /// The label colour of an unselected segment.
  final Color? foregroundColor;

  /// The label colour of the selected segment.
  final Color? selectedForegroundColor;

  /// The label colour of a disabled segment.
  final Color? disabledForegroundColor;

  /// The text style the Flutter-painted control would have used for a label.
  final TextStyle? textStyle;

  /// Why these segments cannot be rendered by a system control, or null if
  /// they can.
  ///
  /// Call this before building, and pass the result to
  /// [CupertinoNativeBackend.shouldRenderNatively] so that a control whose
  /// segments hold arbitrary widgets keeps upstream's render object instead of
  /// losing them.
  ///
  /// ## This is the odd one of the reason-reporting styles (#64)
  ///
  /// Every other backend hands a map to
  /// [CupertinoNativeBackend.describeFallback] and gets back every reason that
  /// applies. This one loops, returns at the first offending child, and names
  /// that child's `runtimeType` — so its answer is one sentence built from the
  /// caller's own tree, while [NativeCupertinoTabBar.fallbackReason] answers
  /// the same question about an icon with a fixed sentence that names nothing.
  ///
  /// Both are defensible on their own and neither is changing here: a
  /// segmented control's children are the whole of what makes it
  /// unexpressible, and naming the first one is the most useful thing a
  /// developer can be told. What a reader needs to know is that the two
  /// strings are not alike and nothing can treat them alike — this one varies
  /// with the tree, stops at the first problem, and is not produced by
  /// `describeFallback` at all.
  static String? fallbackReason({required Iterable<Widget> children}) {
    for (final Widget child in children) {
      if (NativeSegment.describe(child, enabled: true) == null) {
        return 'a segment holds a ${child.runtimeType}, and a native segment '
            'holds only a string or an SF Symbol';
      }
    }
    return null;
  }

  /// The segments for [children], or null if any of them has no native form.
  ///
  /// An empty map describes as an empty list of segments rather than as no
  /// native form, which is deliberate only in the sense that it is
  /// unreachable: `CupertinoSegmentedControl` asserts `children.length >= 2`.
  /// Said here because the sibling describers disagree about the empty case —
  /// [NativeMenuDescriber.describe] and [NativeCupertinoPicker.describeTitles]
  /// both refuse it — and the next reader should know this one is not an
  /// oversight that survived. See #68.
  static List<NativeSegment>? describeAll<T extends Object>(
    Map<T, Widget> children,
    Set<T> disabledChildren,
  ) {
    final List<NativeSegment> segments = <NativeSegment>[];
    for (final MapEntry<T, Widget> entry in children.entries) {
      final NativeSegment? segment = NativeSegment.describe(
        entry.value,
        enabled: !disabledChildren.contains(entry.key),
      );
      if (segment == null) {
        return null;
      }
      segments.add(segment);
    }
    return segments;
  }

  @override
  State<NativeCupertinoSegmentedControl> createState() =>
      _NativeCupertinoSegmentedControlState();
}

/// Holds the control's end of the typed channels.
///
/// The generated [SegmentedControlEvents] receiver is registered once, when the
/// platform view is created, so it has to be something that outlives a
/// rebuild: a [State] does, and reads the current [ValueChanged] off `widget`
/// when a tap arrives.
class _NativeCupertinoSegmentedControlState extends State<NativeCupertinoSegmentedControl>
    implements SegmentedControlEvents {
  NativePropertyPush<SegmentedControlProperties> _bind(String suffix) {
    SegmentedControlEvents.setUp(this, messageChannelSuffix: suffix);
    return SegmentedControlApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    SegmentedControlEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onValueChanged(int index) {
    widget.onValueChanged(index);
  }

  @override
  Widget build(BuildContext context) {
    final SegmentedControlProperties properties = SegmentedControlProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      segments: widget.segments
          .map((NativeSegment segment) => segment.toWire())
          .toList(growable: false),
      // -1 rather than null: `UISegmentedControl` spells "nothing selected" as
      // `noSegment`, while null in this struct means "this widget has no value
      // here", which the native side answers by leaving the selection alone.
      // See the schema's note on selectedIndex.
      selectedIndex: widget.selectedIndex ?? -1,
      style: widget.style.toWire(),
      momentary: widget.momentary,
      proportionalWidth: widget.proportionalWidth,
      fontSize: widget.textStyle?.fontSize,
      fontWeight: NativeCodec.fontWeight(widget.textStyle?.fontWeight),
      thumbColor: NativeCodec.encodeColor(widget.thumbColor, context),
      backgroundColor: NativeCodec.encodeColor(widget.backgroundColor, context),
      borderColor: NativeCodec.encodeColor(widget.borderColor, context),
      foregroundColor: NativeCodec.encodeColor(widget.foregroundColor, context),
      selectedForegroundColor: NativeCodec.encodeColor(
        widget.selectedForegroundColor,
        context,
      ),
      disabledForegroundColor: NativeCodec.encodeColor(
        widget.disabledForegroundColor,
        context,
      ),
    );

    return Semantics(
      container: true,
      child: NativeMeasuredView(
        sizedBy: widget.sizedBy,
        child: NativeControlView<SegmentedControlProperties>(
          control: widget.style == NativeSegmentedStyle.sliding
              ? CupertinoNativeControl.slidingSegmentedControl
              : CupertinoNativeControl.segmentedControl,
          properties: properties,
          bind: _bind,
          unbind: _unbind,
        ),
      ),
    );
  }
}
