# cupertino_ui_alt

A drop-in replacement for [`package:cupertino_ui`](https://pub.dev/packages/cupertino_ui)
that renders **real native UIKit and AppKit controls** instead of
Flutter-painted ones, behind an identical API.

```dart
// import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
```

That is the whole migration. Every class, constructor parameter, callback and
behaviour is the same, because `lib/src/` is a fork of `cupertino_ui` 1.1.7
(flutter.dev, BSD-3-Clause — see [`UPSTREAM.md`](UPSTREAM.md)). What changes is
what reaches the screen: where iOS or macOS has a system control for a widget,
that control is embedded through a platform view rather than painted.

A `CupertinoSwitch` is a `UISwitch` on iOS and an `NSSwitch` on macOS.

Because the controls are the system's, they follow the system forward. Built
against the iOS 26 / macOS 26 SDK or later, the tab bar is the floating Liquid
Glass bar, buttons get the glass treatment, and bar backdrops are real glass —
none of which this package draws, asks for, or had to be updated to support.

## Why not just use cupertino_ui?

`cupertino_ui` is pure Dart. It paints a careful imitation of each iOS control
with Flutter's own canvas. That imitation is excellent, and it is still an
imitation: it does not change when the user changes their accent colour, it
does not pick up a new control style when the OS ships one, and its
accessibility tree is Flutter's rather than the platform's. This package
embeds the real control, so those come for free.

## Parity is tested, not claimed

`test/` is **upstream's own test suite**, forked verbatim, with only the import
path rewritten. No assertion is weakened or skipped.

```
flutter analyze lib test   ->  No issues found
flutter test               ->  1999 passed, 6 skipped, 0 failed
```

1964 of those are upstream's; the rest are this package's own, covering the two
things upstream's cannot see — that the public API has not drifted from
upstream's defaults (`test/api_parity_test.dart`), and the typed platform
channel below (`test/native/typed_channel_test.dart`).

If a widget's behaviour ever diverges from upstream Cupertino, upstream's tests
say so.

This works because the native backend is **off under `flutter test`**: platform
views do not composite in the widget tester, so tests exercise the forked Dart
implementation. See [`test/README.md`](test/README.md).

## The bridge is typed end to end

There is no string anywhere between a Cupertino widget and the UIKit or AppKit
control under it. One Pigeon schema, [`pigeons/cupertino_native.dart`](pigeons/cupertino_native.dart),
generates both sides: a properties struct per control, real enums instead of
`"actionSheet"` and `"ultraThin"`, and a `@HostApi`/`@FlutterApi` pair bound to
each platform view's own id. A Swift view registers *itself* as the
implementation of its own generated protocol, so a message arriving on a
switch's channel arrives at a `NativeSwitchView` by construction — there is no
view registry and no downcast on the message path.

What that replaced was a `Map<String, Object?>`: 79 string keys written from 26
Dart files and read in 32 Swift files, with nothing checking the two agreed. A
renamed key, a `double` read as an `int`, an enum spelled differently on each
side — all of it compiled, and failed on a device as a control that silently
kept its default. Now it is a compile error in Dart or in Swift.

After changing the schema:

```sh
tool/pigeon.sh           # regenerate, then commit the result
tool/pigeon.sh --check    # fails if the committed output is stale or hand-edited
```

## What is native, and where

| Widget | iOS | macOS |
|---|---|---|
| `CupertinoSwitch` | `UISwitch` | `NSSwitch` |
| `CupertinoSlider` | `UISlider` | `NSSlider` |
| `CupertinoActivityIndicator` | `UIActivityIndicatorView` | `NSProgressIndicator` (spinning) |
| `CupertinoLinearActivityIndicator` | `UIProgressView` | `NSProgressIndicator` (bar) |
| `CupertinoCheckbox` | — | `NSButton` (`.switch`) |
| `CupertinoRadio` | — | `NSButton` (`.radio`), appearance only |
| `CupertinoButton` | `UIButton` | `NSButton` |
| `CupertinoIcon` | `UIImageView` (SF Symbol) | `NSImageView` (SF Symbol) |
| `CupertinoTabBar` | `UITabBar` | — |
| `CupertinoNavigationBar` backdrop | `UIVisualEffectView` / `UIGlassEffect` | `NSVisualEffectView` / `NSGlassEffectView` |
| `CupertinoDatePicker` | `UIDatePicker` | `NSDatePicker` |
| `CupertinoTimerPicker` (`hm`) | `UIDatePicker` (`.countDownTimer`) | — |
| `CupertinoPicker` | `UIPickerView` | — |
| `CupertinoSegmentedControl` | `UISegmentedControl` | `NSSegmentedControl` |
| `CupertinoSlidingSegmentedControl` | `UISegmentedControl` | `NSSegmentedControl` |
| `CupertinoTextField` | `UITextField` | `NSTextField` |
| `CupertinoSearchTextField` | `UISearchTextField` | `NSSearchField` |
| `CupertinoAlertDialog` | `UIAlertController` | `NSAlert` |
| `CupertinoActionSheet` | `UIAlertController` (`.actionSheet`) | `NSAlert` |
| `CupertinoMenuAnchor` | — | `NSMenu` |

Beyond what `cupertino_ui` defines:

| Widget | iOS | macOS |
|---|---|---|
| `CupertinoStepper` | `UIStepper` | `NSStepper` |
| `CupertinoPageControl` | `UIPageControl` | — |
| `CupertinoColorWell` | `UIColorWell` | `NSColorWell` |
| `CupertinoPopUpButton` | `UIButton` + `UIMenu` | `NSPopUpButton` |
| `CupertinoComboButton` | — (composed) | `NSComboButton` (macOS 13+) |
| `CupertinoToolbar` | `UIToolbar` | — |
| `CupertinoSearchBar` | `UISearchBar` | — |
| `CupertinoPasteButton` | `UIPasteControl` (iOS 16+) | — |
| `CupertinoContentUnavailableView` | `UIContentUnavailableView` (iOS 17+) | — |
| `CupertinoComboBox` | — (composed) | `NSComboBox` |
| `CupertinoTokenField` | — (composed) | `NSTokenField` |
| `CupertinoPathControl` | — (composed) | `NSPathControl` |
| `CupertinoLevelIndicator` | — (composed) | `NSLevelIndicator` |

The gaps are not missing work. **UIKit has no checkbox and no radio control** —
iOS expresses both as a checkmark in a list row — so those widgets keep
upstream's painting on iOS. Dressing a `UIButton` up with a checkmark image
would be a Flutter-painted checkbox wearing a native class name. In the other
direction, **AppKit has no bottom tab bar**: a Mac app puts that navigation in
a toolbar or a sidebar, so `CupertinoTabBar` stays painted there.

`CupertinoPopUpButton` is the one place UIKit will hand this package a system
menu. A menu cannot be popped up at a *rectangle*, which is why
`CupertinoMenuAnchor` keeps its painted menu on iOS — but a menu belongs to a
*control*, and a `UIButton` with `showsMenuAsPrimaryAction` presents a genuine
`UIMenu`, SF Symbols and selection checkmark included.

`CupertinoPageControl` is iOS only for the same reason `CupertinoTabBar` is: a
Mac does not page through content with dots, so AppKit has no control to
embed. Note that both the system control and the painted dots default to
**white** — a page control is meant to sit over content, so on a white
background it is very nearly invisible. That is UIKit's own behaviour; pass
`dotColor` and `currentDotColor` to put it on a light surface.

`CupertinoComboButton` has no upstream counterpart: a split button is a
primary action *and* a menu, and `cupertino_ui` has no widget for one. UIKit
has no such control either — a `UIButton` can hold a `UIMenu`, but
`showsMenuAsPrimaryAction` is all-or-nothing, so setting it means the primary
action never fires. On iOS, and on macOS 11 and 12, the widget composes the
two halves itself and says so, because a menu-only button would be the
control's name without the control's behaviour.

`CupertinoSearchBar` is the whole bar — the field, the cancel button, the
prompt and the scope bar — where `CupertinoSearchTextField` is the field alone.
AppKit has no equivalent of the bar; a Mac puts an `NSSearchField` in a
toolbar, which is `CupertinoSearchTextField` and `NSToolbar`. `CupertinoToolbar`
is iOS only for a related reason: a Mac's toolbar is `NSToolbar`, which belongs
to a window rather than to a view and so cannot be embedded in one.

The search bar is also the one control here whose box Flutter cannot work out
on its own. Everywhere else the Flutter-painted widget is laid out and not
painted, and the system control fills the box that produces — so swapping one
for the other moves nothing. A `UISearchBar` does not fit that mould, because
it does not shrink: given less height than its `sizeThatFits` asks for, it lays
the scope bar out below its own full height anyway and leaves the segmented
control inside it at zero alpha, so a bar measured a few points short loses its
scope bar outright rather than drawing a smaller one. Those metrics are UIKit's
and move between releases — 64 points for a plain bar and 111 with a scope bar
on iOS 26 — so the bar measures itself and reports the height it needs, and the
Dart side takes it as a floor. The composed bar still fixes the box; this only
stops it being shorter than the system bar can live in.

The last four are macOS-only not because the iOS work is outstanding but
because UIKit has nothing to wrap. There is no `UIComboBox`, no token field, no
path control and no level indicator: an iPhone picks from a sheet rather than a
drop-down attached to a field, addresses a file through a document picker rather
than a clickable path, and shows a level with a progress view. So on iOS — and
on Android, the web and Linux — these four are the composed implementation
always, which makes that implementation the control rather than a fallback, and
it is the one tested by the suite. Each is still shaped by the real class:
`CupertinoLevelIndicator`'s scale runs 0 to 5 by default because
`NSLevelIndicator.maxValue` does, and its `discreteCapacity` and `rating` styles
read that range as a count, so a percentage gauge says `max: 100` and a rating
out of five says nothing.

`CupertinoPasteButton` is the only way to read the pasteboard **without the
system's "Allow Paste?" banner**: tapping a `UIPasteControl` is itself the
user's consent. Nothing a package could draw has that property, so the fallback
is an ordinary button that reads the clipboard and takes the banner. That is a
behavioural difference rather than a cosmetic one, and the widget's
documentation says so rather than burying it.

`CupertinoContentUnavailableView` is the system's own empty, loading and
no-results presentation, with UIKit's wording, metrics and symbol rather than
this package's guess at them. The one thing the fallback cannot carry is the
localised strings `UIContentUnavailableConfiguration.search()` holds inside
UIKit, so pass your own `text` where the fallback matters.

`NSComboButton` was the first control here that needed a system newer than the
plugin's own floor, and `UIPasteControl` and `UIContentUnavailableView` are the
first two on the iOS side. `CupertinoNativeControl` records that minimum, the FFI
bridge reports the running version synchronously — the decision happens inside
`build`, where a channel round trip cannot be awaited — and
`CupertinoNativeBackend.supportedControls` filters the control out on a machine
that cannot run it. The widget then falls back exactly as any other
unsupported configuration does.

`CupertinoRadio` is a deliberate half-measure: AppKit draws it, but `RawRadio`
still owns selection, the `RadioGroup` registry, toggleable handling and
mutually-exclusive semantics. A radio is not self-contained — picking one
deselects its siblings — and reimplementing that against AppKit would be a lot
of ways to be subtly wrong for no visible gain.

Everything else — routes, sheets, transitions, list sections, the
text-selection toolbars — has no single system control to embed, and is
upstream's implementation unchanged. A navigation bar is a case of its own: it
keeps all of Flutter's route-transition machinery, and only its `BackdropFilter`
is replaced by a real system material, so the blur (or the glass) is the one
the OS is using everywhere else that day.

`CupertinoPopupSurface` — the panel under a menu, a dialog and an action sheet —
gets the same substitution, and there it is a correctness fix rather than a
saving. A `BackdropFilter` filters the Flutter scene painted behind it, and an
embedded system control is not in that scene: it is composited into a `UIView`
of its own, with the Flutter content around it in sibling layers. So over a page
that embeds native controls the filter has almost nothing to read, and the menu
comes up as a flat tint you can read the page through. A `UIVisualEffectView`
blurs its *UIKit* backdrop, which is exactly those layers.

Four widgets are deliberate non-goals rather than future work, each for a
structural reason recorded in `lib/src/native/native_control.dart`.
`CupertinoContextMenu` needs UIKit's preview interaction to own the previewed
subtree, which is Flutter content. `CupertinoScrollbar` and
`CupertinoSliverRefreshControl` both belong to a `UIScrollView` that does not
exist, because Flutter owns the scrolling. `CupertinoSheetRoute` would need
`UISheetPresentationController` to present a view controller, and the sheet's
content is a Flutter route.

The alerts and the menu are presented rather than embedded, so they are not
platform views and do not appear in
`CupertinoNativeBackend.supportedControls`. The Flutter route stays in the
tree with nothing to draw, which is what keeps each action's own callback —
and the `Navigator.pop` almost all of them make — working unchanged while the
system draws the modal and dims behind it.

Two platform facts worth knowing before they look like bugs. From **iOS 26** an
action sheet presented with no anchor is centred and keeps its Cancel button
rather than rising from the bottom edge; that is UIKit's own change, and
`showCupertinoModalPopup` has no anchor to offer it. And **UIKit has no way to
pop a menu up at a point** — a `UIMenu` belongs to a button or a context-menu
interaction, never to a rectangle — so `CupertinoMenuAnchor` keeps its painted
menu on iOS. That menu is upstream's, including its `CupertinoMenuDivider`,
which is 8pt tall by design and whose colours upstream measured on the
iOS 18.5 simulator: on iOS 26 it is the one piece of the showcase that still
looks like the previous design, because it is the one piece iOS is not
drawing.

### Nothing is silently dropped

A system control can express less than the Flutter widget can. `UISwitch` has
one thumb colour; `CupertinoSwitch` has `thumbIcon`, `activeThumbImage`,
`trackOutlineWidth` and more. Rather than ignore those, **that instance falls
back to the Flutter painter**:

```dart
// A real UISwitch.
CupertinoSwitch(value: on, onChanged: onChanged)

// Still Flutter-painted, because UISwitch cannot draw a thumb icon,
// and losing the icon would be worse than not being native.
CupertinoSwitch(
  value: on,
  onChanged: onChanged,
  thumbIcon: const WidgetStatePropertyAll<Icon?>(Icon(CupertinoIcons.check_mark)),
)
```

The fallbacks are narrow and listed in each backend's `fallbackReason`. An
icon beside a label inside a `CupertinoButton` is **not** one of them: a `Row`
of an SF Symbol and a `Text` becomes the button's own image and title, laid out
by `UIButton`/`NSButton`.

## Controlling it

Native rendering is on by default on iOS and macOS. To pin a subtree — for
golden tests, or to avoid platform-view compositing in a hot list:

```dart
CupertinoNativeRendering(
  mode: CupertinoNativeRenderingMode.never,
  child: MyScreen(),
)

// Or one control only:
CupertinoNativeRendering(
  disabled: <CupertinoNativeControl>{CupertinoNativeControl.slider},
  child: MyScreen(),
)
```

The hot-list case is worth a number, and the example app will produce one for
you: it reads `--dart-define=paint_only=true` and does nothing else with it, so
the same screen can be measured with the backend on and off. Dragging the
example's densest screen — about ten embedded controls interleaved with Flutter
text — on an iPhone 17e simulator in a debug build gave 84 distinct frames out
of 90 captured with the backend off, and 51 out of 89 with it on: roughly 56 fps
against 34. Every embedded view splits the layer tree into another surface and
overlay for the compositor to commit, so the cost scales with how many are on
screen at once, not with how hard any one of them works. A screen with two or
three native controls is nothing; a list with one in every row is where this
switch earns its keep.

## Icons

`package:cupertino_icons` ships a font whose glyphs were traced from SF Symbols
1.0 in 2019 and have not changed since. iOS and macOS can draw the real symbols
themselves, redrawn in every release and rendered at the exact point size rather
than scaled.

`CupertinoIcon` takes the same arguments as `Icon` and lays out identically:

```dart
CupertinoIcon(CupertinoIcons.share)            // square.and.arrow.up, drawn by the OS
CupertinoIcon.symbol('wand.and.stars')         // any symbol the OS knows
CupertinoIcon.symbol('brain.head.profile', fallback: CupertinoIcons.question_circle)
```

1219 of the 1234 glyphs `CupertinoIcons` names resolve to a symbol. The mapping
is generated, not hand-written: `tool/gen_sf_symbols.dart` reads the SF Symbols
catalogue off the host Mac, matches it against `lib/src/icons.dart`, and fails
the build if a hand-written alias names a symbol the catalogue does not have.
The rest — `bluetooth` is a logo Apple never drew as a symbol — keep the font
glyph, and the generator names every one of them when it runs.

`CupertinoSfSymbols.nameFor`, `.has` and `.names` expose the table, which is
what an icon picker needs.

## Chrome

`CupertinoDrawer` and `CupertinoDrawerScaffold` are the one structural addition:
a sidebar in a real system material, overlaid with an edge-drag and a scrim on a
narrow window, and placed beside the content on a wide one — which is what
`UISplitViewController` does.

## The extras

`CupertinoNativeSystem` is the only addition to upstream's *control* API
surface. It
reads system traits synchronously over `dart:ffi`, with no `MethodChannel`
round trip, because a widget needs them during `build()`:

```dart
CupertinoNativeSystem.accentColor            // Flutter exposes no equivalent
CupertinoNativeSystem.isIncreaseContrastEnabled  // nor this
CupertinoNativeSystem.isSystemDarkMode       // the system's, not the app's
CupertinoNativeSystem.isReduceMotionEnabled
CupertinoNativeSystem.triggerHaptic(CupertinoHapticStyle.medium);
```

Every member returns null, or does nothing, when the native side is not linked
in — so code that uses them still runs in tests and on other platforms.

## Requirements

- Flutter >= 3.47.0, Dart ^3.13.0 (what upstream 1.1.7 requires; pinned in `.fvmrc`)
- iOS 15+, macOS 11+ (`UIButton.Configuration`; SF Symbols on AppKit)

Liquid Glass needs nothing but a newer SDK: build against iOS 26 / macOS 26 or
later and the system controls adopt it, while older releases keep the materials
of their day.

Nothing here turns it on. A `UITabBar`, a `UIButton` and a `UIAlertController`
adopt the new design by themselves when the app is built against the iOS 26 or
later SDK — that is Apple's own default, and the way to decline it is the
`UIDesignRequiresCompatibility` key in the app's `Info.plist`, which is the
app's call and not this package's. This package sets no such key either way.

The one place it constructs glass is the bar backdrop, where upstream draws a
`BackdropFilter`: `UIGlassEffect` / `NSGlassEffectView` behind
`CupertinoNavigationBar` and `CupertinoTabBar`, both behind an `#available`
gate, both asking the OS for its material by name rather than drawing one. An
app that wants upstream's blur back pins that subtree with
`CupertinoNativeRendering(mode: CupertinoNativeRenderingMode.never)`.

## Status

Verified by running it, not by inspection. `flutter analyze lib test example`
is clean and upstream's suite passes (1964 passed, 6 skipped). The example has
been built and driven on an iPhone 17e simulator running iOS 27 — where the tab
bar is the floating glass bar, the buttons are glass, the alert is a real
`UIAlertController` and the icons are system-drawn SF Symbols — and on
macOS 27, where the switches, sliders, checkboxes, radios, buttons, segmented
controls and fields are AppKit's own, the dialog is an `NSAlert` sheet, the
menu is an `NSMenu`, and the sidebar is an `NSGlassEffectView`. The
accessibility tree was read on both to confirm the controls are the system's
and not a drawing of one.

See `BENCHMARK.md` for what the native layer costs per frame, measured against
upstream's own painting code in the same process.

## Licence

BSD-3-Clause. `lib/src/` and `test/` are derived from `cupertino_ui` by The
Flutter Authors; see `LICENSE.upstream` and `AUTHORS.upstream`.
