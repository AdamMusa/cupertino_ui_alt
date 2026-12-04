## 0.1.0

Native theme/trait bridge over FFI (`cupertino_ui_alt_is_dark_mode`,
`cupertino_ui_alt_system_tint_color`, `cupertino_ui_alt_text_scale_factor`,
`cupertino_ui_alt_trigger_haptic`), on iOS (UIKit) and macOS (AppKit).

Native-rendered (Platform View) widgets:
- `ElevatedButton`, `TextButton`, `OutlinedButton`, `IconButton`
- `Switch`, `Checkbox`, `Radio`, `Slider`, `TextField`
- `CircularProgressIndicator`, `LinearProgressIndicator`

Composited (Dart-painted, native-themed) widgets:
- `Scaffold` (+ `drawer`/`Scaffold.of`), `AppBar`, `Card`, `ListTile`,
  `Divider`, `Drawer`
- `AlertDialog` + `showDialog`, `showModalBottomSheet`, `SnackBar` +
  `showCupertinoUiAltSnackBar`
- `BottomNavigationBar`, `TabBar` (selectedIndex/onTap, not TabController)
- `DataTable`, `Chip`

See README "Known limitations" for documented API deviations (`TabBar`,
`SnackBar`, tristate `Checkbox`, `ButtonStyle`) and "Unverified -- needs a
Mac" for what hasn't been compiled.
