## 0.2.0-dev

Rebased the package on a fork of `cupertino_ui` 1.1.7 and gave it a native
rendering layer. This replaces the previous 0.1.0 surface entirely.

### Breaking

The package no longer exposes Material-named widgets (`ElevatedButton`,
`Scaffold`, `Card`, ...). It now exposes the full Cupertino API, identical to
`package:cupertino_ui`: `CupertinoApp`, `CupertinoButton`, `CupertinoTextField`,
`CupertinoSliverNavigationBar`, `CupertinoSheetRoute`, `CupertinoContextMenu`,
`CupertinoMenuAnchor`, the `CupertinoLocalizations` family, and the rest.

The 0.1.0 surface had never compiled; `flutter analyze` reported 24 errors.

### Added

- A fork of `cupertino_ui` 1.1.7 at upstream-identical paths, together with
  upstream's own test suite as a parity harness: 1964 tests pass unmodified.
- Native rendering for `CupertinoSwitch` (`UISwitch`/`NSSwitch`),
  `CupertinoSlider` (`UISlider`/`NSSlider`), `CupertinoActivityIndicator` and
  `CupertinoLinearActivityIndicator`
  (`UIActivityIndicatorView`/`UIProgressView`, `NSProgressIndicator`), and
  macOS-only `CupertinoCheckbox` and `CupertinoRadio` (`NSButton`).
- Native rendering for `CupertinoButton` (`UIButton`/`NSButton`), including a
  child that is an SF Symbol beside a label, which becomes the control's own
  image and title.
- Native rendering for `CupertinoTabBar` (`UITabBar`, iOS only — AppKit has no
  bottom tab bar), `CupertinoDatePicker` (`UIDatePicker`/`NSDatePicker`) and
  `CupertinoTimerPicker` in `hm` mode (`UIDatePicker.countDownTimer`).
- A real system material behind `CupertinoNavigationBar`, replacing only its
  `BackdropFilter` and leaving every route transition untouched. On iOS 26 and
  macOS 26 and later that material is Liquid Glass (`UIGlassEffect`,
  `NSGlassEffectView`); earlier releases get the blur material of their day.
- `CupertinoIcon`, which draws a real SF Symbol with the same arguments and
  layout as `Icon`, and `CupertinoIcon.symbol` for any symbol the running OS
  knows. `CupertinoSfSymbols` exposes the generated glyph-to-symbol table:
  1219 of the 1234 glyphs `CupertinoIcons` names.
- `tool/gen_sf_symbols.dart`, which builds that table from the SF Symbols
  catalogue on the host Mac and fails rather than ship an alias the catalogue
  does not have.
- `CupertinoDrawer` and `CupertinoDrawerScaffold`: a sidebar in a system
  material, overlaid on a narrow window and placed beside the content on a wide
  one.
- `CupertinoNativeRendering` to pin a subtree to native or Dart rendering, and
  `CupertinoNativeBackend` to query what has a backend where.
- `CupertinoNativeSystem`: synchronous FFI reads of the system accent colour,
  dark mode, Dynamic Type scale and the Reduce Motion / Reduce Transparency /
  Increase Contrast accessibility traits, plus native haptics.

### Fixed

- An `NSSlider` embedded in a scroll view no longer swallows the scroll wheel:
  two fingers over a `CupertinoSlider` scroll the page instead of silently
  changing the value, which is what the same slider does on iOS.
- `CupertinoRadio` on macOS now reads its selection from the toggleable state
  rather than the deprecated `groupValue` argument, so a radio inside a
  `RadioGroup` — which is every radio written against the current API — draws
  as selected.

### Notes

- Per-instance fallback: a widget configured in a way the system control cannot
  express keeps upstream's painter rather than losing the property.
- The native backend is disabled under `flutter test`, which is what lets
  upstream's suite run unmodified.
- Goldens are not verified locally; upstream keeps its images in Skia Gold.
  See `test/README.md`.
