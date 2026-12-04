import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

/// Material-API-compatible scaffold: appBar/body/bottomNavigationBar
/// slots, plus a sliding [drawer], laid out the way Material's Scaffold
/// commonly is. Open/close the drawer via `Scaffold.of(context)`, same
/// pattern as Material's `ScaffoldState`.
class Scaffold extends StatefulWidget {
  const Scaffold({
    super.key,
    this.appBar,
    this.body,
    this.bottomNavigationBar,
    this.backgroundColor,
    this.floatingActionButton,
    this.drawer,
  });

  final PreferredSizeWidget? appBar;
  final Widget? body;
  final Widget? bottomNavigationBar;
  final Color? backgroundColor;
  final Widget? floatingActionButton;
  final Widget? drawer;

  static ScaffoldState of(BuildContext context) {
    final state = context.findAncestorStateOfType<ScaffoldState>();
    assert(state != null, 'No Scaffold found in context');
    return state!;
  }

  @override
  State<Scaffold> createState() => ScaffoldState();
}

class ScaffoldState extends State<Scaffold> {
  bool _drawerOpen = false;

  void openDrawer() => setState(() => _drawerOpen = true);
  void closeDrawer() => setState(() => _drawerOpen = false);

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return Container(
      color: widget.backgroundColor ?? theme.colorScheme.background,
      child: Stack(
        children: [
          Column(
            children: [
              if (widget.appBar != null) widget.appBar!,
              Expanded(
                child: Stack(
                  children: [
                    if (widget.body != null) Positioned.fill(child: widget.body!),
                    if (widget.floatingActionButton != null)
                      Positioned(right: 16, bottom: 16, child: widget.floatingActionButton!),
                  ],
                ),
              ),
              if (widget.bottomNavigationBar != null) widget.bottomNavigationBar!,
            ],
          ),
          if (widget.drawer != null && _drawerOpen)
            GestureDetector(
              onTap: closeDrawer,
              child: Container(color: const Color(0x66000000)),
            ),
          if (widget.drawer != null)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              left: _drawerOpen ? 0 : -304,
              top: 0,
              bottom: 0,
              child: widget.drawer!,
            ),
        ],
      ),
    );
  }
}
