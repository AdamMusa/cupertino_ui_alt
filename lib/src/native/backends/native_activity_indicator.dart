// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../activity_indicator.dart';
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoActivityIndicator] as a real `UIActivityIndicatorView`
/// (iOS) or a spinning `NSProgressIndicator` (macOS).
class NativeCupertinoActivityIndicator extends StatelessWidget {
  /// Creates the native backing for a [CupertinoActivityIndicator].
  const NativeCupertinoActivityIndicator({
    super.key,
    required this.animating,
    required this.radius,
    required this.defaultRadius,
    this.color,
  });

  /// Whether the spinner is animating.
  final bool animating;

  /// Half the side of the square the indicator occupies.
  final double radius;

  /// The radius at which the system control is used unscaled.
  ///
  /// `UIActivityIndicatorView` comes in fixed sizes rather than an arbitrary
  /// radius, so anything other than this radius is reached by scaling the
  /// view. Passed in from upstream's own constant rather than duplicated here.
  final double defaultRadius;

  /// The spinner's colour.
  final Color? color;

  /// Why this configuration cannot be rendered natively, or null if it can.
  static String? fallbackReason({required double progress}) {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      // CupertinoActivityIndicator.partiallyRevealed draws a fraction of the
      // ticks. UIActivityIndicatorView is all-or-nothing, so a partially
      // revealed indicator keeps the Flutter painter.
      'progress is partially revealed, which UIActivityIndicatorView cannot do':
          progress != 1.0,
    });
  }

  /// Binds the property channel only.
  ///
  /// The schema gives the indicator no `@FlutterApi`, because a spinner has
  /// nothing to tell the Dart side: it is driven entirely from above.
  NativePropertyPush<ActivityIndicatorProperties> _bind(String suffix) {
    return ActivityIndicatorApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    // Nothing was registered, so there is nothing to release.
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: radius * 2,
      child: NativeControlView<ActivityIndicatorProperties>(
        control: CupertinoNativeControl.activityIndicator,
        // An indicator takes no input; letting it swallow touches would make
        // a spinner inside a button eat the tap.
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        properties: ActivityIndicatorProperties(
          theme: NativeCodec.theme(context),
          animating: animating,
          radius: radius,
          defaultRadius: defaultRadius,
          color: NativeCodec.encodeColor(color, context),
        ),
        bind: _bind,
        unbind: _unbind,
      ),
    );
  }
}

/// Renders a [CupertinoLinearActivityIndicator] as a real `UIProgressView`
/// (iOS) or a bar `NSProgressIndicator` (macOS).
class NativeCupertinoLinearActivityIndicator extends StatelessWidget {
  /// Creates the native backing for a [CupertinoLinearActivityIndicator].
  const NativeCupertinoLinearActivityIndicator({
    super.key,
    required this.progress,
    required this.height,
    this.color,
    this.trackColor,
  });

  /// Progress from 0.0 to 1.0.
  final double progress;

  /// The bar's height.
  final double height;

  /// The colour of the filled portion.
  final Color? color;

  /// The colour of the unfilled portion.
  ///
  /// Sent explicitly rather than left to the system control: `UIProgressView`
  /// defaults to a track so light it is nearly invisible on a white
  /// background, where upstream paints `CupertinoColors.systemFill`. Passing
  /// upstream's colour down keeps a real `UIProgressView` on screen while
  /// matching what the Flutter-painted version looks like.
  final Color? trackColor;

  /// The tallest bar the system control can represent faithfully.
  ///
  /// `UIProgressView` and bar-style `NSProgressIndicator` both draw a bar of a
  /// fixed height — about 4pt — that cannot be stretched without distorting
  /// the control's own corner radii and insets. A
  /// [CupertinoLinearActivityIndicator] near that height is rendered natively
  /// and the half-point difference from the 4.5 default is invisible; anything
  /// deliberately thicker keeps the Flutter painter, which can draw it at the
  /// requested height.
  static const double maxNativeHeight = 6.0;

  /// Why this configuration cannot be rendered natively, or null if it can.
  static String? fallbackReason({required double height}) {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'height is taller than the fixed bar height of UIProgressView/NSProgressIndicator':
          height > maxNativeHeight,
    });
  }

  /// Binds the property channel only; the bar reports nothing upwards, so the
  /// schema gives it no `@FlutterApi`.
  NativePropertyPush<LinearActivityIndicatorProperties> _bind(String suffix) {
    return LinearActivityIndicatorApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    // Nothing was registered, so there is nothing to release.
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: NativeControlView<LinearActivityIndicatorProperties>(
        control: CupertinoNativeControl.linearActivityIndicator,
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        properties: LinearActivityIndicatorProperties(
          theme: NativeCodec.theme(context),
          progress: progress,
          // No height: the SizedBox above already gives the platform view its
          // box, and a second copy over the channel is one more thing that can
          // disagree with the first. The schema has no field for it either.
          color: NativeCodec.encodeColor(color, context),
          trackColor: NativeCodec.encodeColor(trackColor, context),
        ),
        bind: _bind,
        unbind: _unbind,
      ),
    );
  }
}
