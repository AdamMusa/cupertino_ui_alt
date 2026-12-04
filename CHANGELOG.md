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
- `CupertinoNativeRendering` to pin a subtree to native or Dart rendering, and
  `CupertinoNativeBackend` to query what has a backend where.
- `CupertinoNativeSystem`: synchronous FFI reads of the system accent colour,
  dark mode, Dynamic Type scale and the Reduce Motion / Reduce Transparency /
  Increase Contrast accessibility traits, plus native haptics.

### Notes

- Per-instance fallback: a widget configured in a way the system control cannot
  express keeps upstream's painter rather than losing the property.
- The native backend is disabled under `flutter test`, which is what lets
  upstream's suite run unmodified.
- Goldens are not verified locally; upstream keeps its images in Skia Gold.
  See `test/README.md`.
