## 0.1.0

Native theme/trait bridge over FFI (`cupertino_ui_alt_is_dark_mode`,
`cupertino_ui_alt_system_tint_color`, `cupertino_ui_alt_text_scale_factor`,
`cupertino_ui_alt_trigger_haptic`), on iOS (UIKit) and macOS (AppKit).

Native-rendered (Platform View) widgets:
- `ElevatedButton`, `TextButton`, `OutlinedButton`, `IconButton`,
  `FloatingActionButton`, `SegmentedButton`
- `Switch`, `Checkbox`, `Radio`, `Slider`, `TextField`, `SearchBar`
- `CircularProgressIndicator`, `LinearProgressIndicator`
- `showDatePicker`, `showTimePicker` (native UIDatePicker/NSDatePicker)

Composited (Dart-painted, native-themed) widgets:
- `Scaffold` (+ `drawer`/`Scaffold.of`), `AppBar`, `Card`, `ListTile`,
  `Divider`, `Drawer`, `ExpansionTile`, `ExpansionPanel`/
  `ExpansionPanelList`, `Stepper`, `NavigationRail`
- `SwitchListTile`, `CheckboxListTile`, `RadioListTile`
- `AlertDialog` + `showDialog`, `showModalBottomSheet`, `SnackBar` +
  `showCupertinoUiAltSnackBar`, `Tooltip`, `RefreshIndicator`
- `BottomNavigationBar`, `TabBar` (selectedIndex/onTap, not TabController),
  `ToggleButtons`
- `DataTable`, `Chip`, `Badge`
- `ButtonBar`, `OverflowBar`
- `PopupMenuButton`, `DropdownButton`, `Autocomplete`
- `Form`, `FormField`, `TextFormField`

This now covers the full widget list originally scoped for Material
parity. See README "Known limitations" for documented API deviations and
"Unverified -- needs a Mac" for what hasn't been compiled -- nothing in
this package has touched a real build yet.
