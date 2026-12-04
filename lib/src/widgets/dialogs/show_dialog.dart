import 'package:flutter/widgets.dart';

/// Material-API-compatible `showDialog`, built directly on [PopupRoute].
/// Flutter's own `showDialog` lives in package:flutter/material.dart,
/// which this package deliberately never imports -- it would collide with
/// this package's own Material-named classes (ElevatedButton, Scaffold,
/// etc.) if both were in scope at once.
Future<T?> showDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return Navigator.of(context).push<T>(
    _DialogRoute<T>(builder: builder, barrierDismissible: barrierDismissible),
  );
}

class _DialogRoute<T> extends PopupRoute<T> {
  _DialogRoute({required this.builder, required bool barrierDismissible})
      : _barrierDismissible = barrierDismissible;

  final WidgetBuilder builder;
  final bool _barrierDismissible;

  @override
  bool get barrierDismissible => _barrierDismissible;

  @override
  Color? get barrierColor => const Color(0x8A000000);

  @override
  String? get barrierLabel => 'Dismiss';

  @override
  Duration get transitionDuration => const Duration(milliseconds: 180);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return Builder(builder: builder);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(opacity: animation, child: child);
  }
}
