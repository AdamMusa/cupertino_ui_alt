// Hand-maintained to match ios/Classes/include/cupertino_ui_alt/cupertino_ui_alt.h.
// Regenerate a reference copy with `dart run ffigen` (see ffigen.yaml) if the
// header changes, and reconcile naming here rather than overwriting by hand.
import 'dart:ffi';

typedef IsDarkModeNative = Int32 Function();
typedef IsDarkModeDart = int Function();

typedef SystemTintColorNative = Uint32 Function();
typedef SystemTintColorDart = int Function();

typedef TextScaleFactorNative = Double Function();
typedef TextScaleFactorDart = double Function();

typedef TriggerHapticNative = Void Function(Int32 style);
typedef TriggerHapticDart = void Function(int style);

class CupertinoUiAltBindings {
  CupertinoUiAltBindings(DynamicLibrary lib)
      : isDarkMode = lib.lookupFunction<IsDarkModeNative, IsDarkModeDart>(
          'cupertino_ui_alt_is_dark_mode',
        ),
        systemTintColor =
            lib.lookupFunction<SystemTintColorNative, SystemTintColorDart>(
          'cupertino_ui_alt_system_tint_color',
        ),
        textScaleFactor =
            lib.lookupFunction<TextScaleFactorNative, TextScaleFactorDart>(
          'cupertino_ui_alt_text_scale_factor',
        ),
        triggerHaptic =
            lib.lookupFunction<TriggerHapticNative, TriggerHapticDart>(
          'cupertino_ui_alt_trigger_haptic',
        );

  final IsDarkModeDart isDarkMode;
  final SystemTintColorDart systemTintColor;
  final TextScaleFactorDart textScaleFactor;
  final TriggerHapticDart triggerHaptic;
}
