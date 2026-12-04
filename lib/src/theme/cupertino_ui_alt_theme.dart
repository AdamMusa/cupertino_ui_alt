import 'package:flutter/widgets.dart';

import 'cupertino_ui_alt_theme_data.dart';

/// Same consumption pattern as Flutter's `Theme.of(context)`.
class CupertinoUiAltTheme extends StatefulWidget {
  const CupertinoUiAltTheme({super.key, required this.child});

  final Widget child;

  static CupertinoUiAltThemeData of(BuildContext context) {
    final inherited =
        context.dependOnInheritedWidgetOfExactType<_CupertinoUiAltThemeScope>();
    assert(inherited != null, 'No CupertinoUiAltTheme found in context');
    return inherited!.data;
  }

  @override
  State<CupertinoUiAltTheme> createState() => _CupertinoUiAltThemeState();
}

class _CupertinoUiAltThemeState extends State<CupertinoUiAltTheme>
    with WidgetsBindingObserver {
  late CupertinoUiAltThemeData _data;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _data = CupertinoUiAltThemeData.resolveFromNative();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => _refresh();

  @override
  void didChangeTextScaleFactor() => _refresh();

  void _refresh() {
    setState(() => _data = CupertinoUiAltThemeData.resolveFromNative());
  }

  @override
  Widget build(BuildContext context) {
    return _CupertinoUiAltThemeScope(data: _data, child: widget.child);
  }
}

class _CupertinoUiAltThemeScope extends InheritedWidget {
  const _CupertinoUiAltThemeScope({required this.data, required super.child});

  final CupertinoUiAltThemeData data;

  @override
  bool updateShouldNotify(_CupertinoUiAltThemeScope oldWidget) =>
      data != oldWidget.data;
}
