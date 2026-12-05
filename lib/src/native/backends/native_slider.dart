// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../slider.dart';
library;

import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoSlider] as a real `UISlider` (iOS) or `NSSlider`
/// (macOS).
class NativeCupertinoSlider extends StatefulWidget {
  /// Creates the native backing for a [CupertinoSlider].
  const NativeCupertinoSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.height,
    required this.unboundedWidth,
    this.divisions,
    this.onChangeStart,
    this.onChangeEnd,
    this.activeColor,
    this.thumbColor,
  });

  /// The current value.
  final double value;

  /// The lowest value the slider can take.
  final double min;

  /// The highest value the slider can take.
  final double max;

  /// Called as the user drags. Null disables the control.
  final ValueChanged<double>? onChanged;

  /// Called when a drag begins.
  final ValueChanged<double>? onChangeStart;

  /// Called when a drag ends.
  final ValueChanged<double>? onChangeEnd;

  /// The number of discrete steps, or null for a continuous slider.
  ///
  /// `UISlider` is always continuous, so the native side snaps the value
  /// itself; `NSSlider` has `numberOfTickMarks` and snaps on its own.
  final int? divisions;

  /// The track colour before the thumb. Maps to
  /// `UISlider.minimumTrackTintColor`.
  final Color? activeColor;

  /// The thumb colour. Maps to `UISlider.thumbTintColor`.
  final Color? thumbColor;

  /// The height upstream's render object reports.
  final double height;

  /// The width upstream's render object reports when width is unbounded.
  final double unboundedWidth;

  @override
  State<NativeCupertinoSlider> createState() => _NativeCupertinoSliderState();
}

class _NativeCupertinoSliderState extends State<NativeCupertinoSlider>
    implements SliderEvents {
  NativePropertyPush<SliderProperties> _bind(String suffix) {
    SliderEvents.setUp(this, messageChannelSuffix: suffix);
    return SliderApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    SliderEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onChanged(double value) {
    widget.onChanged?.call(value);
  }

  @override
  void onChangeStart(double value) {
    widget.onChangeStart?.call(value);
  }

  @override
  void onChangeEnd(double value) {
    widget.onChangeEnd?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final SliderProperties properties = SliderProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      value: widget.value,
      min: widget.min,
      max: widget.max,
      divisions: widget.divisions,
      enabled: widget.onChanged != null,
      activeColor: NativeCodec.encodeColor(widget.activeColor, context),
      thumbColor: NativeCodec.encodeColor(widget.thumbColor, context),
    );

    // Mirrors _RenderCupertinoSlider's layout: the slider takes all the width
    // it is offered, and falls back to its preferred width when width is
    // unbounded. Doing this here rather than hard-coding a SizedBox keeps the
    // native path laying out exactly as upstream's render object does.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SizedBox(
          width: constraints.hasBoundedWidth ? constraints.maxWidth : widget.unboundedWidth,
          height: widget.height,
          child: Semantics(
            slider: true,
            enabled: widget.onChanged != null,
            value: widget.value.toStringAsFixed(1),
            child: NativeControlView<SliderProperties>(
              control: CupertinoNativeControl.slider,
              properties: properties,
              bind: _bind,
              unbind: _unbind,
            ),
          ),
        );
      },
    );
  }
}

/// Why a slider configuration cannot be rendered natively, or null if it can.
///
/// Unlike the switch, every [CupertinoSlider] property maps onto the system
/// control, so this is always null today. It exists so the call site in
/// `slider.dart` has the same shape as the others and so a future upstream
/// property that does not map has an obvious place to be declared.
String? nativeSliderFallbackReason() => CupertinoNativeBackend.describeFallback(
  const <String, bool>{},
);
