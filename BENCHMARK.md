# Benchmark

Two questions: how much of the Cupertino surface actually reaches a system
control, and what that costs per frame.

## The control group

`cupertino_ui_alt`'s `lib/src` is a verbatim fork of `package:cupertino_ui`
1.1.7 — same files, same paths, and upstream's own 1964-test suite passes
against it unmodified. So pinning a subtree to
`CupertinoNativeRenderingMode.never` runs *upstream's painting code*, unchanged,
in the same process on the same frames.

That is the comparison below: `paint_only` is `package:cupertino_ui`, and
`native` is this package. Measuring two separate apps built against two
separate packages would have added a build difference to every number; this
way the only variable is the rendering layer.

```sh
flutter run -d macos --profile -t lib/benchmark.dart
flutter run -d macos --profile -t lib/benchmark.dart --dart-define=paint_only=true
```

`example/lib/benchmark.dart` scrolls the showcase — every control in the
package — from top to bottom and back, six times, after one unrecorded warm-up
sweep that absorbs platform-view creation and shader warming. It records every
`FrameTiming` in between.

## Frame cost

### macOS 27.0.1, profile mode, 1811 / 1810 recorded frames

Microseconds.

| | native mean | painted mean | native p90 | painted p90 |
| --- | ---: | ---: | ---: | ---: |
| build | **219** | 715 | **313** | 1090 |
| raster | **556** | 1733 | **732** | 2272 |
| total span | **955** | 2946 | **1215** | 3881 |

Build is 3.3× cheaper, raster 3.1× cheaper, the whole frame 3.1× cheaper.

### iOS 27.2 simulator, debug mode, 1802 / 1803 recorded frames

| | native mean | painted mean | native p90 | painted p90 |
| --- | ---: | ---: | ---: | ---: |
| build | **757** | 1058 | **1185** | 1872 |
| raster | **981** | 1885 | **1198** | 2517 |

Build is 1.4× cheaper, raster 1.9× cheaper.

Read the iOS figures as indicative only, and never compare them to the macOS
ones. The simulator will not run a Flutter app in profile mode, so this is a
debug build: the Dart is unoptimised, which inflates build time on both sides,
and the simulator's own frame pacing pins `totalSpan` at ~21 ms in both arms,
which is why that row is omitted — it is measuring the simulator, not the app.

### What these numbers do and do not say

They are what **Flutter** spends. A native control is composited by UIKit or
AppKit, and that work does not appear in `rasterDuration` — so this is not a
claim that the machine does three times less work overall. It is the narrower,
checkable claim that the Flutter side of a frame gets substantially cheaper,
which is what determines whether the UI thread misses its budget.

The direction is unsurprising once stated: a painted `CupertinoSwitch` is a
tree of render objects, an animation and a rounded-rect-and-shadow paint on
every frame, while a native one is a texture the compositor already has.

## Control coverage

`package:cupertino_ui` renders every one of these in Dart. This column says
what the system draws instead.

| Widget | iOS | macOS |
| --- | --- | --- |
| `CupertinoSwitch` | `UISwitch` | `NSSwitch` |
| `CupertinoSlider` | `UISlider` | `NSSlider` |
| `CupertinoCheckbox` | — (UIKit has none) | `NSButton` |
| `CupertinoRadio` | — (UIKit has none) | `NSButton` |
| `CupertinoButton` | `UIButton` | `NSButton` |
| `CupertinoActivityIndicator` | `UIActivityIndicatorView` | `NSProgressIndicator` |
| `CupertinoLinearActivityIndicator` | `UIProgressView` | `NSProgressIndicator` |
| `CupertinoIcon` | SF Symbol | SF Symbol |
| `CupertinoTabBar` | `UITabBar` | — (AppKit has no bottom tab bar) |
| `CupertinoNavigationBar` material | `UIGlassEffect` / blur | `NSGlassEffectView` / blur |
| `CupertinoDatePicker` | `UIDatePicker` | `NSDatePicker` |
| `CupertinoTimerPicker` | `UIDatePicker.countDownTimer` (`hm`) | — (AppKit has none) |
| `CupertinoPicker` | `UIPickerView` | — (AppKit has no wheel) |
| `CupertinoSegmentedControl` | `UISegmentedControl` | `NSSegmentedControl` |
| `CupertinoSlidingSegmentedControl` | `UISegmentedControl` | `NSSegmentedControl` |
| `CupertinoTextField` | `UITextField` | `NSTextField` |
| `CupertinoSearchTextField` | `UISearchTextField` | `NSSearchField` |
| `CupertinoAlertDialog` | `UIAlertController` | `NSAlert` |
| `CupertinoActionSheet` | `UIAlertController` | `NSAlert` |
| `CupertinoMenuAnchor` | — (no UIKit menu-at-a-point) | `NSMenu` |

15 controls on iOS, 14 on macOS, plus the alerts and the menu, which are
presented rather than embedded and so are not in
`CupertinoNativeBackend.supportedControls`.

### Deliberately not native

Four have no backend for structural reasons, each recorded in
`lib/src/native/native_control.dart`:

- `CupertinoContextMenu` — UIKit's preview interaction wants a native source
  view for the whole previewed subtree, which is Flutter content.
- `CupertinoScrollbar` and `CupertinoSliverRefreshControl` — both belong to a
  `UIScrollView` that does not exist; Flutter owns the scrolling.
- `CupertinoSheetRoute` — a `UISheetPresentationController` presents a view
  controller, and the sheet's content is a Flutter route.

An em dash above means the same thing: the platform has no such control, so
upstream's painter is kept rather than an imitation being invented.

### Per-instance fallback

Coverage is per instance, not per widget. A `CupertinoSwitch` with a
`thumbIcon`, a `CupertinoTextField` with `inputFormatters`, a
`CupertinoDatePicker` asking for a minute granularity that `NSDatePicker` does
not offer — each keeps upstream's painter for that instance rather than
quietly dropping the property. `CupertinoNativeBackend.describeFallback` is where each reason is
spelled out, and the reasons are strings so they can be read in a debugger.
