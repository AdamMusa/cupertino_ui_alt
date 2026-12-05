# Upstream baseline

`lib/src/**` and `test/**` are forked from the official Flutter package
[`cupertino_ui`](https://pub.dev/packages/cupertino_ui), published by
flutter.dev under the BSD-3-Clause licence (see `LICENSE.upstream`,
`AUTHORS.upstream`).

| | |
|---|---|
| Upstream package | `cupertino_ui` |
| Upstream version | **1.1.7** |
| Forked on | 2026-12-04 |
| Upstream source | <https://github.com/flutter/packages/tree/main/packages/cupertino_ui> |
| Requires | Flutter >= 3.47.0, Dart ^3.13.0 |

## Why a fork rather than a dependency

The goal of this package is to render **real native UIKit/AppKit controls**
while keeping the Cupertino API, behaviour and Flutter integration byte-for-byte
identical to upstream. That requires editing the widget bodies themselves, which
a dependency cannot do.

## Fork discipline

File paths under `lib/src/` are kept **identical to upstream** so that a diff
against a fresh `cupertino_ui` checkout stays readable, and so re-syncing to a
newer upstream release is a mechanical merge. Our own code lives in
`lib/src/native/` — a directory upstream does not have.

Edits to forked files are kept to the absolute minimum: in almost every case a
single guarded early-return at the top of `build()` that delegates to the
native backend when it is enabled. Most such edits are marked with a
`// cupertino_ui_alt:` comment, and `grep -rn 'cupertino_ui_alt:' lib/src` is a
quick way to find them — but it is not the complete set: 12 of the 19 edited
files carry the marker, and the other 7 (`dialog.dart`, `menu_anchor.dart`,
`picker.dart`, `route.dart`, `search_field.dart`, `segmented_control.dart`,
`sliding_segmented_control.dart`) do not. The table at the end of this file is
the authoritative list.

Mechanical rewrites applied to the pristine upstream sources:

- `library cupertino_ui;` -> `library cupertino_ui_alt;`
- `package:cupertino_ui/cupertino_ui.dart` -> `package:cupertino_ui_alt/cupertino_ui_alt.dart`
- `@docImport 'package:material_ui/material_ui.dart'` -> `@docImport 'package:flutter/material.dart'`
  (so docs resolve without taking on a dependency on `material_ui`)
- `test/goldens_io.dart` / `test/goldens_web.dart` no longer pull in
  `flutter_goldens` (a path dependency inside the flutter/packages monorepo);
  see `test/README.md`.

### Generated code inside lib/src

`lib/src/native/generated/cupertino_native.g.dart` is the one generated file
under `lib/src/`, and it is committed. It is Pigeon's output from
`pigeons/cupertino_native.dart`, alongside matching Swift in
`ios/Classes/Generated/` and `macos/Classes/Generated/`.

Committed rather than generated at build time because a consumer of this
package must not need Pigeon, a Dart snapshot build, or anything beyond
`flutter pub get` — and because the generated file is part of what a reviewer
reads when they want to know what crosses the bridge. It lives under
`native/`, which upstream does not have, so it is not a divergence from
upstream's tree.

`tool/pigeon.sh --check` regenerates into a temporary directory and fails if
the committed output differs, which is what stops a hand edit or a schema
change committed without regenerating. There is no CI in this repository yet,
so that check is a step to run by hand before pushing.

## The divergences, in full

Nineteen of the 54 files under `lib/src/` carry an edit; the other 35 are
upstream byte-for-byte apart from the mechanical rewrites above.

| File | Edit |
|---|---|
| `activity_indicator.dart` | native branch in both indicators |
| `bottom_tab_bar.dart` | native `UITabBar` branch; hoisted the default border constant |
| `button.dart` | native `UIButton`/`NSButton` branch |
| `checkbox.dart` | native `NSButton` branch |
| `context_menu.dart` | a Mac opens the menu on a right-click or a Control-click, not only on a press and hold |
| `date_picker.dart` | native `UIDatePicker`/`NSDatePicker` branch, shared by the date and timer pickers |
| `dialog.dart` | `UIAlertController`/`NSAlert` branch in both the dialog and the action sheet |
| `menu_anchor.dart` | native `NSMenu` branch in the menu overlay |
| `nav_bar.dart` | `_wrapWithBackground` takes a `BuildContext` so the `BackdropFilter` can become a system material |
| `picker.dart` | native `UIPickerView` branch; the wheel stays in the tree, laid out and unpainted, so the `FixedExtentScrollController` keeps working |
| `radio.dart` | native `NSButton` branch, appearance only |
| `route.dart` | both modal routes mix in `CupertinoNativeChromeRoute` and drop their barrier when the system is drawing the modal |
| `search_field.dart` | native `UISearchTextField`/`NSSearchField` branch |
| `segmented_control.dart` | native `UISegmentedControl`/`NSSegmentedControl` branch |
| `slider.dart` | native `UISlider`/`NSSlider` branch |
| `sliding_segmented_control.dart` | native `UISegmentedControl`/`NSSegmentedControl` branch |
| `switch.dart` | native `UISwitch`/`NSSwitch` branch |
| `tab_scaffold.dart` | reserves the box a measured `UITabBar` occupies, through the same function `CupertinoTabBar` uses |
| `text_field.dart` | native `UITextField`/`NSTextField` branch |

One divergence is not an added branch and is worth calling out, because a
future sync will not flag it as a conflict: `CupertinoModalPopupRoute`'s
`barrierColor` was a `final` field upstream and is now a getter over a private
`_barrierColor`, so the route can return a transparent barrier while the system
is dimming behind its own modal. `CupertinoDialogRoute` overrides the same
getter. Keep both when merging a new upstream release.

`grep -rn 'cupertino_ui_alt:' lib/src` lists every one of them, line by line.

Run `tool/sync_upstream.sh <version>` to fetch a newer upstream release into
`.upstream/` for diffing.
