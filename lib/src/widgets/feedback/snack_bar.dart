import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

/// Material-API-compatible snack bar content.
///
/// Parity gap: Material shows these via
/// `ScaffoldMessenger.of(context).showSnackBar(...)` -- a piece of
/// Scaffold's internal state machine this package doesn't reproduce. Use
/// [showCupertinoUiAltSnackBar] instead; it's an addition specific to this
/// package, not a Material-identical call site.
class SnackBar extends StatelessWidget {
  const SnackBar({super.key, required this.content, this.duration = const Duration(seconds: 4)});

  final Widget content;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: theme.brightness == Brightness.dark
                ? const Color(0xFF2C2C2E)
                : const Color(0xFF323232),
            borderRadius: BorderRadius.circular(10),
          ),
          child: DefaultTextStyle(
            style: theme.textTheme.bodyMedium.copyWith(color: const Color(0xFFFFFFFF)),
            child: content,
          ),
        ),
      ),
    );
  }
}

void showCupertinoUiAltSnackBar(BuildContext context, SnackBar snackBar) {
  final overlay = Overlay.of(context);
  late OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => snackBar);
  overlay.insert(entry);
  Timer(snackBar.duration, () {
    if (entry.mounted) entry.remove();
  });
}
