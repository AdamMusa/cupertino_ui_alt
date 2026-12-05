// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Tranche 8: the fallback surface of the views and the newer controls --
// NSLevelIndicator, NSPathControl, UIPasteControl, NSPopUpButton/UIButton,
// UIToolbar, MKMapView, WKWebView, UICalendarView and
// UIContentUnavailableView.
//
// The first thing to say about these nine is the thing the file is mostly
// about: **seven of them have no `fallbackReason` at all**. A fallback reason
// names a configuration the system class cannot express, and for these seven
// there is none to name -- so the only gate is the platform list in
// `CupertinoNativeBackend.supportedControls` and, for three of them, the OS
// version a control declares on `CupertinoNativeControl`. That is a claim
// about the native side, which `flutter test` cannot evaluate; what it *can*
// do is pin the shape of it, and three tests here do:
//
//  * which of the nine can decline a configuration at all (exactly two), so
//    that growing a `fallbackReason` has to come with tests in this file;
//  * that every field each backend declares is read somewhere, which is what
//    "no fallbackReason" has to mean if nothing is to be silently dropped --
//    a field that reaches no `XProperties` and no reason is the silent drop
//    issue #29 is about, and it is the one half of the claim Dart can check;
//  * which platform list each of the nine belongs to, as a consequence of the
//    platform this test is running on.
//
// The two that do decline are worth the rest of the file.
//
// `NativeCupertinoToolbar.fallbackReason` is the only one here whose answer
// depends on the widget's own contents, and the only one in the package that
// takes a *whole bar* back to the composed form because of one item in it.
// Its interesting property is that the condition is a conjunction -- no label
// AND an icon with no SF Symbol -- so both halves need testing in both
// directions, and its `kind` test is load-bearing in a way that is easy to
// miss: `CupertinoSfSymbols.has(null)` is false, so without it every bar
// holding a spacer would decline. That is pinned below.
//
// `NativeCupertinoPopUpButton.fallbackReason` is the only platform-conditional
// one here, and the only reason in the package that fires for a property being
// *present* rather than unexpressible in itself: an icon is fine on a
// pull-down and fine on iOS, and has nowhere to go only on an AppKit pop-up.
//
// What cannot be reached from here, and is commented at each site:
//
//  * `shouldRenderNatively`'s internal precedence. `isAvailable` is false
//    under `flutter test` and returns first, so no later branch -- the
//    platform list, the `fallback` argument, the `CupertinoNativeRendering`
//    scope -- can be observed. Every one of the nine answers false here, and
//    that is all this process can see.
//  * The iOS half of the pop-up button's reason on a Mac, and its AppKit half
//    anywhere else. The condition reads `Platform.isMacOS`, which is the host,
//    so each machine exercises one half; the test asserts the answer as a
//    consequence of the platform rather than as a fixed string.
//  * The version gate for `pasteControl` (iOS 16) and
//    `contentUnavailableView` (iOS 17). Both are iOS-only, so on a Mac their
//    minimum never runs at all, and under `flutter test` the FFI bridge that
//    would report a version is not linked in. The declarations themselves are
//    `os_version_test.dart`'s subject and are not repeated here.

import 'dart:io' show Directory, File, Platform;

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_pop_up_button.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_toolbar.dart';
import 'package:cupertino_ui_alt/src/native/ffi/native_bindings.dart';
import 'package:flutter_test/flutter_test.dart';

/// A [CupertinoIcons] glyph with no SF Symbol.
///
/// One of the 15 [CupertinoSfSymbols] names in its own doc: a logo Apple never
/// drew as a symbol. Pinned as a *fact about the table* in the group below, so
/// that a future generator run which gave it a symbol would fail loudly rather
/// than quietly turning the toolbar tests into tautologies.
const IconData _noSymbol = CupertinoIcons.bluetooth;

/// An icon from a font that is not `cupertino_icons`, which can never resolve:
/// the lookup is by code point *within that font*.
const IconData _foreignFont = IconData(0xe900, fontFamily: 'AnAppsOwnIcons');

/// A toolbar button, so each test names only what it is about.
CupertinoToolbarItem _button({String? label, IconData? icon}) {
  return CupertinoToolbarItem(label: label, icon: icon, onPressed: () {});
}

/// One of the nine backends this file covers.
@immutable
class _Subject {
  const _Subject(
    this.path,
    this.control, {
    required this.ios,
    required this.macOS,
    required this.declines,
  });

  /// The backend's source, relative to the package root.
  final String path;

  /// The control its public widget gates on.
  final CupertinoNativeControl control;

  /// Whether `_iosControls` declares [control].
  final bool ios;

  /// Whether `_macOSControls` declares [control].
  final bool macOS;

  /// Whether the backend has a `fallbackReason` at all -- that is, whether any
  /// configuration of the widget can keep it off the native path.
  final bool declines;
}

const List<_Subject> _subjects = <_Subject>[
  _Subject(
    'lib/src/native/backends/native_level_indicator.dart',
    CupertinoNativeControl.levelIndicator,
    ios: false,
    macOS: true,
    declines: false,
  ),
  _Subject(
    'lib/src/native/backends/native_path_control.dart',
    CupertinoNativeControl.pathControl,
    ios: false,
    macOS: true,
    declines: false,
  ),
  _Subject(
    'lib/src/native/backends/native_paste_control.dart',
    CupertinoNativeControl.pasteControl,
    ios: true,
    macOS: false,
    declines: false,
  ),
  _Subject(
    'lib/src/native/backends/native_pop_up_button.dart',
    CupertinoNativeControl.popUpButton,
    ios: true,
    macOS: true,
    declines: true,
  ),
  _Subject(
    'lib/src/native/backends/native_toolbar.dart',
    CupertinoNativeControl.toolbar,
    ios: true,
    macOS: false,
    declines: true,
  ),
  _Subject(
    'lib/src/native/backends/native_map_view.dart',
    CupertinoNativeControl.mapView,
    ios: true,
    macOS: true,
    declines: false,
  ),
  _Subject(
    'lib/src/native/backends/native_web_view.dart',
    CupertinoNativeControl.webView,
    ios: true,
    macOS: true,
    declines: false,
  ),
  _Subject(
    'lib/src/native/backends/native_calendar_view.dart',
    CupertinoNativeControl.calendarView,
    ios: true,
    macOS: true,
    declines: false,
  ),
  _Subject(
    'lib/src/native/backends/native_content_unavailable_view.dart',
    CupertinoNativeControl.contentUnavailableView,
    ios: true,
    macOS: false,
    declines: false,
  ),
];

/// The source of [path], read from the package root.
///
/// `flutter test` runs with the package root as its working directory, so the
/// relative paths in [_subjects] resolve. The existence check is not
/// defensive: a scan over a file that is not there would pass vacuously, which
/// is the one way the two source tests below could go quiet.
String _source(String path) {
  final File file = File(path);
  expect(
    file.existsSync(),
    isTrue,
    reason: '$path does not resolve from ${Directory.current.path}',
  );
  return file.readAsStringSync();
}

/// The `final` fields the backend's widget class in [source] declares.
///
/// Scanning stops at the next top-level declaration so that a field on the
/// `State` class below is not read as a property of the widget. Every one of
/// the nine declares its widget as `class NativeCupertinoX extends
/// StatefulWidget`, which is what this anchors on.
List<String> _widgetFields(String source) {
  final int start = source.indexOf(
    RegExp(r'^class Native\w+ extends StatefulWidget \{$', multiLine: true),
  );
  expect(start, isNot(-1), reason: 'no `class NativeX extends StatefulWidget` here');
  final int next = source.indexOf(RegExp(r'^class ', multiLine: true), start + 1);
  final String body = next == -1 ? source.substring(start) : source.substring(start, next);
  return RegExp(r'^  final [\w<>?, ]+ (\w+);$', multiLine: true)
      .allMatches(body)
      .map((RegExpMatch match) => match.group(1)!)
      .toList();
}

/// [NativeCupertinoPopUpButton.fallbackReason] with a title, since most of
/// these tests are about the icon and a pull-down with no title at all is its
/// own case.
String? popUpReason({
  required bool pullsDown,
  String? title = 'Options',
  required String? symbol,
}) {
  return NativeCupertinoPopUpButton.fallbackReason(
    pullsDown: pullsDown,
    title: title,
    symbol: symbol,
  );
}

void main() {
  group('a toolbar item UIKit would draw as nothing', () {
    test('an ordinary bar renders natively', () {
      // The common case, without which the native path is dead for every bar
      // anyone would actually write.
      expect(NativeCupertinoToolbar.fallbackReason(items: <CupertinoToolbarItem>[]), isNull);
      expect(
        NativeCupertinoToolbar.fallbackReason(
          items: <CupertinoToolbarItem>[
            _button(label: 'Edit'),
            const CupertinoToolbarItem.flexibleSpace(),
            _button(label: 'Share', icon: CupertinoIcons.share),
            _button(icon: CupertinoIcons.trash),
          ],
        ),
        isNull,
      );
    });

    test('an item with neither a label nor a symbol takes the whole bar back', () {
      // One item decides for the bar, because the bar is one platform view:
      // there is no way to compose a single slot inside a real UIToolbar.
      expect(
        NativeCupertinoToolbar.fallbackReason(
          items: <CupertinoToolbarItem>[_button(icon: _noSymbol)],
        ),
        isNotNull,
      );
    });

    test('a label rescues an unmappable icon, and a symbol rescues a missing label', () {
      // Both halves of the conjunction, in the direction that does *not*
      // fall back. The first is UIKit drawing a labelled button and dropping
      // the image, which is a button; the second is an image-only button,
      // which is also a button. Only the empty intersection is a blank.
      expect(
        NativeCupertinoToolbar.fallbackReason(
          items: <CupertinoToolbarItem>[_button(label: 'Bluetooth', icon: _noSymbol)],
        ),
        isNull,
      );
      expect(
        NativeCupertinoToolbar.fallbackReason(
          items: <CupertinoToolbarItem>[_button(icon: CupertinoIcons.share)],
        ),
        isNull,
      );
    });

    test('an icon from another font is the same case as an unmapped glyph', () {
      // `nameFor` looks a code point up inside the cupertino_icons font, so an
      // app's own icon font resolves to nothing however its code point reads.
      // This is the case a caller is most likely to hit, because nothing about
      // the call site suggests the font matters.
      expect(
        NativeCupertinoToolbar.fallbackReason(
          items: <CupertinoToolbarItem>[_button(icon: _foreignFont)],
        ),
        isNotNull,
      );
    });

    test('one blank among many is enough, and several are still one reason', () {
      // `describeFallback` joins its *true* keys with ', ', and this map has a
      // single key, so a bar with four blank items declines once rather than
      // four times. Worth pinning because the obvious alternative -- building
      // a reason per offending item -- would read the same way at the call
      // site and produce a sentence that grew with the bar.
      //
      // The test is the equality rather than the absence of a ', ' separator,
      // because the key is a sentence that has a comma of its own: a joined
      // reason cannot be told from an unjoined one by looking for the
      // separator, which is a thing to know before trusting a `contains`
      // assertion anywhere near `describeFallback`.
      final String? one = NativeCupertinoToolbar.fallbackReason(
        items: <CupertinoToolbarItem>[_button(label: 'Edit'), _button(icon: _noSymbol)],
      );
      final String? four = NativeCupertinoToolbar.fallbackReason(
        items: <CupertinoToolbarItem>[
          _button(icon: _noSymbol),
          _button(icon: _foreignFont),
          _button(label: 'Edit'),
          _button(icon: _noSymbol),
          _button(icon: _foreignFont),
        ],
      );
      expect(one, isNotNull);
      expect(four, one);
    });

    test('the kind test is load-bearing: a bar of spacers is not a bar of blanks', () {
      // A spacer has no label and no icon, and `has(null)` is false -- so the
      // naive condition, "no label and no symbol", is true of every spacer
      // ever written, and a bar centred by a flexible space would never render
      // natively. This is the wrong implementation, asserted to be wrong, so
      // the group above cannot quietly become a tautology.
      expect(CupertinoSfSymbols.has(null), isFalse);

      expect(
        NativeCupertinoToolbar.fallbackReason(
          items: <CupertinoToolbarItem>[
            const CupertinoToolbarItem.flexibleSpace(),
            const CupertinoToolbarItem.fixedSpace(8),
            const CupertinoToolbarItem.flexibleSpace(),
          ],
        ),
        isNull,
      );
    });

    test('the symbol table really does disagree about these glyphs', () {
      // The other half of not being a ritual: the three icons the tests above
      // lean on have to answer differently, or every one of them passes for
      // the wrong reason. A generator run that gave `bluetooth` a symbol would
      // land here rather than silently greening the fallback tests.
      expect(CupertinoSfSymbols.has(CupertinoIcons.share), isTrue);
      expect(CupertinoSfSymbols.has(_noSymbol), isFalse);
      expect(CupertinoSfSymbols.has(_foreignFont), isFalse);
    });

    test('the item constructor already refuses the one with nothing in it', () {
      // So `fallbackReason` has only the unmappable-icon case to catch: an
      // item with neither a label nor an icon cannot be built at all, and the
      // assert says the same thing the reason does -- a UIBarButtonItem with
      // neither is a gap that still takes taps.
      expect(() => CupertinoToolbarItem(onPressed: () {}), throwsAssertionError);
    });
  });

  group("the pop-up button's icon, which only AppKit has nowhere to put", () {
    test('an icon on a pull-down, and a pop-up with no icon, both render natively', () {
      // Three of the four icon cells, and they are the same on both
      // platforms. A title is passed throughout this group except where the
      // test is about its absence: a pull-down's title and its symbol are
      // what fill its label, so the two cannot be varied independently.
      expect(popUpReason(pullsDown: false, symbol: null), isNull);
      expect(popUpReason(pullsDown: true, symbol: null), isNull);
      expect(popUpReason(pullsDown: true, symbol: 'gear'), isNull);
    });

    test('an icon on a pop-up is a problem AppKit has and UIKit does not', () {
      // The fourth cell, and the one that differs by platform: NSPopUpButton
      // in its pop-up presentation draws the selected *row's* title and image,
      // so the button has no image of its own; a UIButton keeps the image its
      // configuration carries. The condition reads the host platform, so this
      // machine exercises one half and a Linux or iOS runner the other --
      // asserted as a consequence of the platform rather than as a fixed
      // answer, which is the only honest form this test has.
      final String? reason = popUpReason(pullsDown: false, symbol: 'gear');
      expect(reason, CupertinoNativeBackend.isAppKit ? isNotNull : isNull);
    });

    test('the reason is the presentation, not the icon', () {
      // The obvious-but-wrong reading of this backend is "an icon cannot cross
      // to a pop-up button". It can: the same icon on the same platform is
      // fine the moment the button pulls down, because a pull-down shows a
      // fixed title and image and marks no row. Pinning the pair means a
      // condition that lost its `pullsDown` test would fail here rather than
      // merely becoming more conservative.
      expect(popUpReason(pullsDown: true, symbol: 'gear'), isNull);
      expect(
        popUpReason(pullsDown: false, symbol: 'gear'),
        CupertinoNativeBackend.isAppKit ? isNotNull : isNull,
      );
    });

    test('its platform test agrees with the accessor the siblings use', () {
      // This reason used to read `dart:io`'s `Platform.isMacOS` directly,
      // where the other two configuration-and-platform reasons in the package
      // -- NativeCupertinoStepper's and NativeCupertinoDatePicker's -- read
      // `CupertinoNativeBackend.isAppKit`, which exists for exactly this job
      // and says so in its doc. It now reads the accessor too. The two agree
      // everywhere `dart:io` exists, so this stays as the guard that they do:
      // `isAppKit` is `!kIsWeb && Platform.isMacOS`, and a difference between
      // them would mean the accessor had stopped meaning what the siblings
      // read it for.
      expect(Platform.isMacOS, CupertinoNativeBackend.isAppKit);
    });
  });

  group('two backends, one question', () {
    test('an icon with no SF Symbol reaches the pop-up button as no icon at all', () {
      // CupertinoPopUpButton.build passes `CupertinoSfSymbols.nameFor(icon)`,
      // so an unmappable glyph arrives here as null -- indistinguishable from
      // a button that asked for no icon, and so never a reason to fall back.
      // The icon is dropped and the system control shows none, which the
      // widget's own doc states.
      //
      // That is the opposite answer the toolbar gives the same question one
      // group up, where an unmappable icon on an item with no label takes the
      // whole bar back rather than show a blank. The difference is defensible
      // for a *pop-up*, which still draws the selected row's title and so is
      // never blank. For a pull-down it was not, and the test below is where
      // that was fixed.
      expect(
        popUpReason(pullsDown: false, symbol: CupertinoSfSymbols.nameFor(_noSymbol)),
        popUpReason(pullsDown: false, symbol: null),
      );
      // A *titled* pull-down still swallows the unmappable icon, and that is
      // the right answer: the label has the title in it, so the button is not
      // blank, and refusing would cost a very ordinary button its native form
      // over a missing glyph.
      expect(
        popUpReason(pullsDown: true, symbol: CupertinoSfSymbols.nameFor(_noSymbol)),
        isNull,
      );
    });

    test('a pull-down with no title and an unmappable icon keeps the painter', () {
      // #59. `CupertinoPopUpButton(items: ..., icon: CupertinoIcons.bluetooth,
      // pullsDown: true)` passes the constructor's assert -- it has an icon --
      // and arrives here with no title and, because no SF Symbol draws that
      // glyph, no symbol either. A pull-down's label is exactly those two
      // things: `UIButton.Configuration.title` plus `.image` on iOS, and the
      // hidden first NSMenuItem that `usesItemFromMenu` reads on macOS. With
      // neither, both platforms draw an empty label -- a blank button that
      // still takes taps, the exact shape
      // NativeCupertinoToolbar.fallbackReason exists to refuse.
      expect(popUpReason(pullsDown: true, title: null, symbol: null), isNotNull);
    });

    test('and the three neighbouring cells are unaffected', () {
      // The boundary, in all three directions. A title rescues it, a symbol
      // rescues it, and a *pop-up* with neither is fine because the control
      // draws the selected row.
      expect(popUpReason(pullsDown: true, title: 'Options', symbol: null), isNull);
      expect(popUpReason(pullsDown: true, title: null, symbol: 'gear'), isNull);
      expect(popUpReason(pullsDown: false, title: null, symbol: null), isNull);
    });

    test('an empty title is a title, because the caller asked for one', () {
      // `Text('')` describes as the empty string, which is a label the caller
      // deliberately left blank rather than one that is missing. The widget
      // would draw an empty pull-down either way, but that is the caller's
      // decision and not a property being dropped -- which is the only thing
      // this reason is about.
      expect(popUpReason(pullsDown: true, title: '', symbol: null), isNull);
    });
  });

  group('the seven that cannot fall back', () {
    test('exactly two of the nine can decline a configuration', () {
      // The structural half of "there is no fallbackReason here": a view whose
      // every field lands on the system class has nothing to say, and so has
      // no function to test. That is a claim worth a test rather than a
      // comment, because the failure mode is a backend growing a reason that
      // nothing exercises -- this file is where it would belong.
      final List<String> declining = <String>[];
      for (final _Subject subject in _subjects) {
        final bool has = _source(subject.path).contains('static String? fallbackReason');
        expect(
          has,
          subject.declines,
          reason: '${subject.path} ${has ? 'has' : 'has no'} fallbackReason',
        );
        if (has) {
          declining.add(subject.path);
        }
      }
      expect(declining, <String>[
        'lib/src/native/backends/native_pop_up_button.dart',
        'lib/src/native/backends/native_toolbar.dart',
      ]);
    });

    test('every field a backend declares is read somewhere in it', () {
      // The other half, and the only part of "nothing is silently dropped"
      // that Dart can check for a backend with no reason to interrogate.
      // Whether a field reaches a documented UIKit property is a question
      // about Swift; whether it reaches *anything* is a question about this
      // file, and a field that is declared, sent down from the public widget
      // and then read nowhere is a property the caller set and the control
      // never hears about. There is no reflection under `flutter test`, so
      // this reads the source -- which also means it stays true for the seven
      // that have no function at all to call.
      int fields = 0;
      for (final _Subject subject in _subjects) {
        final String source = _source(subject.path);
        final List<String> declared = _widgetFields(source);
        // No backend here is a one-property view; a regex that had stopped
        // matching would otherwise pass this test by finding nothing.
        expect(declared.length, greaterThanOrEqualTo(4), reason: subject.path);
        for (final String field in declared) {
          expect(
            source.contains(RegExp('widget\\.$field\\b')),
            isTrue,
            reason: '${subject.path}: `$field` is declared and never read',
          );
        }
        fields += declared.length;
      }
      expect(fields, greaterThanOrEqualTo(70));
    });

    test('the field scan really would catch a dropped field, so it is not a ritual', () {
      // The test above passes for all nine, which is either nine backends
      // reading everything they declare or a scan that cannot fail. This runs
      // it over a source with one field renamed so that nothing reads it any
      // more -- the exact shape of a property added to a backend and never
      // wired through -- and asserts that the scan both finds the field and
      // finds it unread.
      final String mutated = _source('lib/src/native/backends/native_toolbar.dart')
          .replaceAll('final bool translucent;', 'final bool dropped;');
      expect(_widgetFields(mutated), contains('dropped'));
      expect(mutated.contains(RegExp(r'widget\.dropped\b')), isFalse);
      // And the same scan still sees the fields that *are* read, so the
      // mutation is what failed rather than the regex.
      expect(mutated.contains(RegExp(r'widget\.items\b')), isTrue);
    });

    test('a view that cannot fall back is permanently in the state null means', () {
      // What `fallbackReason` even means for the web view and the map view,
      // which have no composed form to fall back *to*: null means "the system
      // control can express this", and a view with no reason is a view that
      // answers null to everything. `describeFallback` of a map with no true
      // entry is the same answer, which is why a backend with nothing to
      // decline is written as no function rather than as a function returning
      // null -- the two are the same value.
      expect(CupertinoNativeBackend.describeFallback(<String, bool>{}), isNull);
      expect(
        CupertinoNativeBackend.describeFallback(<String, bool>{'never happens': false}),
        isNull,
      );
    });

    test('the gate for these nine is the platform list, not the configuration', () {
      // Which of the two decides is the question the seven raise, and this is
      // the answer: `CupertinoNativeControl`'s platform lists, plus the OS
      // minimum for the three that declare one. The expected membership here
      // is hand-written rather than read from the lists, so this is a second
      // statement of where each view belongs and not a restatement of
      // `_computeSupportedControls`.
      //
      // Under `flutter test` the FFI bridge is not linked into the process, so
      // no version can be read and a control that declares a minimum is left
      // out rather than assumed in -- which is why the minimum appears below
      // as "declares one at all" rather than as a comparison. On a Mac that
      // excludes nothing in this file; on an iOS runner it excludes the paste
      // control, the content-unavailable view and the calendar.
      expect(NativeBindings.osVersion, isNull);
      final bool apple = Platform.isIOS || Platform.isMacOS;
      final bool mac = CupertinoNativeBackend.isAppKit;

      for (final _Subject subject in _subjects) {
        final bool declared = mac ? subject.macOS : subject.ios;
        final CupertinoOSVersion? minimum = mac
            ? subject.control.minimumMacOS
            : subject.control.minimumIOS;
        expect(
          CupertinoNativeBackend.supportedControls.contains(subject.control),
          apple && declared && minimum == null,
          reason: '${subject.control.name} on ${Platform.operatingSystem}',
        );
      }
    });

    test("the web view's one documented drop has no reason to carry it", () {
      // `scrollEnabled` has no `scrollView` to reach on macOS and is ignored
      // there -- the one field in these nine backends that a system class
      // genuinely does not express. It is not a fallback reason, and could not
      // be one: a reason sends a widget to its composed form, and a web view
      // has none, so declining would mean showing the "no web view here"
      // placeholder to a Mac that has WKWebView. A dropped flag is the better
      // of the two answers, and it is documented rather than silent.
      //
      // So on a Mac the control stays on the native path whatever the caller
      // sets, and the only way off it is `CupertinoNativeRendering`. That is
      // the decision; these two assertions are its two halves.
      expect(
        CupertinoNativeBackend.supportedControls.contains(CupertinoNativeControl.webView),
        Platform.isIOS || Platform.isMacOS,
      );
      expect(
        _source('lib/src/native/backends/native_web_view.dart'),
        isNot(contains('static String? fallbackReason')),
      );
    });

    testWidgets('all nine answer false under flutter test, and no later branch runs', (
      WidgetTester tester,
    ) async {
      // `shouldRenderNatively` checks `isAvailable` first, and it is false
      // here, so the platform list, the `fallback` argument and the
      // `CupertinoNativeRendering` scope are all unreachable from this process
      // -- including for the two subjects that *do* produce a reason. Passing
      // a reason that would veto, inside a scope that would veto, cannot be
      // distinguished from passing neither. This pins the only answer a test
      // run can see; the precedence between those branches needs a device.
      late BuildContext captured;
      await tester.pumpWidget(
        CupertinoNativeRendering(
          mode: CupertinoNativeRenderingMode.never,
          child: Builder(
            builder: (BuildContext context) {
              captured = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      for (final _Subject subject in _subjects) {
        expect(
          CupertinoNativeBackend.shouldRenderNatively(captured, subject.control),
          isFalse,
          reason: subject.control.name,
        );
        expect(
          CupertinoNativeBackend.shouldRenderNatively(
            captured,
            subject.control,
            fallback: 'a reason',
          ),
          isFalse,
          reason: subject.control.name,
        );
      }
    });
  });
}
