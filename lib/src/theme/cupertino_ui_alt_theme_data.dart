import 'package:flutter/widgets.dart';

import '../ffi/native_library.dart';

/// Mirrors [ThemeData]'s shape so consuming code reads the same way, but
/// every value is sourced from the native platform at runtime over FFI.
@immutable
class CupertinoUiAltThemeData {
  const CupertinoUiAltThemeData({
    required this.brightness,
    required this.primaryColor,
    required this.colorScheme,
    required this.textTheme,
  });

  final Brightness brightness;
  final Color primaryColor;
  final CupertinoUiAltColorScheme colorScheme;
  final CupertinoUiAltTextTheme textTheme;

  factory CupertinoUiAltThemeData.resolveFromNative() {
    final bindings = cupertinoUiAltBindings;
    final isDark = bindings.isDarkMode() != 0;
    final tint = Color(bindings.systemTintColor());
    final textScale = bindings.textScaleFactor();
    final brightness = isDark ? Brightness.dark : Brightness.light;

    return CupertinoUiAltThemeData(
      brightness: brightness,
      primaryColor: tint,
      colorScheme: CupertinoUiAltColorScheme(
        primary: tint,
        surface: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF),
        background:
            isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
        brightness: brightness,
      ),
      textTheme: CupertinoUiAltTextTheme.scaled(textScale),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CupertinoUiAltThemeData &&
      other.brightness == brightness &&
      other.primaryColor == primaryColor &&
      other.colorScheme == colorScheme &&
      other.textTheme == textTheme;

  @override
  int get hashCode => Object.hash(brightness, primaryColor, colorScheme, textTheme);
}

@immutable
class CupertinoUiAltColorScheme {
  const CupertinoUiAltColorScheme({
    required this.primary,
    required this.surface,
    required this.background,
    required this.brightness,
  });

  final Color primary;
  final Color surface;
  final Color background;
  final Brightness brightness;

  @override
  bool operator ==(Object other) =>
      other is CupertinoUiAltColorScheme &&
      other.primary == primary &&
      other.surface == surface &&
      other.background == background &&
      other.brightness == brightness;

  @override
  int get hashCode => Object.hash(primary, surface, background, brightness);
}

@immutable
class CupertinoUiAltTextTheme {
  const CupertinoUiAltTextTheme({
    required this.bodyMedium,
    required this.titleLarge,
    required this.labelLarge,
  });

  factory CupertinoUiAltTextTheme.scaled(double scale) {
    return CupertinoUiAltTextTheme(
      bodyMedium: TextStyle(fontSize: 17 * scale, fontFamily: '.SF UI Text'),
      titleLarge: TextStyle(
        fontSize: 28 * scale,
        fontWeight: FontWeight.w700,
        fontFamily: '.SF UI Display',
      ),
      labelLarge: TextStyle(
        fontSize: 17 * scale,
        fontWeight: FontWeight.w600,
        fontFamily: '.SF UI Text',
      ),
    );
  }

  final TextStyle bodyMedium;
  final TextStyle titleLarge;
  final TextStyle labelLarge;

  @override
  bool operator ==(Object other) =>
      other is CupertinoUiAltTextTheme &&
      other.bodyMedium == bodyMedium &&
      other.titleLarge == titleLarge &&
      other.labelLarge == labelLarge;

  @override
  int get hashCode => Object.hash(bodyMedium, titleLarge, labelLarge);
}
