#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// Returns 1 if the system is in dark mode, 0 otherwise.
int32_t cupertino_ui_alt_is_dark_mode(void);

// Packed ARGB (0xAARRGGBB) system tint/accent color.
uint32_t cupertino_ui_alt_system_tint_color(void);

// Dynamic Type / text scale factor, relative to the default body size.
double cupertino_ui_alt_text_scale_factor(void);

// Triggers haptic feedback. style: 0=light, 1=medium, 2=heavy, 3=selection.
void cupertino_ui_alt_trigger_haptic(int32_t style);

#ifdef __cplusplus
}
#endif
