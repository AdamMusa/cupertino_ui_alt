// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../nav_bar.dart';
/// @docImport '../../bottom_tab_bar.dart';
/// @docImport '../cupertino_drawer.dart';
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Which system material a surface is made of.
///
/// These are `UIBlurEffect.Style` on iOS and `NSVisualEffectView.Material` on
/// macOS. The names are the roles Apple gives them rather than the thickness,
/// because the thickness that reads as "a bar" is not the same on both
/// platforms.
enum CupertinoNativeMaterial {
  /// The thinnest material, which blurs without tinting much.
  ///
  /// This is what backs a nav bar or a tab bar whose Flutter widget also paints
  /// a translucent colour of its own: the blur comes from the system and the
  /// tint stays Flutter's, so the surface looks like the widget asked for and
  /// the expensive part is done by the compositor.
  ultraThin,

  /// The material a navigation bar, tab bar or toolbar is made of.
  chrome,

  /// The material a sidebar is made of.
  sidebar,

  /// The material a sheet or a popover is made of.
  sheet,
}

/// Puts a real `UIVisualEffectView` / `NSVisualEffectView` behind [child].
///
/// This replaces a [BackdropFilter] rather than a painter, so it changes no
/// layout and no colour: the Flutter subtree above it is untouched, and only
/// the blur under it comes from the system instead of from Flutter's raster
/// pipeline.
///
/// That matters twice over. A `BackdropFilter` is among the most expensive
/// things a Flutter app can do on every frame — it reads back the scene behind
/// it — while a visual-effect view is composited by the window server for
/// nothing. And the system blur is the one the rest of the OS uses, so a bar
/// matches the sheet it sits under and the Control Center pulled over it.
///
/// Used by [CupertinoNavigationBar], [CupertinoSliverNavigationBar],
/// [CupertinoTabBar] and [CupertinoDrawer].
class NativeCupertinoBarMaterial extends StatelessWidget {
  /// Puts [material] behind [child].
  const NativeCupertinoBarMaterial({
    super.key,
    required this.material,
    required this.child,
    this.tintColor,
  });

  /// Which system material to use.
  final CupertinoNativeMaterial material;

  /// The widget drawn over the material. Laid out exactly as it would be
  /// without one.
  final Widget child;

  /// A colour to tint the material with, for a surface that has no Flutter
  /// colour of its own.
  ///
  /// Leave null when the Flutter subtree already paints a translucent colour,
  /// as a Cupertino bar does, or the surface ends up tinted twice.
  final Color? tintColor;

  /// The wire form of [CupertinoNativeMaterial].
  ///
  /// The two enums name the same four roles, but a `switch` rather than a name
  /// keeps them from drifting: a role added to either stops this compiling.
  static NativeBarMaterial _material(CupertinoNativeMaterial material) {
    return switch (material) {
      CupertinoNativeMaterial.ultraThin => NativeBarMaterial.ultraThin,
      CupertinoNativeMaterial.chrome => NativeBarMaterial.chrome,
      CupertinoNativeMaterial.sidebar => NativeBarMaterial.sidebar,
      CupertinoNativeMaterial.sheet => NativeBarMaterial.sheet,
    };
  }

  /// The backdrop has no `@FlutterApi` in the schema: it is inert and reports
  /// nothing, so binding it is only creating the host API.
  NativePropertyPush<BarMaterialProperties> _bind(String suffix) {
    return BarMaterialApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {}

  @override
  Widget build(BuildContext context) {
    final BarMaterialProperties properties = BarMaterialProperties(
      theme: NativeCodec.theme(context),
      material: _material(material),
      tintColor: NativeCodec.encodeColor(tintColor, context),
    );

    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        Positioned.fill(
          child: NativeControlView<BarMaterialProperties>(
            control: CupertinoNativeControl.barMaterial,
            // The material is a backdrop. Everything interactive is in the
            // Flutter subtree above it, and a bar's empty space must not
            // swallow a touch meant for the content behind it.
            hitTestBehavior: PlatformViewHitTestBehavior.transparent,
            properties: properties,
            bind: _bind,
            unbind: _unbind,
          ),
        ),
        child,
      ],
    );
  }
}
