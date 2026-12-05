// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef CUPERTINO_UI_ALT_H_
#define CUPERTINO_UI_ALT_H_

#include <stdint.h>

// The C ABI implemented by FFIBridge.swift and consumed by
// lib/src/native/ffi/native_bindings.dart.
//
// These are synchronous trait reads that a widget needs during build(), where
// a MethodChannel round trip cannot be awaited. Rendering does not go through
// here; platform views handle that.

#if defined(__cplusplus)
extern "C" {
#endif

// Returns the running OS version packed as
// major * 10000 + minor * 100 + patch. 17.4.1 is 170401.
int32_t cupertino_ui_alt_os_version(void);

// Returns 1 when the system is in dark mode, 0 otherwise.
int32_t cupertino_ui_alt_is_dark_mode(void);

// Returns the system accent/tint colour as a 32-bit ARGB value.
int32_t cupertino_ui_alt_accent_color(void);

// Returns the system text scale. 1.0 when the platform has no equivalent.
double cupertino_ui_alt_text_scale_factor(void);

// Accessibility traits. Each returns 1 when enabled, 0 otherwise.
int32_t cupertino_ui_alt_is_reduce_motion_enabled(void);
int32_t cupertino_ui_alt_is_reduce_transparency_enabled(void);
int32_t cupertino_ui_alt_is_increase_contrast_enabled(void);

// Returns the height in points that one of the system's standard bars gives
// itself, read from the bar rather than hardcoded, or 0 when this platform has
// no such bar. `bar` is a CupertinoSystemBar index: 0 toolbar, 1 tab bar,
// 2 navigation bar.
//
// These are not constants: UIKit took the standard toolbar from 44 points to
// 48 and the navigation bar from 44 to 54 in iOS 26.
double cupertino_ui_alt_system_bar_height(int32_t bar);

// Plays a haptic. `style` is a CupertinoHapticStyle index:
// 0 light, 1 medium, 2 heavy, 3 selection, 4 success, 5 warning, 6 error.
void cupertino_ui_alt_trigger_haptic(int32_t style);

#if defined(__cplusplus)
}  // extern "C"
#endif

#endif  // CUPERTINO_UI_ALT_H_
