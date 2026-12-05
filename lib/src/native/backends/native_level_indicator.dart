// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_level_indicator.dart';
library;

import 'package:flutter/widgets.dart';

import '../cupertino_level_indicator.dart';
import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoLevelIndicator] as a real `NSLevelIndicator`.
///
/// Not a public widget: [CupertinoLevelIndicator] builds it on macOS and
/// composes the indicator out of this package's own widgets everywhere else.
///
/// There is no `fallbackReason` here, and nothing for one to say: every field
/// of `LevelIndicatorProperties` lands on a documented `NSLevelIndicator`
/// property, so no configuration of this widget is beyond the system control.
/// A non-macOS platform gets the composed version because
/// `CupertinoNativeBackend.shouldRenderNatively` already answers false for
/// [CupertinoNativeControl.levelIndicator] there.
class NativeCupertinoLevelIndicator extends StatefulWidget {
  /// Creates the native backing for a [CupertinoLevelIndicator].
  const NativeCupertinoLevelIndicator({
    super.key,
    required this.style,
    required this.value,
    required this.min,
    required this.max,
    required this.warningValue,
    required this.criticalValue,
    required this.tickMarkCount,
    required this.majorTickMarkCount,
    required this.tickMarkPosition,
    required this.onChanged,
    required this.enabled,
  });

  /// Which of the four indicators to draw.
  /// `NSLevelIndicator.levelIndicatorStyle`.
  final CupertinoLevelIndicatorStyle style;

  /// The level shown. `NSLevelIndicator.doubleValue`.
  final double value;

  /// The bottom of the scale. `NSLevelIndicator.minValue`.
  final double min;

  /// The top of the scale. `NSLevelIndicator.maxValue`.
  final double max;

  /// Where the fill turns yellow. `NSLevelIndicator.warningValue`, read only
  /// by the two capacity styles.
  final double? warningValue;

  /// Where the fill turns red. `NSLevelIndicator.criticalValue`, read only by
  /// the two capacity styles.
  final double? criticalValue;

  /// `NSLevelIndicator.numberOfTickMarks`.
  final int tickMarkCount;

  /// `NSLevelIndicator.numberOfMajorTickMarks`.
  final int majorTickMarkCount;

  /// `NSLevelIndicator.tickMarkPosition`.
  final CupertinoLevelIndicatorTickMarkPosition tickMarkPosition;

  /// Called with the value the user dragged the control to.
  ///
  /// Null is the ordinary case: it leaves `NSLevelIndicator.isEditable` false,
  /// which is the property's own default, and an indicator that is not
  /// editable has no action to send.
  final ValueChanged<double>? onChanged;

  /// Whether the control can be used. `NSControl.isEnabled`.
  final bool enabled;

  @override
  State<NativeCupertinoLevelIndicator> createState() =>
      _NativeCupertinoLevelIndicatorState();
}

class _NativeCupertinoLevelIndicatorState extends State<NativeCupertinoLevelIndicator>
    implements LevelIndicatorEvents {
  NativePropertyPush<LevelIndicatorProperties> _bind(String suffix) {
    LevelIndicatorEvents.setUp(this, messageChannelSuffix: suffix);
    return LevelIndicatorApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    LevelIndicatorEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onChanged(double value) {
    // The control has already moved. Report where it moved to; the parent
    // decides whether the change sticks, and the rebuild pushes the
    // authoritative value back down. Writing `doubleValue` natively sends no
    // action, so that echo cannot come back around.
    //
    // A non-editable indicator never gets here: AppKit sends no action for a
    // level the user cannot move, and the Swift view keeps its target wired
    // either way rather than rewiring it on every push.
    widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final LevelIndicatorProperties properties = LevelIndicatorProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      value: widget.value,
      minValue: widget.min,
      maxValue: widget.max,
      // Null, not zero, when the widget has no threshold: zero is AppKit's own
      // warningValue and criticalValue, and a push carrying null is what
      // leaves them standing. Sending 0.0 would say the same thing here, but
      // only by accident of the default -- the struct's contract is that a
      // null field means this widget has no value for it.
      warningValue: widget.warningValue,
      criticalValue: widget.criticalValue,
      style: switch (widget.style) {
        CupertinoLevelIndicatorStyle.relevancy => NativeLevelIndicatorStyle.relevancy,
        CupertinoLevelIndicatorStyle.continuousCapacity =>
          NativeLevelIndicatorStyle.continuousCapacity,
        CupertinoLevelIndicatorStyle.discreteCapacity =>
          NativeLevelIndicatorStyle.discreteCapacity,
        CupertinoLevelIndicatorStyle.rating => NativeLevelIndicatorStyle.rating,
      },
      numberOfTickMarks: widget.tickMarkCount,
      numberOfMajorTickMarks: widget.majorTickMarkCount,
      tickMarkPosition: switch (widget.tickMarkPosition) {
        CupertinoLevelIndicatorTickMarkPosition.below => NativeTickMarkPosition.below,
        CupertinoLevelIndicatorTickMarkPosition.above => NativeTickMarkPosition.above,
      },
      // The one place onChanged means something other than "enabled": an
      // indicator with no callback is still a live gauge, it just cannot be
      // dragged. See CupertinoLevelIndicator.enabled.
      editable: widget.onChanged != null,
      enabled: widget.enabled,
    );

    return NativeControlView<LevelIndicatorProperties>(
      control: CupertinoNativeControl.levelIndicator,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
