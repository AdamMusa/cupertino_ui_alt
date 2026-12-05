// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart';

/// Gives a platform view the size the Flutter-painted widget would have had.
///
/// A platform view has no intrinsic size: it takes whatever box its parent
/// offers. Most system controls do have one, and several Cupertino widgets
/// compute theirs from their content — a segmented control measures every
/// segment and lays all of them out to the widest, a button measures its
/// label and its padding. Hard-coding those metrics again on the native side
/// would be a second implementation of the same arithmetic, free to drift.
///
/// So the real subtree is kept, laid out, and not painted. [sizedBy] is the
/// tree upstream would have built: it goes through layout exactly as it does
/// upstream, which fixes the size of this widget, and then
/// [RenderOpacity] skips painting it entirely at zero alpha — no raster work,
/// no composited layer. [child] is positioned over that box and is what the
/// user sees.
///
/// This is why swapping a Flutter-painted widget for a native one never moves
/// anything else on screen: the size still comes from the widgets upstream
/// uses, including their padding, their text styles and the ambient text
/// scaler.
class NativeMeasuredView extends StatelessWidget {
  /// Wraps [child] in the box [sizedBy] lays out to.
  const NativeMeasuredView({super.key, required this.sizedBy, required this.child});

  /// The Flutter-painted subtree whose layout decides this widget's size.
  ///
  /// Laid out, never painted, and never hit-tested.
  final Widget sizedBy;

  /// The platform view to show in that box.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        Opacity(opacity: 0.0, child: IgnorePointer(child: sizedBy)),
        Positioned.fill(child: child),
      ],
    );
  }
}
