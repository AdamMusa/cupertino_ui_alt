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

Edits to forked files are kept to the absolute minimum: a single guarded
early-return at the top of `build()` that delegates to the native backend when
it is enabled. Every such edit is marked with a `// cupertino_ui_alt:` comment
so `grep -rn 'cupertino_ui_alt:' lib/src` lists the complete set of divergences.

Mechanical rewrites applied to the pristine upstream sources:

- `library cupertino_ui;` -> `library cupertino_ui_alt;`
- `package:cupertino_ui/cupertino_ui.dart` -> `package:cupertino_ui_alt/cupertino_ui_alt.dart`
- `@docImport 'package:material_ui/material_ui.dart'` -> `@docImport 'package:flutter/material.dart'`
  (so docs resolve without taking on a dependency on `material_ui`)
- `test/goldens_io.dart` / `test/goldens_web.dart` no longer pull in
  `flutter_goldens` (a path dependency inside the flutter/packages monorepo);
  see `test/README.md`.

## The divergences, in full

Nine of the 54 files under `lib/src/` carry an edit; the other 45 are upstream
byte-for-byte apart from the mechanical rewrites above.

| File | Edit |
|---|---|
| `activity_indicator.dart` | native branch in both indicators |
| `bottom_tab_bar.dart` | native `UITabBar` branch; hoisted the default border constant |
| `button.dart` | native `UIButton`/`NSButton` branch |
| `checkbox.dart` | native `NSButton` branch |
| `date_picker.dart` | native `UIDatePicker`/`NSDatePicker` branch, shared by the date and timer pickers |
| `nav_bar.dart` | `_wrapWithBackground` takes a `BuildContext` so the `BackdropFilter` can become a system material |
| `radio.dart` | native `NSButton` branch, appearance only |
| `slider.dart` | native `UISlider`/`NSSlider` branch |
| `switch.dart` | native `UISwitch`/`NSSwitch` branch |

`grep -rn 'cupertino_ui_alt:' lib/src` lists every one of them, line by line.

Run `tool/sync_upstream.sh <version>` to fetch a newer upstream release into
`.upstream/` for diffing.
