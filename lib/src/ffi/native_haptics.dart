import 'native_library.dart' show cupertinoUiAltBindings;

/// Native haptic feedback via direct FFI (no MethodChannel hop). This is an
/// addition on top of Material's API surface, not a mirrored member.
enum CupertinoUiAltHapticStyle { light, medium, heavy, selection }

void triggerCupertinoUiAltHaptic(CupertinoUiAltHapticStyle style) {
  cupertinoUiAltBindings.triggerHaptic(style.index);
}
