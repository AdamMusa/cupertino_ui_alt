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
- Native rendering for `CupertinoSegmentedControl` and
  `CupertinoSlidingSegmentedControl` (`UISegmentedControl`/`NSSegmentedControl`)
  and for `CupertinoPicker` (`UIPickerView`, iOS only — AppKit has no wheel).
  The picker keeps upstream's `ListWheelScrollView` in the tree, laid out and
  unpainted with the caller's `FixedExtentScrollController` still attached, so
  `onSelectedItemChanged` and the selection haptic still come from Flutter.
- Native rendering for `CupertinoTextField` (`UITextField`/`NSTextField`) and
  `CupertinoSearchTextField` (`UISearchTextField`/`NSSearchField`). The system
  field owns the caret, the selection, the edit menu, dictation and the
  password manager's AutoFill sheet, while the `TextEditingController` and the
  `FocusNode` stay exactly what they are upstream.
- `CupertinoAlertDialog` and `CupertinoActionSheet` are presented as a real
  `UIAlertController` and a real `NSAlert` sheet, and `CupertinoMenuAnchor` as
  a real `NSMenu` on macOS. These are presented rather than embedded: the
  Flutter route stays in the tree with nothing to draw, so each action's own
  callback — and the `Navigator.pop` almost all of them make — works
  unchanged, while the system draws the modal and dims behind it.
- `BENCHMARK.md`, and `example/lib/benchmark.dart` behind it: the showcase
  scrolled past every control with every `FrameTiming` recorded, run against
  the native layer and against upstream's own painting code in the same
  process. On macOS in profile mode the native path builds 3.3× cheaper and
  rasters 3.1× cheaper.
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
- The macOS plugin publishes one instance that owns both presenters.
  `FlutterPluginRegistrar.publish` stores a single value per plugin, so
  publishing the menu presenter released the alert presenter; its method-call
  handler captures itself weakly and then swallowed every call in silence,
  which was a dialog that never opened.
- A native alert, action sheet or menu is no longer forced to a brightness the
  app never asked for. `CupertinoTheme.maybeBrightnessOf` returning null now
  means "leave the system's own appearance alone" instead of defaulting to
  light, which was what made a macOS sheet appear dark and then repaint light.
- `NSAlert` reverses its buttons only for an alert, where they sit in a row and
  the first one given lands at the trailing edge. An action sheet is a stacked
  list of choices and keeps the order it was sent, with AppKit moving the
  Escape-bound cancel button to the bottom itself.
- A button is marked as the default one only when the Cupertino widget said so
  with `isDefaultAction`. `NSAlert` promotes the first button it is given, and
  a `CupertinoActionSheet` has no notion of a default action at all.
- A macOS text field is bezeled rather than bordered — `isBordered` draws a
  flat rectangle, while the bezel is the inset, focus-ringed field a Mac app
  actually shows — and both it and the iOS field now keep their own height
  inside the Flutter box instead of being stretched to it.
- `CupertinoMenuAnchor` on macOS no longer needs two clicks to reopen.
  `NSMenu.popUp` runs a nested modal event loop, and starting it from inside a
  build stopped Flutter mid-frame with the opening tap still unresolved in the
  gesture arena; it is now popped from a post-frame callback.

### Added

- Four controls `cupertino_ui` has no widget for, each over the real system
  class:

  - `CupertinoStepper` — `UIStepper` / `NSStepper`. `continuous: false` has no
    AppKit equivalent, so it is a fallback reason there rather than a silently
    dropped property.
  - `CupertinoPageControl` — `UIPageControl`, iOS only; AppKit has no page
    control. Its dots default to white, as UIKit's do, which is called out in
    the dartdoc because on a white background the control looks like it failed
    to render.
  - `CupertinoColorWell` — `UIColorWell` / `NSColorWell`. The well is the
    control; the picker it opens is `UIColorPickerViewController` or the
    shared `NSColorPanel` and this package never draws it. The painted
    fallback is a swatch and opens nothing, which the dartdoc states.
  - `CupertinoPopUpButton` — `NSPopUpButton`, and on iOS a `UIButton` carrying
    a real `UIMenu`. **This is the first system menu this package puts on
    screen on iOS.** UIKit will not pop a menu at a rectangle, which is why
    `CupertinoMenuAnchor` stays painted there, but it will give one to a
    control.

- `CupertinoComboButton`, a button with a primary action *and* a menu, over a
  real `NSComboButton` on macOS 13 and later. There is no such widget in
  `cupertino_ui` and no such control in UIKit: a `UIButton` can hold a
  `UIMenu`, but `showsMenuAsPrimaryAction` is all-or-nothing, so setting it
  means the primary action never fires. On iOS, and on macOS 11 and 12, the
  widget composes the two halves itself and documents that it is a
  composition rather than presenting a menu-only button under the control's
  name. Its menu rows are `CupertinoNativeMenuItem`, the same type
  `CupertinoMenuAnchor` already uses, so a menu written for one works here
  unchanged.

- A control may now declare the system version its backend needs.
  `CupertinoNativeControl.minimumMacOS` records it, the FFI bridge reports the
  running version synchronously — the decision is made inside `build`, where a
  channel round trip cannot be awaited and a one-frame-late answer is a
  control that renders twice — and `supportedControls` filters out anything
  the machine cannot run. `NSComboButton` is the first control that needs it.
  The public `CupertinoOSVersion` comes with it, so an app can ask the same
  question.

### Changed

- **The deployment floor is now iOS 15 and macOS 11**, which is what the code
  has always needed. The podspecs claimed iOS 13 and macOS 10.15: a build at
  either of those could not compile. `UIApplication`'s key window is only
  reachable through `UIWindowScene` from iOS 15, and that read is how the FFI
  bridge answers for the system accent colour; SF Symbols are macOS 11, and
  every `CupertinoIcon` resolves through them. Raising the floor to the truth
  also retired two branches that could never run — the pre-`UIButton.Configuration`
  path in the button backend, and an `#available(iOS 13.0, *)` around
  `selectedSegmentTintColor`.

- `tool/swift_typecheck.sh` resolves every type in `ios/Classes` and
  `macos/Classes` against the engine frameworks, at the targets read from the
  podspecs, in a few seconds. It is what found the two above.

- The platform channel is now typed end to end. One Pigeon schema,
  `pigeons/cupertino_native.dart`, generates both sides: a properties struct
  per control, real enums in place of strings like `"actionSheet"` and
  `"ultraThin"`, and a `@HostApi`/`@FlutterApi` pair bound to each platform
  view's own id. Each Swift view registers itself as the implementation of its
  own generated protocol, so a message arriving on a control's channel reaches
  the right view by construction, with no view registry and no downcast on the
  message path.

  What it replaced was a `Map<String, Object?>`: 79 string keys written from 26
  Dart files and read in 32 Swift files, with nothing checking the two agreed.
  A renamed key, a `double` read as an `int`, an enum spelled differently on
  each side — all of it compiled and failed on a device as a control that
  silently kept its default. Those are now Dart or Swift compile errors.

  Two protocol details changed with it. Property pushes carry the whole struct
  rather than only the keys that moved, so a null field means "this widget has
  no value here" and never "unchanged"; Dart skips the push entirely when the
  struct is unchanged, using the deep `==` Pigeon generates. And the control's
  properties no longer accumulate in a dictionary on the native side, because
  every push already carries everything.

  No public API changed, and no control's behaviour changed. `tool/pigeon.sh`
  regenerates; `tool/pigeon.sh --check` fails if the committed output is stale
  or hand-edited.

### Notes

- Per-instance fallback: a widget configured in a way the system control cannot
  express keeps upstream's painter rather than losing the property.
- The native backend is disabled under `flutter test`, which is what lets
  upstream's suite run unmodified.
- Goldens are not verified locally; upstream keeps its images in Skia Gold.
  See `test/README.md`.
