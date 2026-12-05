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

// Returns the height in points that a real UITabBar occupies when the bar sits
// in a bottom safe-area inset of `bottom_inset`, or 0 when this platform has no
// tab bar or no window to measure in.
//
// Separate from cupertino_ui_alt_system_bar_height because a detached bar
// cannot answer this. Whether a UITabBarController adds the inset to the bar
// depends on the iOS version and the device idiom, and `additionalSafeAreaInsets`
// has no effect at all on a view outside a window -- so the bar is measured in
// the app's own key window, where UIKit applies its own rules rather than this
// package guessing them. See #82.
double cupertino_ui_alt_tab_bar_height(double bottom_inset);

// Returns one edge of the content inset an NSBox of `box_type` with
// `title_position` gives whatever it contains, in points, or 0 where there is
// no NSBox. `edge` is 0 left, 1 top, 2 right, 3 bottom, in Flutter's order.
//
// `box_type` is a NativeBoxType index (0 primary, 1 separator, 2 custom) and
// `title_position` an NSBox.TitlePosition index (0 noTitle through 6
// belowBottom).
//
// Asked rather than hardcoded because it is nine different answers: a primary
// box moves its top inset from 5 to 17 to make a title band, where a custom
// box is a flat 6 on every edge and makes no room for a title at all. See #91.
// Always 0 on iOS, which has no NSBox.
double cupertino_ui_alt_box_content_inset(int32_t box_type, int32_t title_position,
                                          int32_t edge);

// Plays a haptic. `style` is a CupertinoHapticStyle index:
// 0 light, 1 medium, 2 heavy, 3 selection, 4 success, 5 warning, 6 error.
void cupertino_ui_alt_trigger_haptic(int32_t style);

#if defined(__cplusplus)
}  // extern "C"
#endif

#endif  // CUPERTINO_UI_ALT_H_
