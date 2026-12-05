// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_glass_container.dart';
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../cupertino_glass_container.dart';
import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// The platform view behind a [CupertinoGlassContainer]: a real
/// `UIGlassContainerEffect` or `NSGlassEffectContainerView` holding one glass
/// panel per [rects] entry.
///
/// Unlike every other backend here, this one is not a control and does not
/// have its geometry decided by the system. The panels are grouped glass
/// shapes under Flutter widgets, so Flutter is the only thing that knows where
/// they belong; [rects] is the answer, measured after layout by
/// [CupertinoGlassContainer] and pushed down.
class NativeCupertinoGlassContainer extends StatelessWidget {
  /// Puts a glass panel under each of [rects].
  const NativeCupertinoGlassContainer({
    super.key,
    required this.rects,
    required this.spacing,
    required this.cornerRadius,
    required this.style,
    this.tintColor,
  });

  /// Where the panels go, in this view's own coordinates.
  ///
  /// Top-left origin, logical pixels. An empty list is a legitimate state and
  /// not an error: it is what the first frame looks like, before anything has
  /// been laid out to measure.
  final List<Rect> rects;

  /// The proximity at which neighbouring panels begin to merge.
  final double spacing;

  /// The corner radius every panel is given.
  final double cornerRadius;

  /// Which of the two glass materials the panels are made of.
  final CupertinoGlassStyle style;

  /// A colour to tint the glass toward.
  final Color? tintColor;

  /// The wire form of [CupertinoGlassStyle].
  ///
  /// A `switch` rather than an index, so a case added to either enum stops
  /// this compiling instead of silently shifting.
  static NativeGlassStyle wireStyle(CupertinoGlassStyle style) {
    return switch (style) {
      CupertinoGlassStyle.regular => NativeGlassStyle.regular,
      CupertinoGlassStyle.clear => NativeGlassStyle.clear,
    };
  }

  /// One wire panel per rect.
  static List<GlassPanelGeometry> geometries(List<Rect> rects, double cornerRadius) {
    return <GlassPanelGeometry>[
      for (final Rect rect in rects)
        GlassPanelGeometry(
          x: rect.left,
          y: rect.top,
          width: rect.width,
          height: rect.height,
          cornerRadius: cornerRadius,
        ),
    ];
  }

  /// No `@FlutterApi` in the schema: a glass panel is inert and reports
  /// nothing, so binding it is only creating the host API. The same shape the
  /// bar backdrop has.
  NativePropertyPush<GlassContainerProperties> _bind(String suffix) {
    return GlassContainerApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {}

  @override
  Widget build(BuildContext context) {
    final GlassContainerProperties properties = GlassContainerProperties(
      theme: NativeCodec.theme(context),
      spacing: spacing,
      style: wireStyle(style),
      tintColor: NativeCodec.encodeColor(tintColor, context),
      panels: geometries(rects, cornerRadius),
    );

    return NativeControlView<GlassContainerProperties>(
      control: CupertinoNativeControl.glassContainer,
      // The glass is a backdrop. Everything interactive is in the Flutter
      // subtree above it, and the gaps between panels must not swallow a
      // touch meant for what is behind the cluster.
      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
