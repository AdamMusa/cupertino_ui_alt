# cupertino_ui_alt

A drop-in replacement for `package:flutter/material.dart`: same widget class
names and constructor parameters, but rendered by real native UIKit (iOS)
and AppKit (macOS) controls instead of Flutter's own Skia/Impeller-painted
Material widgets.

Flutter's own `package:flutter/cupertino.dart` is **pure Dart** — it paints
iOS-style visuals itself and never touches Swift or native code. This
package is different: it embeds real `UIButton`/`NSButton`/etc. via
[Platform Views](https://docs.flutter.dev/platform-integration/platform-views),
with a small `dart:ffi` bridge alongside for fast synchronous native queries
(dark mode, system tint color, text scale, haptics) that don't need a full
`MethodChannel` round trip.

## Why the widget names collide with Material

That's intentional — swap a Material app to native Cupertino rendering by
changing one import, with no widget-code rewrites:

```dart
// import 'package:flutter/material.dart';
import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
```

Don't import both unaliased in the same file — the class names clash by
design. Alias one if you need both:
`import 'package:flutter/material.dart' as material;`

## What's implemented

**Native-rendered (Platform View)** — real UIKit/AppKit controls:
`ElevatedButton`, `TextButton`, `OutlinedButton`, `IconButton`,
`FloatingActionButton`, `Switch`, `Checkbox`, `Radio`, `Slider`,
`TextField`, `CircularProgressIndicator`, `LinearProgressIndicator`,
`showDatePicker`/`showTimePicker` (native `UIDatePicker`/`NSDatePicker`).

**Composited** — Dart layout primitives styled from native-sourced theme
tokens (no single native control to embed for these): `Scaffold` (with
`drawer` + `Scaffold.of`), `AppBar`, `Card`, `ListTile`, `Divider`,
`Drawer`, `SwitchListTile`, `CheckboxListTile`, `RadioListTile`,
`AlertDialog` + `showDialog`, `showModalBottomSheet`, `SnackBar` +
`showCupertinoUiAltSnackBar`, `Tooltip`, `BottomNavigationBar`, `TabBar`,
`ToggleButtons`, `DataTable`, `Chip`.

**Theming**: `CupertinoUiAltTheme` / `CupertinoUiAltThemeData` — native
dark-mode, tint color, and Dynamic Type bridge, same consumption pattern
as `Theme.of(context)`.

**Bonus (not a Material member)**: `triggerCupertinoUiAltHaptic` — native
haptics via FFI, no channel hop.

Not yet covered: `Stepper`, `ExpansionPanel`/`ExpansionTile`,
`NavigationRail`, `Autocomplete`, `SegmentedButton` (native-rendered),
`SearchBar`, `PopupMenuButton`/`DropdownMenu`, `Badge`, `RefreshIndicator`,
`Form`/`FormField`/`TextFormField`, `ButtonBar`/`OverflowBar`.

## Known API deviations — read before relying on exact Material parity

- **`ButtonStyle`** is accepted for call-site compatibility but **not
  applied** — button visuals are fixed per-variant native styling.
- **Button labels** are extracted only when `child` is a `Text` — a custom
  `Row` of icon + label (which Material's button constructors also
  accept) won't render a label yet.
- **`Checkbox` tristate** (`value == null` / indeterminate) is not
  supported — treated as unchecked.
- **`TabBar`** takes `selectedIndex`/`onTap` instead of a `TabController`
  (Material's own `TabController` lives in `material.dart`, which this
  package deliberately never imports to avoid name collisions).
- **`SnackBar`** has no `ScaffoldMessenger.of(context).showSnackBar(...)`
  — use `showCupertinoUiAltSnackBar(context, SnackBar(...))` instead.
- **`InputDecoration`** only applies `hintText` (as the native
  placeholder); other fields are accepted but unused.
- **`obscureText`** on `TextField` works on iOS; the macOS backend
  accepts it but doesn't yet swap in `NSSecureTextField`.
- **Native-sourced text scale** only affects iOS (`UIFont.preferredFont`);
  macOS has no Dynamic Type equivalent, so it's fixed at `1.0` there.
- **`showDatePicker`/`showTimePicker`** render a native date-wheel
  (`UIDatePicker`/`NSDatePicker`) in a bottom sheet, not Material's
  calendar-grid dialog — a deliberate visual choice to lean on each
  platform's own picker idiom rather than reimplement a calendar grid.
- **`ToggleButtons`** and `TabBar`'s underline indicator are
  Dart-composited, not backed by `UISegmentedControl`/`NSSegmentedControl`
  — multi-select toggle groups don't map onto a native segmented control
  cleanly, so this was left as a styled Dart row for now.

## Unverified — needs a Mac

This was authored on Linux with no Flutter SDK or Xcode available, so the
Swift code and plugin wiring have **not been compiled or run**. Before
relying on this:

1. `cd example && flutter create --platforms=ios,macos .` to generate the
   example app's native runner projects (not included here).
2. `flutter pub get`, then `cd ios && pod install` (or `cd macos && pod
   install`).
3. `flutter run -d <ios-simulator-or-device>` and `flutter run -d macos`.
4. Specifically check:
   - The FFI symbol-visibility setup in both podspecs
     (`DEAD_CODE_STRIPPING = NO`, `STRIP_STYLE = non-global`) — needed for
     `DynamicLibrary.process()` to find the `@_cdecl` exports on iOS, where
     Cocoapods links this plugin's Swift statically into the app binary.
   - The macOS `FlutterPluginRegistrar`/`FlutterPlatformViewFactory` method
     signatures in `macos/Classes/` against your installed `FlutterMacOS`
     pod version — hand-written from memory, not checked against a
     compiler.
   - That your Flutter SDK actually exports `AppKitView` (desktop platform
     views) — bump `pubspec.yaml`'s `environment.flutter` floor if your
     installed SDK requires a higher one.
   - `NSSwitch` requires macOS 10.15+; the podspec's platform floor was
     bumped accordingly — if your deployment target is lower, `Switch`
     will need a different macOS backend (e.g. an `NSButton` toggle).
5. `flutter test` to run `test/cupertino_ui_alt_test.dart` (Dart-only API
   shape checks; needs `flutter_test`, so it wasn't runnable here).

## Architecture notes

- Each native-rendered widget is backed by one `FlutterPlatformView`
  (`UiKitView`/`AppKitView`) plus a per-instance `MethodChannel` named
  `"<viewType>/<viewId>"` for pushing property updates down
  (`setProperties`) and receiving events back up (`onChanged`/`onPressed`
  /etc.).
- The FFI bridge (`lib/src/ffi/`) is separate from Platform Views — it's
  for fast synchronous native queries only (theme/trait values, haptics),
  not for widget rendering itself; see `ios/Classes/FFIBridge.swift` and
  `macos/Classes/FFIBridge.swift` for the `@_cdecl` exports and
  `ios/Classes/include/cupertino_ui_alt/cupertino_ui_alt.h` for the C ABI
  they implement.
