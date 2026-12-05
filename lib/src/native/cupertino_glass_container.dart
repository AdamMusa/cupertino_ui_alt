// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'backends/native_material.dart';
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../colors.dart';
import 'backends/native_glass_container.dart';
import 'native_backend.dart';
import 'native_control.dart';

/// Which of the two glass materials a [CupertinoGlassContainer]'s panels are
/// made of.
///
/// `UIGlassEffect.Style` and `NSGlassEffectView.Style`, which name the same
/// two cases on both platforms.
enum CupertinoGlassStyle {
  /// Standard glass: the material the system's own floating controls are made
  /// of.
  regular,

  /// Glass that carries no colour of its own.
  ///
  /// For a cluster whose Flutter content paints its own translucent fill, so
  /// the colour comes from the widget and the lensing from the system.
  clear,
}

/// The corner radius a glass panel has when no other is asked for.
///
/// 8.0, which is `NSGlassEffectView.cornerRadius`'s own default — measured
/// from a freshly constructed one on macOS 27.0.1, where it is documented
/// nowhere.
const double kCupertinoGlassPanelCornerRadius = 8.0;

/// Groups several widgets onto one sheet of system glass, so that panels close
/// to each other merge and flow into one shape.
///
/// This is `UIGlassContainerEffect` on iOS 26 and later and
/// `NSGlassEffectContainerView` on macOS 26 and later: the class the system
/// uses for its own clusters of floating controls, where dragging two of them
/// together makes the glass between them bridge rather than overlap.
///
/// ```dart
/// CupertinoGlassContainer(
///   spacing: 24.0,
///   panelPadding: const EdgeInsets.all(10.0),
///   cornerRadius: 22.0,
///   children: <Widget>[
///     CupertinoButton(onPressed: _back, child: const Icon(CupertinoIcons.back)),
///     CupertinoButton(onPressed: _next, child: const Icon(CupertinoIcons.forward)),
///   ],
/// )
/// ```
///
/// ## The whole cluster is one platform view, and why it has to be
///
/// The system merges only glass views that share a native view tree. Each
/// platform view in a Flutter app is its own surface and cannot parent
/// another, so a container holding Flutter siblings that each carried their
/// own glass is not buildable — not slow, not awkward, not buildable.
///
/// What this widget does instead is own the container and every panel in it in
/// a single platform view, laid out *behind* [children]. That is the
/// arrangement Apple describes: the UIKit header says a container "will render
/// all glass elements in one combined view, behind the visual effect view's
/// `contentView`", and the AppKit one says it "elevates the z-order of
/// descendants of `contentView` to position them above the `contentView`". It
/// is also the arrangement [NativeCupertinoBarMaterial] and [CupertinoBox]
/// already use here.
///
/// The consequence to know about is that the panels are placed from measured
/// Flutter rects, so a cluster that has never been laid out has no panels yet:
/// the glass appears on the frame after the first, and after a resize the
/// panels follow one frame behind. A backdrop is the one thing in this package
/// where that is affordable, which is why this is the only widget here that
/// works that way.
///
/// ## [spacing] zero is not "off"
///
/// [spacing] is the distance at which neighbouring panels begin to merge, and
/// its default of zero is the system's own. AppKit documents zero as still
/// batching the panels into a single render pass — the container's other
/// purpose — while declining to distort panels that merely happen to sit close
/// together. So a container at `spacing: 0` is worth having for the batching
/// alone, and raising it is what asks for the visual merge.
///
/// ## One style for the whole cluster
///
/// [style], [tintColor] and [cornerRadius] apply to every panel rather than
/// being per-panel, because the system merges only panels that are
/// "sufficiently similar" in AppKit's words. A per-panel style would make
/// merging depend on whether two neighbours happened to match, which is not a
/// thing an API should ask a caller to reason about.
///
/// ## Where there is no glass
///
/// Below iOS 26 and macOS 26, on every other platform, and wherever
/// [CupertinoNativeRendering] has turned this control off, each child keeps a
/// panel — a painted rounded [CupertinoColors.tertiarySystemFill] of the same
/// size and radius — and loses only the grouping. Layout is identical on both
/// paths, so moving between them moves nothing on screen but the material.
class CupertinoGlassContainer extends StatefulWidget {
  /// Creates a glass cluster holding [children].
  const CupertinoGlassContainer({
    super.key,
    required this.children,
    this.direction = Axis.horizontal,
    this.spacing = 0.0,
    this.childSpacing = 0.0,
    this.cornerRadius = kCupertinoGlassPanelCornerRadius,
    this.panelPadding = EdgeInsets.zero,
    this.style = CupertinoGlassStyle.regular,
    this.tintColor,
    this.mainAxisSize = MainAxisSize.min,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  })  : assert(spacing >= 0.0, 'spacing is a distance'),
        assert(childSpacing >= 0.0, 'childSpacing is a distance'),
        assert(cornerRadius >= 0.0, 'cornerRadius is a distance');

  /// The widgets to put on glass, one panel each.
  final List<Widget> children;

  /// Whether the panels run across or down.
  final Axis direction;

  /// The distance at which two neighbouring panels begin to merge.
  ///
  /// Zero, the default and the system's own, merges nothing; see the class
  /// documentation for why that is still worth having. Note that this is a
  /// *threshold*, not a gap: the gap between panels is [childSpacing].
  final double spacing;

  /// The gap left between panels in the layout.
  ///
  /// For a merge to be visible this has to be smaller than [spacing].
  final double childSpacing;

  /// The corner radius of every panel.
  final double cornerRadius;

  /// How far each panel extends around its child.
  ///
  /// Zero by default, which makes each panel exactly its child's box. There is
  /// no system metric for this — it is a Flutter layout question, not an
  /// AppKit one — so nothing here invents a number for it.
  final EdgeInsetsGeometry panelPadding;

  /// Which of the two glass materials the panels are made of.
  final CupertinoGlassStyle style;

  /// A colour to tint the glass toward.
  ///
  /// Leave null for the system's own glass. A cluster whose children paint
  /// their own translucent colour wants [CupertinoGlassStyle.clear] and no
  /// tint, or it ends up coloured twice.
  final Color? tintColor;

  /// Whether the cluster takes only the space its panels need, or all of it.
  final MainAxisSize mainAxisSize;

  /// How panels of different sizes line up across the cluster.
  final CrossAxisAlignment crossAxisAlignment;

  @override
  State<CupertinoGlassContainer> createState() => _CupertinoGlassContainerState();
}

class _CupertinoGlassContainerState extends State<CupertinoGlassContainer> {
  /// The stack, so that panel rects can be measured against the same box the
  /// platform view fills. Taken against the stack rather than the flex because
  /// a flex smaller than the stack is aligned inside it, and under RTL that
  /// alignment is not the origin.
  final GlobalKey _stackKey = GlobalKey();

  /// The flex, whose children are the panels.
  final GlobalKey _flexKey = GlobalKey();

  List<Rect> _rects = const <Rect>[];
  bool _measureScheduled = false;

  @override
  void initState() {
    super.initState();
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(CupertinoGlassContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleMeasure();
  }

  /// Measures after this frame, at most once per frame.
  ///
  /// It has to be after: the rects being pushed are the ones Flutter's layout
  /// produced, and during a build there is no layout for this subtree yet.
  void _scheduleMeasure() {
    if (_measureScheduled) {
      return;
    }
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      _measureScheduled = false;
      _measure();
    });
  }

  void _measure() {
    if (!mounted) {
      return;
    }
    final RenderObject? stack = _stackKey.currentContext?.findRenderObject();
    final RenderObject? flex = _flexKey.currentContext?.findRenderObject();
    if (stack is! RenderBox || flex is! RenderFlex || !stack.hasSize) {
      return;
    }
    final List<Rect> rects = <Rect>[
      for (final RenderBox child in flex.getChildrenAsList())
        if (child.hasSize) child.localToGlobal(Offset.zero, ancestor: stack) & child.size,
    ];
    if (!_sameRects(rects, _rects)) {
      setState(() {
        _rects = rects;
      });
    }
  }

  /// Whether two measurements are the same cluster in the same place.
  ///
  /// Compared by value rather than by identity because a rebuild that changed
  /// nothing must not push a message: every push crosses to the platform
  /// thread and reassigns every panel's frame.
  static bool _sameRects(List<Rect> a, List<Rect> b) {
    if (a.length != b.length) {
      return false;
    }
    for (int i = 0; i < a.length; i += 1) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }

  /// The children, each padded out to its panel's size.
  ///
  /// [decorate] is the painted panel for the fallback path, and null on the
  /// native path where the panel is real glass behind the whole flex. Both
  /// paths wrap the child identically otherwise, so the layout does not depend
  /// on which one is taken.
  Widget _flex({required bool decorate}) {
    return Flex(
      key: _flexKey,
      direction: widget.direction,
      mainAxisSize: widget.mainAxisSize,
      crossAxisAlignment: widget.crossAxisAlignment,
      spacing: widget.childSpacing,
      children: <Widget>[
        for (final Widget child in widget.children)
          if (decorate)
            DecoratedBox(
              decoration: BoxDecoration(
                color: CupertinoColors.tertiarySystemFill,
                borderRadius: BorderRadius.circular(widget.cornerRadius),
              ),
              child: Padding(padding: widget.panelPadding, child: child),
            )
          else
            Padding(padding: widget.panelPadding, child: child),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool native = CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.glassContainer,
    );

    if (!native) {
      // No stack and no measurement: a painted panel is drawn by the child's
      // own decoration, so there is nothing to place by rect.
      return _flex(decorate: true);
    }

    // The listener is the ancestor and the notifier the descendant, in that
    // order: a notification travels up the tree, so a listener below the
    // notifier would never hear it.
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (SizeChangedLayoutNotification notification) {
        // The cluster resized without anything rebuilding, which a post-frame
        // measurement would otherwise never hear about.
        _scheduleMeasure();
        return false;
      },
      child: SizeChangedLayoutNotifier(
        child: Stack(
          key: _stackKey,
          fit: StackFit.passthrough,
          children: <Widget>[
            Positioned.fill(
              child: NativeCupertinoGlassContainer(
                rects: _rects,
                spacing: widget.spacing,
                cornerRadius: widget.cornerRadius,
                style: widget.style,
                tintColor: widget.tintColor,
              ),
            ),
            _flex(decorate: false),
          ],
        ),
      ),
    );
  }
}
