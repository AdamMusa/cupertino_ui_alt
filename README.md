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
flutter test               ->  2315 passed, 12 skipped, 0 failed
```

1964 of those are upstream's; the remaining 351 are this package's own, and they
cover what upstream's cannot see. Upstream's suite runs with the native backend
off, so it tests the Flutter-painted half of every widget and never reaches the
other one. This package's own tests reach it:

- that the public API has not drifted from upstream's defaults
  (`test/api_parity_test.dart`),
- the typed platform channel below (`test/native/typed_channel_test.dart`),
- the widgets this package adds, which have no upstream to borrow a test from
  (`new_controls_test.dart`, `appkit_controls_test.dart`,
  `bars_and_views_test.dart`, `framework_views_test.dart`,
  `editing_model_test.dart`, `presenter_test.dart`),
- and the decisions the native layer makes before any of that: which
  configurations a system control can express and which keep the painter
  (`fallback_editing_test.dart`, `fallback_values_test.dart`,
  `fallback_views_test.dart`), what a widget tree reduces to on the wire
  (`describers_test.dart`), and the gate and the encoders themselves
  (`rendering_test.dart`, `os_version_test.dart`).

The 12 skips are not gaps in the harness. Six are upstream's own; the other six
are tests that **disagree with this package** and are waiting on a fix, each one
naming its issue in the skip reason. They are left failing-but-skipped rather
than deleted or softened, so the suite remembers.

If a widget's behaviour ever diverges from upstream Cupertino, upstream's tests
say so. If a native control quietly drops a property the painted one honours,
these do.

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
| `CupertinoKeyboardAccessory` | `UIToolbar` as `inputAccessoryView` | — |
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
subtree, which is Flutter content — and on macOS, where `NSMenu` *can* host a
view, it still has no way to style a default or a destructive item and the
preview would become a still image rather than the caller's widget, so it is
painted there too. What it did gain on macOS is the gesture the platform
actually uses: a right-click, or a Control-click, opens it at once instead of
only a press and hold. `CupertinoScrollbar` and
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

A few of them depend on the platform, because the two frameworks are not
equally expressive. The same widget can therefore be a system control on an
iPhone and a painted one on a Mac:

```dart
// A real UISwitch on iOS, which has onTintColor and thumbTintColor.
// Flutter-painted on macOS, because NSSwitch draws in the user's system
// accent colour and takes no colour of its own.
CupertinoSwitch(value: on, onChanged: onChanged, thumbColor: CupertinoColors.systemPink)
```

The others are `CupertinoStepper(continuous: false)`, a `CupertinoDatePicker`
with a `minuteInterval`, and an icon on a `CupertinoPopUpButton` that is not a
pull-down — all three AppKit-only, and all three listed in their backends.

Note what the switch example implies: an app that sets
`CupertinoThemeData.applyThemeToAll` gives every switch a track colour without
naming one, so on macOS every switch in that app keeps the painter. That is the
correct answer — the app asked for its own colour and a Mac switch cannot
give it — but it is worth knowing before wondering why the Mac build looks
less native than the iPhone one.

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

## The presenters, which break the rule on purpose

Everything above is a control that gets embedded, and every one of them has a
Flutter-painted implementation to fall back on. That is the shape of the whole
package: a `CupertinoSwitch` is a `UISwitch` where there is one and a painted
switch everywhere else, and no caller has to ask which.

Four additions do not work that way, and the difference is deliberate:

| | iOS | macOS |
|---|---|---|
| `CupertinoShareSheet` | `UIActivityViewController` | `NSSharingServicePicker` |
| `CupertinoColorPicker` | `UIColorPickerViewController` | `NSColorPanel` |
| `CupertinoFontPicker` | `UIFontPickerViewController` | `NSFontPanel` |
| `CupertinoFilePicker` | `UIDocumentPickerViewController` | `NSOpenPanel` / `NSSavePanel` |

None is embedded — each is *presented* by the application, so none is a
platform view and none appears in the widget tree. And none has a composed
fallback worth the name. **A share sheet is the operating system's list of
everything the user has installed that can receive this content**: AirDrop,
Messages, every share extension they have added. A package cannot draw that,
because it cannot know what is installed. A file picker reaches outside the
app's sandbox, which only the system can authorise. The two panels could in
principle be painted, but a `UIColorPickerViewController` carries the system
eyedropper and the user's own saved swatches, and a painted panel would
silently lose both.

So where the system interface is not there, these four **do nothing, visibly**:
no window opens and the call answers null. Null is the documented signal, and
it is distinct from the user cancelling, which answers a result that says so.
That is the opposite of the rule everywhere else in this package, which is
exactly why it is written down here rather than left to be discovered.

Two of them stream rather than complete. `NSColorPanel` and `NSFontPanel` are
shared, app-wide, modeless panels — one instance per application, not one per
call — and they report changes for as long as they are open. So those two take
a callback and hand back a handle to close what they opened, while the share
sheet and the file picker complete with a result like an alert does.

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

// Streaming. The handle is how you close what you opened — and you must, if
// the widget that opened it goes away: the panel belongs to the application,
// not to the call.
final CupertinoColorPickerHandle? picker = CupertinoColorPicker.show(
  context,
  initialColor: color,
  onChanged: (Color next) => setState(() => color = next),
);

// Three modes, three return shapes, because the modes are three system
// classes rather than three configurations of one.
final List<String>? files = await CupertinoFilePicker.openFiles(
  context,
  allowsMultiple: true,
  allowedExtensions: const <String>['png', 'pdf'],
);
```

`null` from any of these means *there was no system interface here* — ask
`isAvailable(context)` first if the button should be greyed out rather than
dead. An empty list, or a result whose `completed` is false, means there was
one and the user walked away.

Two things to know before they look like bugs. **`CupertinoFilePicker.save` is
macOS only**, and not for want of plumbing: nothing on iOS hands an app a path
to write to, so it answers null there however healthy the backend is — ask
`isSaveAvailable`. And **the shared panels leak their configuration**:
`showsAlpha`, the window title and a pinned appearance are the panel's, not the
picker's, and measured, they survive it closing. A picker that asked for no
alpha slider leaves the next one without it. That is `NSColorPanel`, not a
choice this package made, which is why a null is left alone rather than written
through.

A font selection styles by **family**, never by PostScript name:

```dart
CupertinoFontPicker.show(context, onChanged: (CupertinoFontSelection font) {
  setState(() => style = font.toTextStyle());
});
```

Flutter resolves a non-asset `fontFamily` through Core Text's family-name
attribute, and a PostScript name matches nothing there — the text would fall
back to the system font with no error at all. So the exact face the user
picked is not reachable through a `TextStyle`: "Helvetica Neue Condensed Black"
is one of fourteen faces under `Helvetica Neue`, and what crosses is the family
plus bold and italic. `postScriptName` is carried anyway, because it names the
face exactly — persist that, and hand it back as `initialFont`.

## The framework views, and where not to use them

Three additions bring a whole Apple framework with them rather than a control:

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

So the API of each of these is deliberately small. They are here so that an app
already using this package can drop a page, a map or a photo chooser in without
taking another dependency — not as a replacement for the plugins that do this
properly. Each class doc names the plugin to reach for, and these are the
limits:

* `CupertinoWebView` loads a URL or an HTML string, reports navigation and
  progress, evaluates JavaScript, and goes back and forward. It has **no**
  JavaScript message channels, no cookie or website-data store, no scheme
  handlers, no downloads, no content-blocking rules and no navigation-policy
  delegate. Any of those means `webview_flutter`.
* `CupertinoMapView` takes a region, a map type and point annotations, and
  reports taps and the settled region. It has **no** overlays, polylines,
  clustering, custom annotation views or directions. Those mean
  `apple_maps_flutter`, which is third-party and less active — worth knowing
  before depending on it.
* `CupertinoPhotoPicker` asks for photos and hands back file paths. Worth
  knowing: it needs **no photo-library permission at all**, because
  `PHPickerViewController` runs out of process and returns only what the user
  picked. That is the whole reason it replaced `UIImagePickerController`, and an
  app using it needs no `NSPhotoLibraryUsageDescription`. The real picker is on
  macOS from 13; below that this package substitutes an `NSOpenPanel` filtered
  to image and movie types, which browses the file system rather than the photo
  library — the one version range where that caveat applies.

They also differ from every other widget here in having **no composed form**. A
web view is a rendering engine and a map is Apple's tile data; neither is a
drawing a package can approximate, so on a platform without the native backend
these do not fall back — they say so instead. And because there is no
Flutter-painted widget to measure, there is nothing to size the box from: these
take the box the caller gives them, and want a bounded one.

### On macOS, add the network entitlement first

**A sandboxed macOS app needs `com.apple.security.network.client` or the web
view loads nothing and the map draws no tiles.** A Flutter macOS app is
sandboxed by default and the template does not grant this, so it is the common
case rather than an edge one.

For the map it is what you would expect: tiles come over the network. For the
web view it is worse than that, because the failure is silent. Measured on
macOS 27.0.1, in a sandboxed app without the entitlement:

* no navigation event arrives at all — not `onNavigationStarted`, not
  `onNavigationFinished`, and **not `onNavigationFailed`**, so nothing tells
  you it failed;
* `onProgress` stops at 0.1;
* `evaluateJavaScript` fails with "JavaScript execution returned a result of an
  unsupported type", which points nowhere near the cause.

It applies to `CupertinoWebView.html` as well, which is the counter-intuitive
part: an HTML string needs no network, so the sandbox looks irrelevant. But
`WKWebView` renders in a separate Web Content process, and without that
entitlement the process cannot be reached — so a page built entirely from a
string in your own binary does not load either. Adding the entitlement and
changing nothing else makes the same build load both, report every event and
run script.

```xml
<!-- macos/Runner/DebugProfile.entitlements and Release.entitlements -->
<key>com.apple.security.network.client</key>
<true/>
```

This applies to the example app in this repository too. Its macOS runner is
generated rather than committed, so the entitlement is not there until you add
it — which is worth doing before deciding the web-view row is broken.

## The editing model

Two controls that own an editing or selection model of their own rather than a
value.

### A multiline field is a different control, not a different widget

`CupertinoTextField(maxLines: 5)` renders a real `UITextView` on iOS and a real
`NSTextView` in an `NSScrollView` on macOS. **There is no new widget and no
code change** — `maxLines != 1` is simply which system control goes behind the
same upstream API, decided on the Dart side.

This used to be a `fallbackReason`: *"maxLines is not 1; a system text field is
single-line"*. That was true about `UITextField` and `NSTextField`, and it was
never a reason to leave multiline unnative — only a reason to put a different
control behind it. Everything else in that list still applies: a text view can
express no more of `inputFormatters`, `prefix`, `strutStyle` or the rest than a
text field can, and a field configured with any of them keeps upstream's
`EditableText`. A **search** field stays single-line too, because
`UISearchTextField` and `NSSearchField` are both text fields and there is no
multiline form to route to.

**The bar above the keyboard is the responder's, not the layout's.**
`CupertinoKeyboardAccessory` wraps a subtree and gives its text fields a bar of
`CupertinoToolbarItem`s. On iOS that bar is a real `UIToolbar` set as the
focused `UITextField`'s `inputAccessoryView` — the only way to reach it from
Flutter, and worth more than it sounds: an `inputAccessoryView` belongs to the
*responder*, so UIKit moves it with the keyboard, in the keyboard's own
animation curve, on the keyboard's own material. A bar a Flutter app positions
above `MediaQuery.viewInsets` arrives a frame late on every keyboard animation,
which is why every Flutter form's "Done" bar slides.

Where there is no `UITextField` to hang it on, the bar is composed instead: a
`CupertinoToolbar` pinned above the keyboard in the nearest `Overlay`. That
covers macOS, every non-Apple platform, `flutter test`, and — the case that
matters most on iOS — a field that kept upstream's painted implementation for
one of the reasons in `fallbackReason`. `inputFormatters` is on that list, and
a form field with an input formatter is extremely ordinary, so a native-only
accessory would have been missing exactly where it is most wanted. The bar is
always there; which half draws it is not something a caller has to think about.

A Mac draws nothing, and that is not work left undone: there is no keyboard for
a bar to sit above, and a Mac form puts the same affordances in the window.

**A native field is in the focus tree, which it was not until #75.** The
`FocusNode` you hand `CupertinoTextField` is attached to a real `Focus`, so
`focusNode.requestFocus()` makes the system field first responder and raises
the keyboard, `FocusScope` and `Tab` traversal reach it, and a native field
being tapped is reported back into Flutter's focus. Before that the node was
attached to nothing: `requestFocus()` returned having done nothing at all, and
only `autofocus` and a tap worked, because both bypass the focus tree.

**A search field's box is the system's, and so is the colour of its glyphs.**
`UISearchTextField` and `NSSearchField` draw their own background, and both
platform views return before reading any of the decoration when the field is a
search field. `itemColor` and `itemSize` fail a step earlier still: they reach
the icons through an `IconTheme` the painted path installs, and are not on the
wire at all. So all five are `fallbackReason`s on `CupertinoSearchTextField`: a
tinted search field keeps upstream's painter and looks exactly as it does in
`cupertino_ui`. That costs an ordinary argument its native control, which is a
real cost — but until #70 the colour was simply gone, with nothing on the
screen saying so. A plain search field, which is nearly all of them, still
renders natively.

**The placeholder is the one part this package draws.** Neither class has one,
and that is measured rather than assumed: `UITextView` has no placeholder at
all, and `NSTextView` *responds* to `placeholderString` and
`setPlaceholderString:` at runtime while the compiler rejects both — private
API, so not that route. So each platform adds a label subview pinned to the
text container's own origin, which means `textContainerInset` and
`lineFragmentPadding` both come into the position (measured: `UITextView`
defaults to an inset of `(8, 0, 8, 0)` and a padding of `5`, neither of them
zero). The control underneath is a real text view; what is supplied is a label
the class omits.

Falling back whenever a placeholder was set was the alternative, and it was
rejected: a multiline field nearly always has one, so it would have left the
common case unnative.

Smart quotes and dashes are **carried from the caller, not decided here**.
Upstream defaults `smartQuotesType` and `smartDashesType` to enabled, so a text
view that turned them off because plain text "ought" to be straight would
quietly disagree with the same widget at `maxLines: 1`.

### `CupertinoCalendarView`

`UICalendarView` on iOS 16 and up; `NSDatePicker` in its calendar style on
macOS, at its measured intrinsic size of 138.5 × 148. Upstream has no
counterpart — `CupertinoDatePicker` is a wheel, a different control for a
different job — so this is an addition.

A counterpart is not an equivalent, and the class doc says so rather than
implying parity: the AppKit side has no decorations and no multi-date
selection. Two further differences are measured and documented rather than
papered over:

* **`tintColor` is inert on macOS.** `NSDatePicker` does not respond to
  `setTintColor:` and is not KVC-compliant for the key; its `textColor` is
  settable and changes nothing in this style — the same picker rendered with
  and without it differs in **0 pixels**.
* **A null selection is an iOS-only state.** `NSDatePicker.dateValue` is a
  non-optional `Date` and setting `objectValue` to nil is silently ignored. A
  fresh picker also sits on 2001-01-01, the Cocoa reference date, so "leave it
  alone" would open on a month twenty-five years ago. The macOS side shows
  **today** instead, without reporting a selection it was not given.

Unlike the framework views above, this one has a real painted fallback — a grid
of day numbers *is* a drawing — and that is what renders on Android, on iOS 15
and under `flutter test`. One limitation worth stating: the painted grid always
starts its week on **Sunday**. The first day of the week is CLDR data,
`CupertinoLocalizations` does not publish it, and `intl`'s locale data throws
until an app has called `initializeDateFormatting`, which an app using this
package may never do. The native calendars start the week where the system
does.

The day crossing the channel is a **day number**, not a timestamp: a calendar
selects a day, and a timestamp would force every hop to pick a time of day and
a zone, so two devices in different zones would disagree about which square is
lit. Worth knowing because the obvious conversion is wrong —
`difference(epoch).inDays` is off by one for **every date inside daylight
saving**, since the difference is an hour short of a whole number of days and
integer division truncates down.

## The extras

`CupertinoNativeSystem` reads system traits synchronously over `dart:ffi`,
with no `MethodChannel` round trip, because a widget needs them during
`build()`:

```dart
CupertinoNativeSystem.accentColor            // Flutter exposes no equivalent
CupertinoNativeSystem.isIncreaseContrastEnabled  // nor this
CupertinoNativeSystem.isSystemDarkMode       // the system's, not the app's
CupertinoNativeSystem.isReduceMotionEnabled
CupertinoNativeSystem.systemBarHeight(CupertinoSystemBar.toolbar);
CupertinoNativeSystem.triggerHaptic(CupertinoHapticStyle.medium);
```

Every member returns null, or does nothing, when the native side is not linked
in — so code that uses them still runs in tests and on other platforms.

### Why a bar's height is asked for and not written down

`systemBarHeight` is there because a hardcoded system metric goes stale. iOS 26
took the standard `UIToolbar` from 44 points to 48, and `UINavigationBar` from
44 to 54. This package had `44` in it, so on iOS 26 and later it painted a
44-point box and handed a real `UIToolbar` that box to fill — four points of a
system control squeezed, on every toolbar in the package. That was #78.

So nothing here pins a number UIKit can change. The composed bar — which is
also the *measure* the native bar fills — sizes itself from what a `UIToolbar`
says it wants, on the runtime the app is actually running on. Where there is no
`UIToolbar` to ask (macOS, Android, the web, `flutter test`) the answer is null
and the fallback is `kMinInteractiveDimensionCupertino`, which is the right
number for a bar Flutter paints with no system control behind it.

### The tab bar, where asking the bar is not enough

`UITabBar` needed more than a fresher number, and it is worth saying why,
because the shape of the fix is unusual.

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
`cupertino_ui_alt_tab_bar_height` borrows the app's own key window, puts a real
`UITabBarController` in it behind a transparent host view, asks UIKit, and takes
the host away again. Nothing is drawn, nothing of the app's own hierarchy is
touched, the reading is cached per inset, and the rules above stay UIKit's
rather than becoming three version checks here that are right until the next
release. That was #82.

`CupertinoTabBar.height` is still upstream's API, and a caller who sets it is
still obeyed: only the default is replaced. `CupertinoTabScaffold` asks the same
function, so the content it insets stops exactly where the bar starts.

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
is clean and the suite passes (2315 passed, 12 skipped). The example has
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
