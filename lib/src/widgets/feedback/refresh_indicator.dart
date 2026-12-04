import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';
import '../progress/circular_progress_indicator.dart';

/// Simplified Material-API-adjacent mirror of `RefreshIndicator`: wraps a
/// scrollable [child] and shows a spinner while [onRefresh] runs, based
/// on overscroll at the top. Material's own implementation is also pure
/// Dart (there's no native pull-to-refresh to embed either) -- this is a
/// smaller version of the same idea, without the drag-distance arc
/// animation.
class RefreshIndicator extends StatefulWidget {
  const RefreshIndicator({super.key, required this.onRefresh, required this.child});

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  State<RefreshIndicator> createState() => _RefreshIndicatorState();
}

class _RefreshIndicatorState extends State<RefreshIndicator> {
  bool _refreshing = false;
  double _dragExtent = 0;

  bool _onNotification(ScrollNotification notification) {
    if (notification is OverscrollNotification &&
        notification.overscroll < 0 &&
        notification.metrics.pixels <= notification.metrics.minScrollExtent) {
      setState(() => _dragExtent = (_dragExtent - notification.overscroll).clamp(0, 80));
    }
    if (notification is ScrollEndNotification) {
      if (_dragExtent > 60 && !_refreshing) _refresh();
      setState(() => _dragExtent = 0);
    }
    return false;
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    await widget.onRefresh();
    if (mounted) setState(() => _refreshing = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return NotificationListener<ScrollNotification>(
      onNotification: _onNotification,
      child: Stack(
        children: [
          widget.child,
          if (_dragExtent > 0 || _refreshing)
            Positioned(
              top: 12,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: theme.colorScheme.surface, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: const CircularProgressIndicator(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
