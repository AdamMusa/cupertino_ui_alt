# cupertino_ui_alt

A drop-in replacement for [`package:cupertino_ui`](https://pub.dev/packages/cupertino_ui)
that renders **real UIKit and AppKit controls** behind the identical Cupertino
API — and that adds the system controls and system interfaces upstream has no
widget for at all.

![The showcase app on macOS: a sidebar of categories beside the overview page](doc/showcase/overview.png)

<sub>The showcase app in this repository, running on macOS 27. Its sidebar is an
`NSVisualEffectView`, its switch is an `NSSwitch`, its segmented control is an
`NSSegmentedControl`, and the numbers on that page are read out of the running
process rather than written into it.</sub>

```dart
// import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
```

That is the whole migration. `lib/src/**` is a verbatim fork of `cupertino_ui`
1.1.7 (flutter.dev, BSD-3-Clause — see [`UPSTREAM.md`](UPSTREAM.md)) at
upstream-identical paths, so every class, constructor parameter, callback and
default is upstream's. What changes is what reaches the screen: where iOS or
macOS has a system control for a widget, that control is embedded through a
platform view instead of being painted.

A `CupertinoSwitch` is a `UISwitch` on iOS and an `NSSwitch` on macOS. On
Android, the web, Linux, Windows and under `flutter test` it is upstream's
painted switch, unchanged.

Two claims run through this document, and both are meant to be checkable rather
than taken on trust:

* **Truly native.** Not "native-looking". The control is the system's own
  class, its metrics are read from the running OS rather than written down
  here, its modals are the system's, and its materials are asked for by name.
* **Above and beyond `cupertino_ui`.** Twenty embedded controls, four
  presented system interfaces, three framework views and a drawer that
  upstream has no counterpart for.

| | |
|---|---|
| ![Controls: switches, checkboxes, radios, sliders and segmented controls](doc/showcase/controls.png) | ![Text fields in light appearance, with a secure field and two search fields](doc/showcase/text-fields-light.png) |
| **Controls.** The switch thumb, the checkbox tick and the segment pill are drawn by AppKit. The accessibility tree reports `AXSwitch`, `AXCheckBox`, `AXRadioButton` and `AXSegment` — the real cells, not Flutter semantics. | **Text.** A real `NSTextField`, a real `NSSecureTextField` and two real `NSSearchField`s, so the caret, the selection, dictation, the spell checker and the password manager's AutoFill sheet are the system's. |
| ![A date picker and two wheel pickers in light appearance](doc/showcase/pickers-light.png) | ![A real MKMapView with Apple Maps attribution and points of interest](doc/showcase/map.png) |
| **Pickers, and an honest gap.** The date picker is a real `NSDatePicker`, which knows the user's calendar — Buddhist, Hebrew, Japanese — and the 12-or-24-hour setting without being told. The two drums under it are upstream's painting: AppKit has no wheel picker, and the card says so rather than inventing one. | **Framework views.** `MKMapView` with the system's own tiles, gestures and points of interest, and `WKWebView`, the only web engine either platform will run. The map's annotations are in the accessibility tree as buttons. |

![A cluster of glass buttons and a slider merged into one Liquid Glass shape](doc/showcase/glass.png)

<sub>`CupertinoGlassContainer`: the system only merges glass views that share a
native view tree, and each platform view is its own surface — so the whole
cluster is one view, the panels are placed from measured Flutter rects, and your
widgets are composited on top. iOS 26 and macOS 26; older systems keep a painted
panel each.</sub>

---

* [Why not upstream `cupertino_ui`?](#why-not-upstream-cupertino_ui)
* [Install](#install)
* [Platform support](#platform-support)
* [What "truly native" means here](#what-truly-native-means-here)
* [Nothing is silently dropped](#nothing-is-silently-dropped)
* [Beyond cupertino_ui](#beyond-cupertino_ui)
* [Measured, not assumed](#measured-not-assumed)
* [Parity is tested, not claimed](#parity-is-tested-not-claimed)
* [The bridge is typed end to end](#the-bridge-is-typed-end-to-end)
* [Turning it off](#turning-it-off)
* [What is not here, and why](#what-is-not-here-and-why)
* [Known open problems](#known-open-problems)
* [The showcase app](#the-showcase-app)
* [Example app](#example-app)
* [Licence](#licence)

## Why not upstream `cupertino_ui`?

Upstream is a good package, and this one is built from its source. The whole
difference is a single decision taken in a different place: **where iOS or
macOS ships the control, upstream draws a copy of it and this package embeds
the original.** Every row below follows from that, and every row is something
you can check in this repository rather than a claim about quality.

| | `cupertino_ui` 1.1.7 | `cupertino_ui_alt` |
|---|---|---|
| **What a `CupertinoSwitch` is** | A `ToggleablePainter` drawing a switch onto a canvas ([`lib/src/switch.dart`](lib/src/switch.dart), `_SwitchPainter`) | `UISwitch` on iOS, `NSSwitch` on macOS |
| **Where the metrics come from** | Constants in Dart, matched to a release of iOS | Read from the running OS through a synchronous FFI bridge, during `build()` |
| **Alerts and action sheets** | A Flutter route that looks like one | `UIAlertController` and `NSAlert`, presented by the system |
| **Share, colour, photo and file pickers** | No widget | `UIActivityViewController` / `NSSharingServicePicker`, `UIColorPickerViewController` / `NSColorPanel`, `PHPickerViewController`, `UIDocumentPickerViewController` / `NSOpenPanel` |
| **Framework views** | No widget | `WKWebView` and `MKMapView`, embedded as platform views |
| **Controls upstream has no widget for** | — | 20, including the stepper, page control, token field, combo box, combo button, colour well, level indicator, path control, scrubber and calendar view |
| **macOS** | The iOS idiom, painted | AppKit: `NSSwitch`, `NSButton` checkboxes and radios, `NSMenu`, `NSBox`, `NSPathControl`, `NSTokenField`, `NSScrubber`, the real sidebar material |
| **Accessibility** | Flutter semantics that describe a switch | The platform's own tree: `AXSwitch`, `AXCheckBox`, `AXSegment`, `AXSecureTextField`, `AXTextAttachment` |
| **Text editing** | Flutter's editing stack, styled as Cupertino | The system field's: the edit menu, dictation, the magnifier, handwriting, the spell checker, AutoFill |
| **SF Symbols** | `cupertino_icons`, a font frozen at SF Symbols 1.0 (2019) | The OS draws the symbol, at every weight and optical size, for every symbol Apple has shipped since |
| **Liquid Glass (iOS 26 / macOS 26)** | Has to be redrawn, release by release | Arrives with the SDK: a `UITabBar` and a `UIButton` adopt it themselves |
| **When the system control is missing** | — | Upstream's painting, per instance, with the reason readable at runtime from `describeFallback` |
| **Public API** | — | Identical: 7828 declarations compared against 1.1.7 by `tool/api_parity.dart` |
| **Upstream's test suite** | Passes | Passes — all 1964 of them, forked verbatim with no assertion weakened, plus 494 of this package's own |

The last two rows are the point of the whole exercise. This is not a
"native-looking" alternative with its own API to learn and its own bugs to file
against: it is upstream's source, upstream's tests and upstream's API, with the
drawing swapped for the thing being drawn. The code does not change, because
there is nothing in it to change —

```dart
CupertinoSwitch(value: on, onChanged: (bool v) => setState(() => on = v))
```

— and that line is a painted switch on Android, a `UISwitch` on an iPhone and
an `NSSwitch` on a Mac.

### When upstream is the better choice

* You ship to Android, the web or desktop Linux/Windows and want one painted
  look everywhere. Native rendering is off on those platforms here, so you
  would be carrying a plugin for nothing.
* You need the control to look identical across iOS versions. A `UISwitch`
  follows the OS; a painted switch does not, and that stability is sometimes
  what a design system wants.
* You golden-test your widgets against images of Cupertino controls. Goldens
  still pass here — `flutter test` always takes the painted path — but a
  platform view does not render into a screenshot taken by Flutter, so
  integration-level image tests need the real device's screen.

## Install

The package is at version `0.2.0-dev` (`pubspec.yaml`) and lives in this
repository:

```yaml
dependencies:
  cupertino_ui_alt:
    git:
      url: https://github.com/AdamMusa/cupertino_ui_alt.git
```

Then change the import. There is nothing else to configure: native rendering is
on by default on iOS and macOS, and off everywhere else.

### Requirements

| | |
|---|---|
| Flutter | `>=3.47.0` (`pubspec.yaml`; `.fvmrc` pins 3.47.7) |
| Dart SDK | `^3.13.0` |
| iOS | 15.0 (`ios/cupertino_ui_alt.podspec`) |
| macOS | 11.0 (`macos/cupertino_ui_alt.podspec`) |

The Flutter and Dart floors are upstream 1.1.7's own. The iOS and macOS floors
are the plugin's: `UIButton.Configuration` and SF Symbols on AppKit.

Four embedded controls need a system newer than that floor: `UICalendarView`
(iOS 16), `UIPasteControl` (iOS 16), `UIContentUnavailableView` (iOS 17) and
`NSComboButton` (macOS 13). Each records its minimum in
`CupertinoNativeControl`, and on a machine that cannot run it the widget falls
back exactly as any other unsupported configuration does.

### macOS: add the network entitlement before using the web or map view

**A sandboxed macOS app needs `com.apple.security.network.client`, or
`CupertinoWebView` loads nothing and `CupertinoMapView` draws no tiles.** A
Flutter macOS app is sandboxed by default and the template does not grant this,
so it is the common case rather than an edge one — the example app in this
repository included, since its macOS runner is generated rather than committed.

```xml
<!-- macos/Runner/DebugProfile.entitlements and Release.entitlements -->
<key>com.apple.security.network.client</key>
<true/>
```

For the map that is what you would expect. For the web view the failure is
silent, and measured on macOS 27.0.1 it looks like this: no navigation event
arrives at all — not `onNavigationStarted`, not `onNavigationFinished`, and
**not `onNavigationFailed`** — `onProgress` stops at 0.1, and
`evaluateJavaScript` fails with an unsupported-result-type error that points
nowhere near the cause. It applies to `CupertinoWebView.html` too, which is the
counter-intuitive part: `WKWebView` renders in a separate Web Content process,
and without the entitlement that process cannot be reached, so a page built
entirely from a string in your own binary does not load either.

## Platform support

| Platform | What renders |
|---|---|
| iOS 15+ | 28 of the 39 entries in `CupertinoNativeControl` as real UIKit views |
| macOS 11+ | 31 of the 39 as real AppKit views |
| Android, web, Linux, Windows | upstream's painted implementation, unchanged |
| `flutter test` | upstream's painted implementation, unchanged |

The two platform sets are in
[`lib/src/native/native_backend.dart`](lib/src/native/native_backend.dart) as
`_iosControls` and `_macOSControls`, and
`CupertinoNativeBackend.supportedControls` is the runtime answer.

The asymmetry between them is deliberate and recorded per entry in
`CupertinoNativeControl`:

* **No bottom tab bar on macOS.** A Mac app puts that navigation in a toolbar
  or a sidebar, so AppKit has no control to embed and `CupertinoTabBar` stays
  painted there. `CupertinoToolbar` is iOS-only for the mirror-image reason: a
  Mac's toolbar is `NSToolbar`, which belongs to a window rather than a view
  and cannot be embedded in one.
* **No checkbox and no radio control in UIKit.** iOS expresses both as a
  checkmark in a list row, so `CupertinoCheckbox` and `CupertinoRadio` keep
  upstream's painting on iOS. Dressing a `UIButton` up with a checkmark image
  would be a Flutter-painted checkbox wearing a native class name.
* **No wheel picker and no countdown timer in AppKit**, so `CupertinoPicker`
  and `CupertinoTimerPicker` are iOS-only.
* **No page control in AppKit**, because a Mac does not page through content
  with dots.

An em dash in the tables below always means that: the platform has no such
control, so upstream's painter is kept rather than an imitation invented.

## What "truly native" means here

### The widget is the system's class

| Widget | iOS | macOS |
|---|---|---|
| `CupertinoSwitch` | `UISwitch` | `NSSwitch` |
| `CupertinoSlider` | `UISlider` | `NSSlider` |
| `CupertinoButton` | `UIButton` | `NSButton` |
| `CupertinoActivityIndicator` | `UIActivityIndicatorView` | `NSProgressIndicator` (spinning) |
| `CupertinoLinearActivityIndicator` | `UIProgressView` | `NSProgressIndicator` (bar) |
| `CupertinoCheckbox` | — | `NSButton` (`.switch`) |
| `CupertinoRadio` | — | `NSButton` (`.radio`), appearance only |
| `CupertinoIcon` | `UIImageView` (SF Symbol) | `NSImageView` (SF Symbol) |
| `CupertinoTabBar` | `UITabBar` | — |
| `CupertinoDatePicker` | `UIDatePicker` | `NSDatePicker` |
| `CupertinoTimerPicker` (`hm`) | `UIDatePicker` (`.countDownTimer`) | — |
| `CupertinoPicker` | `UIPickerView` | — |
| `CupertinoSegmentedControl` | `UISegmentedControl` | `NSSegmentedControl` |
| `CupertinoSlidingSegmentedControl` | `UISegmentedControl` | `NSSegmentedControl` |
| `CupertinoTextField` (single-line) | `UITextField` | `NSTextField` |
| `CupertinoTextField` (`maxLines != 1`) | `UITextView` | `NSTextView` in `NSScrollView` |
| `CupertinoSearchTextField` | `UISearchTextField` | `NSSearchField` |
| `CupertinoNavigationBar` backdrop | `UIVisualEffectView` / `UIGlassEffect` | `NSVisualEffectView` / `NSGlassEffectView` |
| `CupertinoAlertDialog` | `UIAlertController` | `NSAlert` |
| `CupertinoActionSheet` | `UIAlertController` (`.actionSheet`) | `NSAlert` |
| `CupertinoMenuAnchor` | — | `NSMenu` |

Because the controls are the system's, they follow the system forward. Built
against the iOS 26 / macOS 26 SDK or later, the tab bar is the floating Liquid
Glass bar and the buttons get the glass treatment — none of which this package
draws, asks for, or had to be updated to support. Nothing here turns it on
either: a `UITabBar`, a `UIButton` and a `UIAlertController` adopt the new
design by themselves when the app is built against that SDK. Declining it is
the `UIDesignRequiresCompatibility` key in the app's `Info.plist`, which is the
app's call; this package sets no such key either way.

### A multiline field is a different control, not a different widget

`CupertinoTextField(maxLines: 5)` renders a real `UITextView` on iOS and a real
`NSTextView` in an `NSScrollView` on macOS. **There is no new widget and no
code change** — `maxLines != 1` is simply which system control goes behind the
same upstream API, decided on the Dart side. A search field stays single-line,
because `UISearchTextField` and `NSSearchField` are both text fields and there
is no multiline form to route to.

In both cases the system control owns the editing: the caret, the selection,
the keyboard, the edit menu, dictation, the magnifier, handwriting and the
password manager's AutoFill sheet. The `TextEditingController` and the
`FocusNode` stay exactly what they are upstream, and the `FocusNode` is
attached to a real `Focus` — so `focusNode.requestFocus()` makes the system
field first responder, `FocusScope` and `Tab` traversal reach it, and a native
field being tapped is reported back into Flutter's focus (#75).

The one thing this package draws itself is the placeholder, because neither
class has one. That is measured rather than assumed: `UITextView` has no
placeholder at all, and `NSTextView` *responds* to `placeholderString` at
runtime while the compiler rejects it — private API, so not that route. Each
platform adds a label subview pinned to the text container's own origin, which
is why the container metrics come into the position. Measured on iOS 18.0 and
27.0, `UITextView`'s `textContainerInset` is `(8, 0, 8, 0)` and its
`lineFragmentPadding` is `5`; on `NSTextView` the inset is `(0, 0)` and the
padding is still `5`. Neither is zero, and a placeholder placed at the view's
own origin would be in the wrong place.

### The modals are the system's, not a drawing of one

`CupertinoAlertDialog`, `CupertinoActionSheet` and — on macOS —
`CupertinoMenuAnchor` are **presented** rather than embedded. They are not
platform views, so they do not appear in
`CupertinoNativeBackend.supportedControls`. The Flutter route stays in the tree
with nothing to draw, which is what keeps each action's own callback, and the
`Navigator.pop` almost all of them make, working unchanged while the system
draws the modal and dims behind it.

`CupertinoPopUpButton` is the one place UIKit will hand this package a system
*menu*. UIKit cannot pop a menu up at a rectangle — a `UIMenu` belongs to a
button or a context-menu interaction, never to a region — which is why
`CupertinoMenuAnchor` keeps its painted menu on iOS. But a menu belongs to a
*control*, and a `UIButton` with `showsMenuAsPrimaryAction` presents a genuine
`UIMenu`, SF Symbols and selection checkmark included.

Two platform facts worth knowing before they look like bugs. From **iOS 26** an
action sheet presented with no anchor is centred and keeps its Cancel button
rather than rising from the bottom edge; that is UIKit's own change, and
`showCupertinoModalPopup` has no anchor to offer it. And upstream's painted
`CupertinoMenuDivider` is 8pt tall by design, with colours upstream measured on
the iOS 18.5 simulator — so on iOS 26 it is the one piece of the showcase that
still looks like the previous design, because it is the one piece iOS is not
drawing.

### The bridge reads the system synchronously, during `build()`

`CupertinoNativeSystem` reads system traits over `dart:ffi`, with no
`MethodChannel` round trip:

```dart
CupertinoNativeSystem.accentColor;                 // Flutter exposes no equivalent
CupertinoNativeSystem.isIncreaseContrastEnabled;   // nor this
CupertinoNativeSystem.isSystemDarkMode;            // the system's, not the app's
CupertinoNativeSystem.isReduceMotionEnabled;
CupertinoNativeSystem.isReduceTransparencyEnabled;
CupertinoNativeSystem.textScaleFactor;
CupertinoNativeSystem.systemBarHeight(CupertinoSystemBar.toolbar);
CupertinoNativeSystem.tabBarHeight(bottomInset: 34.0);
CupertinoNativeSystem.triggerHaptic(CupertinoHapticStyle.medium);
```

**Why FFI and not a channel:** every one of these is consulted inside `build`.
You cannot await in `build`, and a one-frame-late accent colour or bar height is
a visible flicker — or, in the version-gating case, the difference between
falling back and rendering an empty platform view. So the plugin exports a
small C ABI (`ios/Classes/include/cupertino_ui_alt/cupertino_ui_alt.h`) and
`NativeBindings` resolves it from `DynamicLibrary.process()`; both platforms
link the plugin's Swift statically into the host binary, so there is no library
to open. Rendering never goes through here — that is what the platform views
are for.

Every lookup is tolerant. If the plugin's native side is not linked in — an
unregistered plugin, a `flutter test` run, a platform with no backend — every
member returns null or does nothing rather than throwing, so code that reads
these runs unchanged in tests and on Android.

`CupertinoNativeBackend.supportedControls` is built on top of that read:
`NativeBindings.osVersion` is the *running* system's version, not the SDK the
app was built against, and a control that needs a version it cannot confirm is
filtered out rather than guessed at.

### The materials are asked for by name

The one place this package constructs a material is the bar backdrop, where
upstream draws a `BackdropFilter`: `UIGlassEffect` / `NSGlassEffectView` behind
`CupertinoNavigationBar` and `CupertinoTabBar`, both behind an `#available`
gate, both asking the OS for its material rather than drawing one. AppKit names
its older materials by role rather than by thickness, which is the better fit,
so `CupertinoNativeMaterial.sidebar` really is `NSVisualEffectView.Material`'s
sidebar material.

`CupertinoPopupSurface` — the panel under a menu, a dialog and an action sheet —
gets the same substitution, and there it is a correctness fix rather than a
saving. A `BackdropFilter` filters the Flutter scene painted behind it, and an
embedded system control is not in that scene: it is composited into a `UIView`
of its own, with the Flutter content around it in sibling layers. So over a page
that embeds native controls the filter has almost nothing to read, and the menu
comes up as a flat tint you can read the page through. A `UIVisualEffectView`
blurs its *UIKit* backdrop, which is exactly those layers.

### The icons are real SF Symbols

`package:cupertino_icons` ships a font whose glyphs were traced from SF Symbols
1.0 in 2019 and have not changed since. iOS and macOS can draw the real symbols
themselves, redrawn in every release and rendered at the exact point size
rather than scaled.

`CupertinoIcon` takes the same arguments as `Icon` and lays out identically:

```dart
CupertinoIcon(CupertinoIcons.share);           // square.and.arrow.up, drawn by the OS
CupertinoIcon.symbol('wand.and.stars');        // any symbol the OS knows
CupertinoIcon.symbol('brain.head.profile', fallback: CupertinoIcons.question_circle);
```

1219 of the 1234 distinct glyphs `CupertinoIcons` names resolve to a symbol:
1046 matched against the host Mac's SF Symbols catalogue by name and 173 from a
hand-written alias table. The mapping is generated, not written —
`tool/gen_sf_symbols.dart` reads the catalogue off the host Mac, matches it
against `lib/src/icons.dart`, and fails rather than ship an alias the catalogue
does not have. The remaining 15 — `bluetooth` is a logo Apple never drew as a
symbol — keep the font glyph, and the generator names every one of them when it
runs. `CupertinoSfSymbols.nameFor`, `.has` and `.names` expose the table, which
is what an icon picker needs.

### The accessibility tree is the platform's

A painted control publishes Flutter's semantics; an embedded one publishes
UIKit's or AppKit's own accessibility element, with the role, traits and actions
the class ships with. One deliberate exception is documented in the source: a
`UISearchBar` publishes an element for each of the field, the cancel button and
the scope bar, so this package wraps it in no `Semantics` of its own — doing so
would flatten three elements into one wrong one.

## Nothing is silently dropped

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

This is the per-instance fallback contract, and it is the centre of the
package. `CupertinoNativeBackend.shouldRenderNatively` takes a nullable
`fallback` string and returns false whenever it is non-null;
`CupertinoNativeBackend.describeFallback` builds that string from a map of
reason to whether the reason applies; and each backend under
[`lib/src/native/backends/`](lib/src/native/backends/) has a static
`fallbackReason` that lists its own. The strings are for a human and for that
null test — they are not parseable back, and the documentation on
`describeFallback` says so and is pinned by a test.

The fallbacks are narrow. An icon beside a label inside a `CupertinoButton` is
**not** one of them: a `Row` of an SF Symbol and a `Text` becomes the button's
own image and title, laid out by `UIButton`/`NSButton`.

A few reasons are platform-specific, because the two frameworks are not equally
expressive. The same widget can therefore be a system control on an iPhone and
a painted one on a Mac:

```dart
// A real UISwitch on iOS, which has onTintColor and thumbTintColor.
// Flutter-painted on macOS, because NSSwitch draws in the user's system
// accent colour and takes no colour of its own.
CupertinoSwitch(value: on, onChanged: onChanged, thumbColor: CupertinoColors.systemPink)
```

The other AppKit-only reasons are `CupertinoStepper(continuous: false)`, a
`CupertinoDatePicker` with a `minuteInterval`, and an icon on a
`CupertinoPopUpButton` that is not a pull-down.

Note what the switch example implies: an app that sets
`CupertinoThemeData.applyThemeToAll` gives every switch a track colour without
naming one, so on macOS every switch in that app keeps the painter. That is the
correct answer — the app asked for its own colour and a Mac switch cannot give
it — but it is worth knowing before wondering why the Mac build looks less
native than the iPhone one.

### Where the box comes from

Everywhere a widget has both halves, the Flutter-painted subtree is **laid out
and not painted**, and the system control fills the box that produces. That is
`NativeMeasuredView`: `sizedBy` goes through layout exactly as it does
upstream, which fixes the size, and `RenderOpacity` skips painting it entirely
at zero alpha — no raster work, no composited layer. So swapping one half for
the other never moves anything else on screen, and the size still comes from
upstream's own padding, text styles and ambient text scaler rather than from a
metric copied onto the native side.

## Beyond `cupertino_ui`

`cupertino_ui` has no widget for any of the following. Every one of them is in
the export block at the end of
[`lib/cupertino_ui_alt.dart`](lib/cupertino_ui_alt.dart), which is the complete
list of this package's additions to upstream's API surface.

### Twenty embedded controls

| Widget | iOS | macOS |
|---|---|---|
| `CupertinoStepper` | `UIStepper` | `NSStepper` |
| `CupertinoColorWell` | `UIColorWell` | `NSColorWell` |
| `CupertinoPopUpButton` | `UIButton` + `UIMenu` | `NSPopUpButton` |
| `CupertinoIcon` | SF Symbol | SF Symbol |
| `CupertinoCalendarView` | `UICalendarView` (iOS 16+) | `NSDatePicker` (calendar style) |
| `CupertinoPageControl` | `UIPageControl` | — |
| `CupertinoToolbar` | `UIToolbar` | — |
| `CupertinoKeyboardAccessory` | `UIToolbar` as `inputAccessoryView` | — |
| `CupertinoSearchBar` | `UISearchBar` | — |
| `CupertinoPasteButton` | `UIPasteControl` (iOS 16+) | — |
| `CupertinoContentUnavailableView` | `UIContentUnavailableView` (iOS 17+) | — |
| `CupertinoComboButton` | — (composed) | `NSComboButton` (macOS 13+) |
| `CupertinoComboBox` | — (composed) | `NSComboBox` |
| `CupertinoTokenField` | — (composed) | `NSTokenField` |
| `CupertinoPathControl` | — (composed) | `NSPathControl` |
| `CupertinoLevelIndicator` | — (composed) | `NSLevelIndicator` |
| `CupertinoBox` | — (painted) | `NSBox` |
| `CupertinoHelpButton` | — (painted) | `NSButton` (help bezel) |
| `CupertinoDisclosureButton` | — (painted) | `NSButton` (disclosure bezel) |
| `CupertinoScrubber` | — (composed) | `NSScrubber` |

The macOS-only eight at the bottom are not iOS work outstanding. There is no
`UIComboBox`, no token field, no path control, no level indicator, no grouping
box, no help button, no disclosure control and no scrubber: an iPhone picks from a sheet
rather than a drop-down attached to a field, addresses a file through a
document picker rather than a clickable path, shows a level with a progress
view, groups controls in an inset list section rather than in a titled frame,
puts help in a navigation bar item, expands a row in place, and flicks through a
row of choices with a scroll view rather than a scrubber. So on iOS — and
on Android, the web and Linux — these eight are this package's own
implementation *always*, which makes that
implementation the control rather than a fallback, and it is the one the test
suite covers. Each is still shaped by the real class:
`CupertinoLevelIndicator`'s scale runs 0 to 5 by default because
`NSLevelIndicator.maxValue` does, and its `discreteCapacity` and `rating` styles
read that range as a count, so a percentage gauge says `max: 100` and a rating
out of five says nothing.

The help button and the disclosure control are both an `NSButton` wearing a
bezel style — `NSBezelStyleHelpButton` and `NSBezelStyleDisclosure` — which is
why neither needs a SwiftUI host, and is the correction that came out of #99.
Both ignore their title: measured, each reports the same intrinsic size for a
title of 0, 1, 8 and 40 characters, so what the widget takes is an
accessibility label and the size is the system's — 24 points for the help
button, a flat 13 for the bare chevron, and 24 for the bezeled one. The chevron
turns under the click rather than a frame later, because AppKit flips the state
itself and the push that follows finds the control already there.

`CupertinoScrubber` is the one data-source-driven control here, and the reason
it is here while `NSTableView` and `NSOutlineView` are not. Both ask a delegate
for the view at an index, and a view written in Dart does not exist as far as
AppKit is concerned — but a table row holds anything, where a scrubber item is
one of exactly two shipped classes: `NSScrubberTextItemView`, whose whole
content is a string, and `NSScrubberImageItemView`, whose whole content is an
image. Both measured as `NSScrubberArrangedView` subclasses carrying nothing
else. So `CupertinoScrubberItem`'s two fields are not a reduction of the
control's vocabulary, they are the whole of it, and the data-source shape is no
obstacle. Three measured facts shape the backend: `reloadData()` clears
`selectedIndex` to -1, so the selection is always written after a reload;
writing `selectedIndex` sends no delegate message, so an echo cannot loop; and
an out-of-range index is accepted verbatim — 99 on a five-item scrubber stays
99 — so it is clamped. One default is this package's own and declared as such:
a fresh `NSScrubber` has nil for both selection styles and marks the selection
in no way at all, which suits the Touch Bar and reads as broken in a widget.
The declared default is the ring and not the fill, because only the ring
survives a window: on screen, a row asking for
`NSScrubberSelectionStyle.roundedBackground` and nothing else marked the
selected item in no way at all, floating selection views or not, while the same
row with `outlineOverlay` drew the ring.

Two more Touch Bar defaults are overridden rather than passed through, and both
were found by looking at the running app rather than by testing. A scrubber
pins itself to the Touch Bar's appearance — `effectiveAppearance` is
`NSAppearanceNameFunctionRow` inside an ordinary aqua window — so every system
colour it resolves comes from that palette; and `NSScrubberTextItemView`'s
label is `alternateSelectedControlTextColor`, which is pure white under Aqua,
Dark Aqua and Function Row alike. Together those two render a text scrubber
white-on-white in a light window: laid out, hit-testable, and completely
unreadable. The backend pins the appearance to the window's and gives the label
`labelColor`. Separately, the image item view enlarges a 16-point SF Symbol to
the item's full width and clips it, so the backend asks for
`scaleProportionallyDown` instead.

Their two styles also do not point the same way, which is worth knowing before
it looks like a bug. Read pixel by pixel from a button in a real window,
`NSBezelStyleDisclosure` points right when collapsed and down when expanded,
the way a sidebar's triangle turns, while `NSBezelStylePushDisclosure` — the
"show more / show less" button — points down when collapsed and up when
expanded. The painted versions follow each, and a test holds them apart.

`CupertinoBox` is the Mac's grouping box — the titled frame a System Settings
pane is built out of, and what SwiftUI calls a `GroupBox`. It is also the one
embedded control here that is drawn *behind* what it holds rather than around
it, because a platform view cannot be the parent of a Flutter subtree: the
`NSBox` fills the widget and the child is padded into the content area a real
subview would have been given. How much padding that is comes from the box
itself, and it is nine numbers rather than one — see
[Measured, not assumed](#measured-not-assumed).

```dart
CupertinoLevelIndicator(
  style: CupertinoLevelIndicatorStyle.rating,
  value: 4,
)

CupertinoStepper(
  value: quantity,
  onChanged: (double next) => setState(() => quantity = next),
  min: 1,
  max: 10,
)
```

`CupertinoComboButton` is worth a note because the asymmetry is the opposite
way round. A split button is a primary action *and* a menu, and UIKit has no
such control: a `UIButton` can hold a `UIMenu`, but `showsMenuAsPrimaryAction`
is all-or-nothing, so setting it means the primary action never fires. On iOS,
and on macOS 11 and 12, the widget composes the two halves itself and says so,
because a menu-only button would be the control's name without the control's
behaviour.

`CupertinoSearchBar` is the whole bar — the field, the cancel button, the
prompt and the scope bar — where `CupertinoSearchTextField` is the field alone.
AppKit has no equivalent of the bar; a Mac puts an `NSSearchField` in a
toolbar, which is `CupertinoSearchTextField` and `NSToolbar`.

`CupertinoKeyboardAccessory` is the bar above the keyboard, and **the bar above
the keyboard is the responder's, not the layout's**. On iOS it is a real
`UIToolbar` set as the focused `UITextField`'s `inputAccessoryView` — the only
way to reach it from Flutter, and worth more than it sounds: an
`inputAccessoryView` belongs to the responder, so UIKit moves it with the
keyboard, in the keyboard's own animation curve, on the keyboard's own
material. A bar a Flutter app positions above `MediaQuery.viewInsets` arrives a
frame late on every keyboard animation, which is why every Flutter form's
"Done" bar slides. Where there is no `UITextField` to hang it on the bar is
composed instead — a `CupertinoToolbar` pinned above the keyboard in the
nearest `Overlay` — which covers macOS, every non-Apple platform,
`flutter test`, and, the case that matters most on iOS, a field that kept
upstream's painted implementation. `inputFormatters` is on that list and a form
field with an input formatter is extremely ordinary, so a native-only accessory
would have been missing exactly where it is most wanted.

`CupertinoContentUnavailableView` is the system's own empty, loading and
no-results presentation, with UIKit's wording, metrics and symbol rather than
this package's guess at them. The one thing the fallback cannot carry is the
localised strings `UIContentUnavailableConfiguration.search()` holds inside
UIKit, so pass your own `text` where the fallback matters.

`CupertinoPasteButton` embeds a real `UIPasteControl`, which in principle is
the only way to read the pasteboard without the system's "Allow Paste?" banner,
because tapping the control is itself the user's consent. **It does not work
yet**: the tap reaches the control and the paste never reaches Dart. See #47 —
do not depend on this one.

### Four presented system interfaces

| | iOS | macOS |
|---|---|---|
| `CupertinoShareSheet` | `UIActivityViewController` | `NSSharingServicePicker` |
| `CupertinoColorPicker` | `UIColorPickerViewController` | `NSColorPanel` |
| `CupertinoFontPicker` | `UIFontPickerViewController` | `NSFontPanel` |
| `CupertinoFilePicker` | `UIDocumentPickerViewController` | `NSOpenPanel` / `NSSavePanel` |

None of these is embedded — each is *presented* by the application, so none is
a platform view and none appears in the widget tree. And none has a composed
fallback worth the name, which makes them the one place this package breaks its
own rule, deliberately. **A share sheet is the operating system's list of
everything the user has installed that can receive this content**: AirDrop,
Messages, every share extension they have added. A package cannot draw that,
because it cannot know what is installed. A file picker reaches outside the
app's sandbox, which only the system can authorise. The two panels could in
principle be painted, but a `UIColorPickerViewController` carries the system
eyedropper and the user's own saved swatches, and a painted panel would
silently lose both.

So where the system interface is not there, these four **do nothing, visibly**:
no window opens and the call answers null. Null is the documented signal, and it
is distinct from the user cancelling, which answers a result that says so. Ask
`isAvailable(context)` first if the button should be greyed out rather than
dead.

```dart
// Completing. Null means there was no sheet; `completed: false` means the
// user dismissed one. Those are different answers and stay different.
final CupertinoShareResult? result = await CupertinoShareSheet.show(
  context,
  items: <CupertinoShareItem>[
    const CupertinoShareItem.text('Look at this'),
    CupertinoShareItem.link(Uri.parse('https://example.com')),
  ],
);

// Streaming. The handle is how you close what you opened -- and you must, if
// the widget that opened it goes away: the panel belongs to the application,
// not to the call.
final CupertinoColorPickerHandle? picker = CupertinoColorPicker.show(
  context,
  initialColor: color,
  onChanged: (Color next) => setState(() => color = next),
);

final List<String>? files = await CupertinoFilePicker.openFiles(
  context,
  allowsMultiple: true,
  allowedExtensions: const <String>['png', 'pdf'],
);
```

Two of them stream rather than complete, and the reason is structural:
`NSColorPanel` and `NSFontPanel` are shared, app-wide, modeless panels — one
instance per application, not one per call — and they report changes for as long
as they are open. So those two take a callback and hand back a handle, while the
share sheet and the file picker complete with a result like an alert does.

Two more things to know before they look like bugs. **`CupertinoFilePicker.save`
is macOS only**, and not for want of plumbing: nothing on iOS hands an app a
path to write to, so it answers null there however healthy the backend is — ask
`isSaveAvailable`. And **the shared panels leak their configuration**:
`showsAlpha`, the window title and a pinned appearance are the panel's, not the
picker's, and measured, they survive it closing, so a picker that asked for no
alpha slider leaves the next one without it. That is `NSColorPanel`, not a
choice this package made, which is why a null is left alone rather than written
through.

A font selection styles by **family**, never by PostScript name. Flutter
resolves a non-asset `fontFamily` through Core Text's family-name attribute, and
a PostScript name matches nothing there — the text would fall back to the system
font with no error at all. So the exact face the user picked is not reachable
through a `TextStyle`: "Helvetica Neue Condensed Black" is one of fourteen faces
under `Helvetica Neue`, and what crosses is the family plus bold and italic.
`postScriptName` is carried anyway, because it names the face exactly — persist
that, and hand it back as `initialFont`.

### Three framework views

| | iOS | macOS |
|---|---|---|
| `CupertinoWebView` | `WKWebView` | `WKWebView` |
| `CupertinoMapView` | `MKMapView` | `MKMapView` |
| `CupertinoPhotoPicker` | `PHPickerViewController` | `PHPickerViewController` (macOS 13+), else `NSOpenPanel` |

**These are the one place in this package where another plugin may be the
better answer, and it is worth saying so plainly.** Everywhere else the
alternative was `cupertino_ui` painting an imitation and nothing wrapping the
real class. Not here: `webview_flutter` and `image_picker` are flutter.dev's
own, and `image_picker` already *is* a `PHPickerViewController` underneath.

So the API of each is deliberately small. They are here so that an app already
using this package can drop a page, a map or a photo chooser in without taking
another dependency — not as a replacement for the plugins that do this
properly. Each class doc names the plugin to reach for, and these are the
limits:

* `CupertinoWebView` loads a URL or an HTML string, reports navigation and
  progress, evaluates JavaScript, and goes back and forward. It has **no**
  JavaScript message channels, no cookie or website-data store, no scheme
  handlers, no downloads, no content-blocking rules and no navigation-policy
  delegate. Any of those means `webview_flutter`.
* `CupertinoMapView` takes a region, a map type and point annotations, and
  reports taps and the settled region. It has **no** overlays, polylines,
  clustering, custom annotation views or directions.
* `CupertinoPhotoPicker` asks for photos and hands back file paths. Worth
  knowing: it needs **no photo-library permission at all**, because
  `PHPickerViewController` runs out of process and returns only what the user
  picked, so an app using it needs no `NSPhotoLibraryUsageDescription`. That is
  the whole reason it replaced `UIImagePickerController`. The real picker is on
  macOS from 13; below that this package substitutes an `NSOpenPanel` filtered
  to image and movie types, which browses the file system rather than the photo
  library — the one version range where that caveat applies.

These three differ from every other widget here in having **no composed form**.
A web view is a rendering engine and a map is Apple's tile data; neither is a
drawing a package can approximate, so on a platform without the native backend
these do not fall back — they say so instead. And because there is no
Flutter-painted widget to measure, there is nothing to size the box from: these
take the box the caller gives them, and want a bounded one.

### And a drawer

`CupertinoDrawer` and `CupertinoDrawerScaffold` are the one structural
addition: a sidebar in a real system material, overlaid with an edge-drag and a
scrim on a narrow window, and placed beside the content on a wide one — which
is what `UISplitViewController` does.

## Measured, not assumed

This is the discipline the rest of the package is built on, and it is worth its
own section: **no system metric is written down here if the system can be
asked for it.**

### Why a bar's height is asked for and not hardcoded

`CupertinoNativeSystem.systemBarHeight` exists because a hardcoded system
metric goes stale. iOS 26 took the standard `UIToolbar` from 44 points to 48,
and `UINavigationBar` from 44 to 54. This package had `44` in it, so on iOS 26
and later it painted a 44-point box and handed a real `UIToolbar` that box to
fill — four points of a system control squeezed, on every toolbar in the
package. That was #78.

So nothing here pins a number UIKit can change. The composed bar — which is
also the *measure* the native bar fills — sizes itself from what a `UIToolbar`
says it wants, on the runtime the app is actually running on. Where there is no
`UIToolbar` to ask (macOS, Android, the web, `flutter test`) the answer is null
and the fallback is `kMinInteractiveDimensionCupertino`, which is the right
number for a bar Flutter paints with no system control behind it.

The reading is cached on the native side. None of those three bars was measured
to move with Dynamic Type: `UIToolbar` held 48, `UITabBar` 83 and
`UINavigationBar` 54 from `.small` to `.accessibilityExtraExtraExtraLarge`,
across iOS 17.4 to 27.0 on both idioms. `UISearchBar` *does* move, which is why
it is not in that enum — see [Known open problems](#known-open-problems).

### The tab bar, where asking the bar is not enough

`UITabBar` needed more than a fresher number, and the shape of the fix is
unusual enough to be worth stating.

Upstream reserves `height + bottomInset` for a tab bar — 50 points plus the
bottom safe area. That was within a point of what UIKit wanted for years. It is
not any more, and neither half of it survives. Measured on iOS 18.0 and 27.0 on
both idioms, with the inset supplied through `additionalSafeAreaInsets`:

| runtime, idiom | inset 0 | 20 | 25 | 34 | 44 |
| --- | --- | --- | --- | --- | --- |
| 18.0 iPhone | 49 | 69 | 74 | 83 | 93 |
| 18.0 iPad | 50 | 50 | 50 | 50 | 50 |
| 27.0 iPhone | 83 | 83 | 83 | 83 | 93 |
| 27.0 iPad | 64 | 64 | 64 | 64 | 64 |

Three rules, not one. iPhone through iOS 18 adds the inset to a base of 49.
iPhone from iOS 26 adds it to the same 49 but will not take an inset below 34 —
which is where the familiar flat 83 comes from, and why 44 still moves it to 93.
iPad ignores the inset altogether, at 50 and then 64. So `50 + inset` was
33 points short anywhere the inset was 0, and 6 to 11 points over on an iPad.

The catch is that none of that can be read off a bar on its own.
`additionalSafeAreaInsets` has **no effect** on a view controller whose view is
not in a window: a detached one reports its base height for every inset. So
`CupertinoNativeSystem.tabBarHeight` borrows the app's own key window, puts a
real `UITabBarController` in it behind a transparent host view, asks UIKit, and
takes the host away again. Nothing is drawn, nothing of the app's own hierarchy
is touched, the reading is cached per inset, and the rules above stay UIKit's
rather than becoming three version checks here that are right until the next
release. That was #82.

`CupertinoTabBar.height` is still upstream's API, and a caller who sets it is
still obeyed: only the default is replaced. `CupertinoTabScaffold` asks the same
function, so the content it insets stops exactly where the bar starts.

### A control that reports its own size

`UISearchBar` is the one control here whose box Flutter cannot work out on its
own, because it does not shrink: given less height than its `sizeThatFits` asks
for, it lays the scope bar out below its own full height anyway and leaves the
segmented control inside it at zero alpha — so a bar measured a few points
short loses its scope bar outright rather than drawing a smaller one. The
measured intrinsic height moved from 56.0 through iOS 18 to 64.0 from iOS 26.0.

So the bar measures itself on the native side and reports the height it needs,
and the Dart side takes it as a **floor**, not a height: the composed bar still
fixes the box, and this only stops the box being shorter than the system bar
can live in.

### And a few more measurements that shaped an API

* `CupertinoCalendarView` renders `UICalendarView` on iOS 16 and up, and
  `NSDatePicker` in its calendar style on macOS at its measured intrinsic size
  of 138.5 × 148. A counterpart is not an equivalent, and the class doc says
  so: the AppKit side has no decorations and no multi-date selection, and
  `tintColor` is inert there — `NSDatePicker` responds to neither
  `setTintColor:` nor `setContentTintColor:`, and setting the key raises
  `NSUnknownKeyException`, while `textColor`, which *is* settable, changes
  nothing in this style (rendered twice, once untouched and once with
  `textColor` set to `systemPink`, the two bitmaps differ in zero pixels). A
  null selection is an iOS-only state too, because `NSDatePicker.dateValue` is
  a non-optional `Date` and a fresh picker sits on 2001-01-01, the Cocoa
  reference date, so "leave it alone" would open on a month twenty-five years
  ago. The macOS side shows today instead, without reporting a selection it was
  not given.
* The day crossing the channel for a calendar is a **day number**, not a
  timestamp: a calendar selects a day, and a timestamp would force every hop to
  pick a time of day and a zone. Worth knowing because the obvious conversion
  is wrong — `difference(epoch).inDays` is off by one for every date inside
  daylight saving, since the difference is an hour short of a whole number of
  days and integer division truncates down.
* The painted calendar fallback always starts its week on **Sunday**. The first
  day of the week is CLDR data, `CupertinoLocalizations` does not publish it,
  and `intl`'s locale data throws until an app has called
  `initializeDateFormatting`, which an app using this package may never do. The
  native calendars start the week where the system does.
* An `NSBox`'s content inset is read from a real box rather than written down,
  for the same reason the bar heights are. Measured on macOS 27, for every box
  size from 60 × 40 to 900 × 700 and every title from the empty string to 65
  characters, a primary box insets its content by 5 points on every edge and
  moves the title's edge to 17 to make a band — 10 for `belowTop` and
  `aboveBottom` — while a custom box is a flat 6 and makes no room for a title
  at all, so a titled custom box draws over its own content. That is AppKit's
  behaviour, reported rather than corrected. The inset does move with
  `titleFont` (9 points gives a 14-point band, 11 gives 17, 36 gives 46), which
  is why `CupertinoBox` exposes neither `titleFont` nor `contentViewMargins`:
  an inset the caller can change is one this package would have to re-measure
  every rebuild to keep the painted path in step.
* Smart quotes and dashes on a text view are **carried from the caller, not
  decided here**. Upstream defaults `smartQuotesType` and `smartDashesType` to
  enabled, so a text view that turned them off because plain text "ought" to be
  straight would quietly disagree with the same widget at `maxLines: 1`.

## Parity is tested, not claimed

Two mechanisms hold the fork to upstream, and both run locally.

**The API surface is compared declaration by declaration.**
`tool/api_parity.dart` parses this package's `lib/src` and a pristine upstream
1.1.7 under `.upstream/`, extracts every public declaration with its parameters
and defaults as written, and diffs the two:

```
$ dart tool/api_parity.dart
API parity with cupertino_ui-1.1.7.txt: 7828 declarations, no unexplained divergence.
```

Every deliberate difference needs an entry in `kAllowedDivergences` with a
reason, and the list is deliberately short: seven entries covering three real
changes, all of them about `barrierColor` becoming a getter so a modal route
can report a transparent barrier while the system dims behind its own modal,
and about `CupertinoTabBar`'s default border being hoisted to a named constant
so the native path can tell a caller's border from upstream's. Both are pinned
by value, not just by text, in `test/api_parity_test.dart`.

**Upstream's own test suite is the behavioural harness.** `test/` is forked
verbatim with only the import path rewritten. No assertion is weakened,
skipped or deleted.

```
$ flutter analyze lib test example   ->  No issues found!
$ flutter test                       ->  2458 passed, 6 skipped, 0 failed
```

1964 of those are upstream's. The other 494 — `test/native/` plus
`test/api_parity_test.dart` — are this package's own, and they cover what
upstream's cannot see: upstream's suite runs with the native backend off, so it
tests the Flutter-painted half of every widget and never reaches the other one.
This package's own tests reach it — the widgets upstream has no test to lend,
the typed platform channel, the fallback decisions themselves, what a widget
tree reduces to on the wire, and the version gate. All six remaining skips are
upstream's own platform-conditional ones; the package's own suite skips
nothing.

This works because the native backend is **off under `flutter test`**: platform
views do not composite in the widget tester, so tests exercise the forked Dart
implementation. See [`test/README.md`](test/README.md), which also explains why
goldens are not verified locally.

If a widget's behaviour ever diverges from upstream Cupertino, upstream's tests
say so. If a native control quietly drops a property the painted one honours,
the package's own do.

**The fork itself is small and listed.** 19 of the 54 files under `lib/src/`
carry an edit — in almost every case a single guarded early return at the top
of `build()` that delegates to the native backend. The other 35 are upstream
byte-for-byte apart from the mechanical import rewrite.
[`UPSTREAM.md`](UPSTREAM.md) lists them with what each edit is.

## The bridge is typed end to end

There is no string anywhere between a Cupertino widget and the UIKit or AppKit
control under it. One Pigeon schema,
[`pigeons/cupertino_native.dart`](pigeons/cupertino_native.dart) — 3494 lines,
40 `@HostApi` and 31 `@FlutterApi` declarations and 39 enums — generates both
sides: a
properties struct per control, real enums instead of `"actionSheet"` and
`"ultraThin"`, and a host/flutter pair bound to each platform view's own id. A
Swift view registers *itself* as the implementation of its own generated
protocol, so a message arriving on a switch's channel arrives at a
`NativeSwitchView` by construction — there is no view registry and no downcast
on the message path.

What that replaced was a `Map<String, Object?>` of string keys written in Dart
and read in Swift, with nothing checking the two agreed. A renamed key, a
`double` read as an `int`, an enum spelled differently on each side — all of it
compiled, and failed on a device as a control that silently kept its default.
Now it is a compile error in Dart or in Swift. That was #27.

The generated output is committed, so a consumer of this package needs nothing
beyond `flutter pub get`. After changing the schema:

```sh
tool/pigeon.sh            # regenerate, then commit the result
tool/pigeon.sh --check    # fails if the committed output is stale or hand-edited
```

## Turning it off

Native rendering is on by default on iOS and macOS. To pin a subtree — for
golden tests, for screenshots that must match a design, or to avoid
platform-view compositing in a hot list:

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

### What the native layer costs

Pinning a subtree to `never` runs *upstream's painting code*, unchanged, in the
same process on the same frames — which makes it a fair control group, and it
is the one [`BENCHMARK.md`](BENCHMARK.md) uses. On macOS 27.0.1 in profile
mode, over ~1810 recorded frames of the showcase being scrolled, the Flutter
side of a frame is substantially cheaper with the native layer on: build 219 µs
against 715, raster 556 µs against 1733, the whole span 955 µs against 2946.

Read that for what it is. Those are what **Flutter** spends. A native control
is composited by UIKit or AppKit, and that work does not appear in
`rasterDuration` — so it is not a claim that the machine does three times less
work overall, only the narrower, checkable claim that the Flutter side of a
frame gets cheaper, which is what determines whether the UI thread misses its
budget.

And it cuts the other way when enough platform views are on screen at once.
Dragging the example's densest screen — about ten embedded controls interleaved
with Flutter text — on an iPhone 17e simulator in a debug build gave 84
distinct frames out of 90 captured with the backend off, and 51 out of 89 with
it on: roughly 56 fps against 34. Every embedded view splits the layer tree
into another surface and overlay for the compositor to commit, so the cost
scales with how many are on screen at once, not with how hard any one of them
works. A screen with two or three native controls is nothing; a list with one in
every row is where `CupertinoNativeRendering` earns its keep. That is #44, and
it is open.

## What is not here, and why

Coverage against **`cupertino_ui`'s own widget set** is complete: every widget
upstream defines either has a native backend on at least one platform or has a
recorded structural reason not to.

Coverage of **all of UIKit and AppKit** is not, and this is worth being precise
about, because the project previously implied otherwise. #88 is an audit done
from the headers of the installed iOS 27.2 and macOS 27.2 SDKs — a transitive
closure of `@interface` over the framework headers, rooted at `UIView` /
`UIViewController` / `NSView` / `NSViewController` / `NSWindow`, cross-
referenced against what this package's Swift actually names. Its result:

* **Twelve real gaps** at the time of the audit, tracked as #89 through #99.
  `NSBox` has since been built as `CupertinoBox` (#91), and the help button and
  disclosure control as `CupertinoHelpButton` and `CupertinoDisclosureButton`
  (#103) — the two that #99 had wrongly counted as needing SwiftUI. The glass
  *containers* (`UIGlassContainerEffect`, `NSGlassEffectContainerView`) and the
  background-extension views are iOS 26 / macOS 26 effects this package
  half-adopted; `NSStatusItem`, `NSPredicateEditor` / `NSRuleEditor` and
  `NSScrubber` are AppKit controls with no widget here; and
  `UITextFormattingViewController`, `UIReferenceLibraryViewController`,
  `UIVideoEditorController` and `UICloudSharingController` are UIKit presenters
  with none.
* **About fifty-eight classes that are deliberately not gaps**, each with its
  reason recorded in #88 so nobody re-proposes them. The large buckets:
  data-source-driven views that ask a delegate for a row synchronously during
  layout, where the rows here are a Flutter widget tree (`UITableView`,
  `UICollectionView`, `NSTableView`, `NSOutlineView`, `NSBrowser`); window
  chrome owned by `NSWindow` rather than embeddable in a view (`NSToolbar`,
  `NSTitlebarAccessoryViewController`); layout and navigation containers
  Flutter already owns (`UIStackView`, `NSStackView`, `NSSplitView`,
  `UINavigationController`, `UIPageViewController`); deprecated or superseded
  classes (`UIAlertView`, `UIWebView`, `NSMatrix`); and cell and internal
  plumbing (`UITableViewCell`, `NSTableRowView`, `NSClipView`, `NSScroller`).

### Four widgets that are deliberate non-goals

Each is a structural limit rather than work not yet done, and each is recorded
in [`lib/src/native/native_control.dart`](lib/src/native/native_control.dart).

* `CupertinoContextMenu` needs UIKit's preview interaction to own the previewed
  subtree, which is Flutter content painted into Flutter's own layer and not
  something UIKit can snapshot through a platform view. On macOS, where
  `NSMenu` *can* host a view, it still has no way to style a default or a
  destructive item and the preview would become a still image rather than the
  caller's widget, so it is painted there too (#73). What it did gain on macOS
  is the gesture the platform actually uses: a right-click, or a Control-click,
  opens it at once instead of only a press and hold (#81). Whether the iOS side
  could be a real `UIContextMenuInteraction` is still open as #57.
* `CupertinoScrollbar` and `CupertinoSliverRefreshControl` both belong to a
  `UIScrollView` that does not exist, because Flutter owns the scrolling. The
  native control is not missing — it has nothing to attach to.
* `CupertinoSheetRoute` would need `UISheetPresentationController` to present a
  view controller, and the sheet's content is a Flutter route. There is also
  nothing to gain: the route paints no blur of its own, so there is no material
  to replace the way there is behind a navigation bar.

Everything else upstream defines — routes, sheets, transitions, list sections,
form rows, scaffolds, the text-selection toolbars — has no single system
control to embed and is upstream's implementation unchanged. A navigation bar
is a case of its own: it keeps all of Flutter's route-transition machinery, and
only its `BackdropFilter` is replaced by a real system material.

### No SwiftUI, and that is an open question rather than an oversight

Some controls exist **only** in SwiftUI, with no UIKit or AppKit class behind
them at all. `Gauge`'s circular styles are the clearest case: checked against
the iOS 27.2 and macOS 27.2 headers, `Gauge` appears nowhere in either
framework. `ControlGroup` and `LabeledContent` are in the same position. `HelpLink` and
the chevron inside a `DisclosureGroup` were on that list and should not have
been: both are an `NSButton` with a bezel style, and both are built (#103).

This package hosts no SwiftUI today — `import SwiftUI`, `UIHostingController`
and `NSHostingView` appear nowhere in `ios/Classes` or `macos/Classes` — and
whether it should is a genuine decision with arguments on both sides, written
up as #99. For: a hosted view is still Apple's code drawing Apple's control,
with the system's metrics, materials, animations and accessibility, which is
the test this package has always applied. Against: a hosting controller is
another view hierarchy and another layout system inside a platform view that is
already inside a Flutter one, and #44 says per-embedded-view cost is already
the dominant one; SwiftUI wants a binding where every control here is told what
to show and reports events back; the deployment floor would rise; and hosted
SwiftUI has no per-property fallback story, which is the contract the rest of
this package rests on. Until that is decided, the SwiftUI-only controls stay
unbuilt, which is the honest state rather than a backlog nobody can start.

## Known open problems

Named here rather than discovered, because this package's whole claim is that
what it says is checkable.

| | |
|---|---|
| #44 | Scrolling a control-dense screen costs ~40% of the frame rate, and the cost is per embedded view |
| #45 | A hairline divider under an embedded control blinks out on about every other frame while the list moves |
| #47 | `UIPasteControl` takes the tap but never pastes: `CupertinoPasteButton`'s native path does not deliver |
| #57 | Whether `CupertinoContextMenu` can be a real `UIContextMenuInteraction` |
| #83 | `UISearchBar` tracks Dynamic Type, and only when installed in a window, which a detached read cannot see — so whether the composed bar's box still matches the system bar at large text sizes is not yet measured |

## The showcase app

[`showcase/`](showcase) is the app in the screenshots: a catalogue of all 39
components, built out of this package rather than around it. Its sidebar is a
`CupertinoDrawer` — an `NSVisualEffectView` in the sidebar material — its
appearance switch is an `NSSegmentedControl`, and its buttons are `NSButton`s.
The frame is the argument as much as the contents are.

```sh
cd showcase
flutter run -d macos
flutter run -d <your iPhone or simulator>
```

Each card carries four things, in this order: the control running, the class
behind it on each platform, a measured note about that class, and the code that
produced what you are looking at.

![The Structure page: a real NSBox and a cluster of glass views](doc/showcase/glass.png)

The badges are not decoration. A badge reads `macOS NSBox` where the control is
a platform view and `iOS composed` where it is not, taken from the same
`CupertinoNativeControl` table the runtime uses — so a card that cannot show
you a system class says so on its face. The overview page goes further and
reads `CupertinoNativeBackend.isAvailable`, `supportedControls` and
`CupertinoNativeSystem.accentColor` out of the running process, which means the
numbers at the top of this README are the ones the app would print on the
machine you run it on.

The quickest way to check the claim yourself needs no code at all: open
**Accessibility Inspector**, point it at the Controls page, and read the roles.
`AXSwitch`, `AXCheckBox`, `AXRadioButton`, `AXDisclosureTriangle`, `AXSegment`,
`AXSecureTextField`, `AXTextAttachment` for a token, and a button per map
annotation. Flutter semantics cannot produce those; they are the real cells
answering for themselves.

## Example app

[`example/lib/main.dart`](example/lib/main.dart) is the parity harness: every control
this package renders natively, grouped the way this document is — the upstream
widgets, "Beyond cupertino_ui", the bars and views, the presenters, the editing
model, the framework views, the AppKit controls, and the alerts and menus.

```sh
cd example
flutter run                                     # native backend on
flutter run --dart-define=paint_only=true       # upstream's painting, same app
```

That define is the only thing the app does with it: it wraps the whole tree in
`CupertinoNativeRendering(mode: never)` and nothing else, so the same screen can
be measured both ways. [`example/lib/benchmark.dart`](example/lib/benchmark.dart)
is the scripted version behind [`BENCHMARK.md`](BENCHMARK.md).

## Licence

`lib/src/**` and `test/**` are derived from `cupertino_ui` by The Flutter
Authors, BSD-3-Clause; see [`LICENSE.upstream`](LICENSE.upstream) and
[`AUTHORS.upstream`](AUTHORS.upstream).

This package's own licence has **not been chosen yet**. See
[`LICENSE`](LICENSE): no licence is granted on this package's own code until
one is added.
