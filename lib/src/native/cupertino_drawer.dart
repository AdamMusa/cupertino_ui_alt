// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../page_scaffold.dart';
/// @docImport '../nav_bar.dart';
/// @docImport '../tab_scaffold.dart';
/// @docImport '../list_section.dart';
library;

import 'package:flutter/widgets.dart';

import '../colors.dart';
import '../localizations.dart';
import '../theme.dart';
import 'backends/native_material.dart';
import 'native_backend.dart';
import 'native_control.dart';

/// How wide a drawer is by default. `UISplitViewController`'s own default
/// sidebar width.
const double _kDrawerWidth = 320.0;

/// The narrowest window that shows the drawer beside the content rather than
/// over it. `UISplitViewController` changes behaviour at the same point.
const double _kExpandedBreakpoint = 768.0;

/// How long the drawer takes to slide in or out.
const Duration _kDrawerTransitionDuration = Duration(milliseconds: 246);

/// How far from the leading edge a drag may start and still open the drawer.
const double _kEdgeDragWidth = 20.0;

/// The opacity of the scrim over the content while the drawer is open.
const double _kScrimOpacity = 0.3;

/// How the drawer and the content share the screen.
enum CupertinoDrawerDisplayMode {
  /// The drawer slides in over the content, behind a scrim.
  overlay,

  /// The drawer sits beside the content, which narrows to make room. This is
  /// how a sidebar behaves on a Mac and on a wide iPad.
  sideBySide,

  /// [sideBySide] on a window at least 768 points wide, [overlay] below that.
  ///
  /// This is the default, and it is what `UISplitViewController` does.
  automatic,
}

/// A sidebar, made of the real system sidebar material.
///
/// `package:cupertino_ui` has no drawer, because iOS has no drawer: the
/// platform expresses the same idea as the sidebar column of a
/// `UISplitViewController`, which is what this is. The panel's background is a
/// real `NSVisualEffectView` / `UIVisualEffectView` in the sidebar material, so
/// it blurs and tints the way every other sidebar on the system does.
///
/// Put one in a [CupertinoDrawerScaffold], which owns opening and closing it:
///
/// ```dart
/// CupertinoDrawerScaffold(
///   drawer: CupertinoDrawer(
///     child: CupertinoListSection.insetGrouped(children: <Widget>[...]),
///   ),
///   body: CupertinoPageScaffold(
///     navigationBar: CupertinoNavigationBar(
///       leading: CupertinoButton(
///         padding: EdgeInsets.zero,
///         onPressed: () => CupertinoDrawerScaffold.of(context).openDrawer(),
///         child: const CupertinoIcon(CupertinoIcons.sidebar_left),
///       ),
///     ),
///     child: content,
///   ),
/// )
/// ```
///
/// See also:
///
///  * [CupertinoDrawerScaffold], which positions and animates this.
class CupertinoDrawer extends StatelessWidget {
  /// Creates a sidebar panel.
  const CupertinoDrawer({
    super.key,
    required this.child,
    this.width = _kDrawerWidth,
    this.backgroundColor,
    this.border,
  });

  /// The drawer's contents.
  final Widget child;

  /// How wide the drawer is.
  final double width;

  /// A colour painted over the sidebar material.
  ///
  /// Null leaves the material untinted, which is what a system sidebar looks
  /// like. Where the material is unavailable — on Android, the web, or under
  /// `flutter test` — this falls back to the theme's
  /// [CupertinoThemeData.barBackgroundColor] so the panel is still legible.
  final Color? backgroundColor;

  /// A border drawn around the drawer. Defaults to a hairline on the trailing
  /// edge, which is the separator a sidebar has.
  ///
  /// A [Border] rather than a [BorderDirectional] because [DecoratedBox] takes
  /// the former; the default is resolved against the text direction here.
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final bool native = CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.barMaterial,
    );
    final BoxBorder effectiveBorder =
        border ??
        BorderDirectional(
          end: BorderSide(
            color: CupertinoDynamicColor.resolve(CupertinoColors.separator, context),
            // 0.0 means one physical pixel, as it does for a Cupertino bar.
            width: 0.0,
          ),
        );
    final Color? resolvedBackground = backgroundColor == null
        ? null
        : CupertinoDynamicColor.resolve(backgroundColor!, context);

    Widget panel = DecoratedBox(
      decoration: BoxDecoration(
        border: effectiveBorder,
        // With the native material behind, the panel paints only what the
        // caller asked for. Without it, the material has to be stood in for or
        // the content would sit on whatever is behind the drawer.
        color: resolvedBackground ??
            (native
                ? null
                : CupertinoDynamicColor.resolve(
                    CupertinoTheme.of(context).barBackgroundColor,
                    context,
                  )),
      ),
      child: child,
    );

    if (native) {
      panel = NativeCupertinoBarMaterial(
        material: CupertinoNativeMaterial.sidebar,
        child: panel,
      );
    }

    return SizedBox(width: width, child: panel);
  }
}

/// Lays out a [CupertinoDrawer] beside or over a body, and owns opening and
/// closing it.
///
/// Wrap it around whatever the drawer should cover — usually a
/// [CupertinoPageScaffold] or a [CupertinoTabScaffold]. Descendants reach it
/// with [CupertinoDrawerScaffold.of].
class CupertinoDrawerScaffold extends StatefulWidget {
  /// Creates a scaffold with a drawer.
  const CupertinoDrawerScaffold({
    super.key,
    required this.body,
    this.drawer,
    this.displayMode = CupertinoDrawerDisplayMode.automatic,
    this.drawerEnableOpenDragGesture = true,
    this.onDrawerChanged,
    this.scrimColor,
  });

  /// The content the drawer sits beside or over.
  final Widget body;

  /// The drawer. Null means there is nothing to open.
  final CupertinoDrawer? drawer;

  /// How the drawer and [body] share the screen.
  final CupertinoDrawerDisplayMode displayMode;

  /// Whether dragging from the leading edge opens the drawer.
  ///
  /// Only applies in [CupertinoDrawerDisplayMode.overlay]; a side-by-side
  /// drawer is always open.
  final bool drawerEnableOpenDragGesture;

  /// Called with true when the drawer opens and false when it closes.
  final ValueChanged<bool>? onDrawerChanged;

  /// The colour of the scrim over [body] while an overlay drawer is open.
  final Color? scrimColor;

  /// The closest [CupertinoDrawerScaffold] above [context].
  ///
  /// Throws if there is none; use [maybeOf] where that is a possibility.
  static CupertinoDrawerScaffoldState of(BuildContext context) {
    final CupertinoDrawerScaffoldState? state = maybeOf(context);
    assert(() {
      if (state == null) {
        throw FlutterError.fromParts(<DiagnosticsNode>[
          ErrorSummary(
            'CupertinoDrawerScaffold.of() was called with a context that does '
            'not contain a CupertinoDrawerScaffold.',
          ),
          ErrorHint(
            'Wrap the widget that opens the drawer in the '
            'CupertinoDrawerScaffold, or use '
            'CupertinoDrawerScaffold.maybeOf() where there may not be one.',
          ),
          context.describeElement('The context used was'),
        ]);
      }
      return true;
    }());
    return state!;
  }

  /// The closest [CupertinoDrawerScaffold] above [context], or null.
  static CupertinoDrawerScaffoldState? maybeOf(BuildContext context) {
    return context.findAncestorStateOfType<CupertinoDrawerScaffoldState>();
  }

  @override
  State<CupertinoDrawerScaffold> createState() => CupertinoDrawerScaffoldState();
}

/// The state of a [CupertinoDrawerScaffold], which opens and closes the drawer.
class CupertinoDrawerScaffoldState extends State<CupertinoDrawerScaffold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    duration: _kDrawerTransitionDuration,
    vsync: this,
  )..addStatusListener(_handleStatusChanged);

  final FocusScopeNode _drawerFocus = FocusScopeNode(debugLabel: 'CupertinoDrawer');

  /// Whether the drawer is open, or opening.
  bool get isDrawerOpen => _controller.value > 0.5;

  void _handleStatusChanged(AnimationStatus status) {
    switch (status) {
      case AnimationStatus.completed:
        widget.onDrawerChanged?.call(true);
      case AnimationStatus.dismissed:
        widget.onDrawerChanged?.call(false);
      case AnimationStatus.forward:
      case AnimationStatus.reverse:
        break;
    }
  }

  /// Slides the drawer in. Does nothing when there is no drawer, or when it is
  /// already beside the content.
  void openDrawer() {
    if (widget.drawer == null) {
      return;
    }
    _controller.fling();
  }

  /// Slides the drawer out.
  void closeDrawer() {
    if (widget.drawer == null) {
      return;
    }
    _controller.fling(velocity: -1.0);
  }

  /// Opens the drawer if it is closed and closes it if it is open.
  void toggleDrawer() => isDrawerOpen ? closeDrawer() : openDrawer();

  @override
  void dispose() {
    _controller.dispose();
    _drawerFocus.dispose();
    super.dispose();
  }

  // MARK: - Dragging

  /// How far a drag has to carry, as a fraction of the drawer's width, for the
  /// drawer to settle open when the finger lifts.
  static const double _kSettleThreshold = 0.5;

  /// Above this speed the fling decides the outcome rather than the distance,
  /// which is how a flick opens the drawer from a short drag.
  static const double _kMinFlingVelocity = 365.0;

  double _dragWidth = _kDrawerWidth;

  void _handleDragUpdate(DragUpdateDetails details, TextDirection direction) {
    final double delta = details.primaryDelta ?? 0.0;
    final double sign = direction == TextDirection.ltr ? 1.0 : -1.0;
    _controller.value += (delta * sign) / _dragWidth;
  }

  void _handleDragEnd(DragEndDetails details, TextDirection direction) {
    if (_controller.isAnimating) {
      return;
    }
    final double sign = direction == TextDirection.ltr ? 1.0 : -1.0;
    final double velocity = details.velocity.pixelsPerSecond.dx * sign;
    if (velocity.abs() >= _kMinFlingVelocity) {
      _controller.fling(velocity: velocity / _dragWidth);
    } else if (_controller.value < _kSettleThreshold) {
      closeDrawer();
    } else {
      openDrawer();
    }
  }

  // MARK: - Building

  bool _isSideBySide(BoxConstraints constraints) {
    return switch (widget.displayMode) {
      CupertinoDrawerDisplayMode.sideBySide => true,
      CupertinoDrawerDisplayMode.overlay => false,
      CupertinoDrawerDisplayMode.automatic =>
        constraints.hasBoundedWidth && constraints.maxWidth >= _kExpandedBreakpoint,
    };
  }

  @override
  Widget build(BuildContext context) {
    final CupertinoDrawer? drawer = widget.drawer;
    if (drawer == null) {
      return widget.body;
    }
    _dragWidth = drawer.width;
    final TextDirection direction = Directionality.of(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (_isSideBySide(constraints)) {
          // Beside the content the drawer is not a transient thing to be
          // opened, so the animation is held open and the drag is off.
          _controller.value = 1.0;
          return Row(
            children: <Widget>[drawer, Expanded(child: widget.body)],
          );
        }
        return Stack(
          children: <Widget>[
            widget.body,
            if (widget.drawerEnableOpenDragGesture && !isDrawerOpen)
              PositionedDirectional(
                top: 0.0,
                bottom: 0.0,
                start: 0.0,
                width: _kEdgeDragWidth,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  excludeFromSemantics: true,
                  onHorizontalDragUpdate: (DragUpdateDetails d) =>
                      _handleDragUpdate(d, direction),
                  onHorizontalDragEnd: (DragEndDetails d) => _handleDragEnd(d, direction),
                ),
              ),
            AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, Widget? child) {
                if (_controller.isDismissed) {
                  return const SizedBox.shrink();
                }
                return Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: GestureDetector(
                        onTap: closeDrawer,
                        child: Semantics(
                          label: CupertinoLocalizations.of(context).modalBarrierDismissLabel,
                          button: true,
                          child: ColoredBox(
                            color: (widget.scrimColor ?? const Color(0xFF000000)).withValues(
                              alpha: _kScrimOpacity * _controller.value,
                            ),
                          ),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 0.0,
                      bottom: 0.0,
                      start: (_controller.value - 1.0) * drawer.width,
                      child: GestureDetector(
                        excludeFromSemantics: true,
                        onHorizontalDragUpdate: (DragUpdateDetails d) =>
                            _handleDragUpdate(d, direction),
                        onHorizontalDragEnd: (DragEndDetails d) => _handleDragEnd(d, direction),
                        child: FocusScope(
                          node: _drawerFocus,
                          child: Semantics(explicitChildNodes: true, child: drawer),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}
