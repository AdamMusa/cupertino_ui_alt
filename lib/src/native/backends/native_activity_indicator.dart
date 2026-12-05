// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../activity_indicator.dart';
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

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

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: radius * 2,
      child: NativeControlView(
        control: CupertinoNativeControl.activityIndicator,
        // An indicator takes no input; letting it swallow touches would make
        // a spinner inside a button eat the tap.
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        properties: <String, Object?>{
          ...NativeCodec.themeProperties(context),
          'animating': animating,
          'radius': radius,
          'defaultRadius': defaultRadius,
          'color': NativeCodec.encodeColor(color, context),
        },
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

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: NativeControlView(
        control: CupertinoNativeControl.linearActivityIndicator,
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        properties: <String, Object?>{
          ...NativeCodec.themeProperties(context),
          'progress': progress,
          // No height: the SizedBox above already gives the platform view its
          // box, and a second copy over the channel is one more thing that can
          // disagree with the first.
          'color': NativeCodec.encodeColor(color, context),
          'trackColor': NativeCodec.encodeColor(trackColor, context),
        },
      ),
    );
  }
}
