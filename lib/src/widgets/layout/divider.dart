import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';

/// Material-API-compatible divider, drawn with a native-brightness-aware
/// separator color instead of a platform view -- there's no single native
/// "divider" control to embed.
class Divider extends StatelessWidget {
  const Divider({super.key, this.height = 1.0, this.color, this.indent = 0.0});

  final double height;
  final Color? color;
  final double indent;

  @override
  Widget build(BuildContext context) {
    final brightness = CupertinoUiAltTheme.of(context).brightness;
    final resolvedColor = color ??
        (brightness == Brightness.dark
            ? const Color(0x33FFFFFF)
            : const Color(0x33000000));
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: Container(height: height, color: resolvedColor),
    );
  }
}
