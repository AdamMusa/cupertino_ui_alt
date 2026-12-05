// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Tranche 8: the fallback decisions of the text-editing family.
//
// `fallbackReason` is where this package keeps its promise that nothing is
// silently dropped. A null answer means "the system control can express this
// configuration", so a *missing* entry is not a missing test — it is a
// property the caller set, the native field will never honour, and nothing on
// the screen will mention. Under `flutter test` the backend is off and both
// answers render upstream's `EditableText`, so no widget test here or upstream
// can tell a right answer from a wrong one. Only these tests can.
//
// `test/native/editing_model_test.dart` already covers the multiline routing —
// `multiline`, `searchStyle`, and the `maxLines`/`minLines`/`expands` entries
// that hang off them. This file covers the rest of
// `NativeCupertinoTextField.fallbackReason`, all of
// `NativeCupertinoSearchBar.fallbackReason`, and the deliberate *absence* of
// either on the token field and the combo box.
//
// Four things here are worth more than the per-flag table:
//
//  * **The conditional entries.** Most are a plain `x != null`; two are not,
//    and a wrong `&&` in one of those is a property dropped in silence.
//  * **The entries whose default is not null** — `cursorWidth: 2.0`,
//    `enableInteractiveSelection: true`, `obscuringCharacter: '•'` and the
//    whole default `BoxDecoration`. "Differs from the default", read
//    backwards, either sends every plain field to the Flutter painter or never
//    fires at all; both are invisible without a test, so both directions are
//    asserted for each.
//  * **The join.** Two wrong properties must name both, in the order the map
//    declares them. The test does not spell the strings out: it asserts that
//    the two-reason answer *is* the two one-reason answers joined, which pins
//    the order and proves each single answer is exactly one entry.
//  * **Three gaps found while writing this**, each left in place and marked
//    `skip:` with the reason. They are reported rather than fixed; this file
//    changes nothing under `lib/`.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_search_bar.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_text_field.dart';
import 'package:cupertino_ui_alt/src/native/ffi/native_bindings.dart';
import 'package:cupertino_ui_alt/src/native/generated/cupertino_native.g.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A context menu that is not the one [CupertinoTextField] installs itself.
Widget ownContextMenu(BuildContext context, EditableTextState state) {
  return const SizedBox.shrink();
}

/// [NativeCupertinoTextField.fallbackReason] with every argument at the value
/// a plainly configured single-line [CupertinoTextField] passes, so each test
/// names only the property it is about.
///
/// The defaults are read off the call site in `lib/src/text_field.dart`. Four
/// of them are not null-or-false there and are the reason this helper exists:
/// `maxLines: 1`, `cursorWidth: 2.0`, `enableInteractiveSelection: true` and
/// `obscuringCharacter: '•'`, plus `defaultContextMenu: true` for the builder
/// upstream installs when the caller names none. [decoration] defaults to null
/// rather than to upstream's rounded box; the real default is asserted
/// expressible in its own test below.
String? reasonFor({
  bool multiline = false,
  bool searchStyle = false,
  Object? inputFormatters,
  int? maxLines = 1,
  int? minLines,
  bool expands = false,
  Object? prefix,
  Object? suffix,
  Object? strutStyle,
  Object? selectionControls,
  Object? contextMenuBuilder,
  Object? spellCheckConfiguration,
  Object? magnifierConfiguration,
  Object? contentInsertionConfiguration,
  Object? undoController,
  Object? scrollController,
  Object? restorationId,
  bool? showCursor,
  double cursorWidth = 2.0,
  double? cursorHeight,
  bool enableInteractiveSelection = true,
  Object? obscuringCharacter = '•',
  Object? textAlignVertical,
  BoxDecoration? decoration,
  bool defaultContextMenu = true,
}) {
  return NativeCupertinoTextField.fallbackReason(
    multiline: multiline,
    searchStyle: searchStyle,
    inputFormatters: inputFormatters,
    maxLines: maxLines,
    minLines: minLines,
    expands: expands,
    prefix: prefix,
    suffix: suffix,
    strutStyle: strutStyle,
    selectionControls: selectionControls,
    contextMenuBuilder: contextMenuBuilder,
    spellCheckConfiguration: spellCheckConfiguration,
    magnifierConfiguration: magnifierConfiguration,
    contentInsertionConfiguration: contentInsertionConfiguration,
    undoController: undoController,
    scrollController: scrollController,
    restorationId: restorationId,
    showCursor: showCursor,
    cursorWidth: cursorWidth,
    cursorHeight: cursorHeight,
    enableInteractiveSelection: enableInteractiveSelection,
    obscuringCharacter: obscuringCharacter,
    textAlignVertical: textAlignVertical,
    decoration: decoration,
    defaultContextMenu: defaultContextMenu,
  );
}

/// One plainly configured field per property a system field cannot honour,
/// each with that one property set and nothing else.
///
/// The decoration entries are deliberately absent: a decoration is read rather
/// than counted, several of its shapes collapse into one reason, and it has a
/// group of its own below. The line-count entries are absent too — they belong
/// to the multiline routing, which `editing_model_test.dart` covers.
Map<String, String?> oneWrongProperty() {
  return <String, String?>{
    'inputFormatters': reasonFor(
      inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
    ),
    'prefix': reasonFor(prefix: const Text('@')),
    'suffix': reasonFor(suffix: const Text('kg')),
    'strutStyle': reasonFor(strutStyle: const StrutStyle(fontSize: 12.0)),
    'selectionControls': reasonFor(selectionControls: emptyTextSelectionControls),
    'contextMenuBuilder': reasonFor(
      contextMenuBuilder: ownContextMenu,
      defaultContextMenu: false,
    ),
    'spellCheckConfiguration': reasonFor(
      spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
    ),
    'magnifierConfiguration': reasonFor(
      magnifierConfiguration: TextMagnifierConfiguration.disabled,
    ),
    'contentInsertionConfiguration': reasonFor(
      contentInsertionConfiguration: ContentInsertionConfiguration(
        onContentInserted: (KeyboardInsertedContent content) {},
      ),
    ),
    'undoController': reasonFor(undoController: UndoHistoryController()),
    'scrollController': reasonFor(scrollController: ScrollController()),
    'restorationId': reasonFor(restorationId: 'the-field'),
    'showCursor': reasonFor(showCursor: true),
    'cursorWidth': reasonFor(cursorWidth: 3.0),
    'cursorHeight': reasonFor(cursorHeight: 20.0),
    'enableInteractiveSelection': reasonFor(enableInteractiveSelection: false),
    'obscuringCharacter': reasonFor(obscuringCharacter: '*'),
    'textAlignVertical': reasonFor(textAlignVertical: TextAlignVertical.top),
  };
}

void main() {
  group('a plain field asks for nothing a system control cannot do', () {
    test('a single-line text field with nothing set is expressible', () {
      // The empty case, and the one that decides whether any of this is worth
      // having: if the common configuration had a reason, the native path
      // would be dead code and every other test here would be describing a
      // feature nobody reaches.
      expect(reasonFor(), isNull);
    });

    test('so is a search field, which is the same contract in search chrome', () {
      expect(reasonFor(searchStyle: true), isNull);
    });

    test('the decoration a CupertinoTextField actually defaults to is expressible', () {
      // Read off the widget rather than rebuilt here, so a change to
      // upstream's default decoration reaches this test instead of going
      // around it. It is a fill plus a uniform hairline border, and that is
      // exactly what backgroundColor/borderColor/borderWidth/borderRadius on
      // the wire can draw.
      final BoxDecoration? standard = const CupertinoTextField().decoration;
      expect(standard, isNotNull, reason: 'the default stopped being a decoration');
      expect(reasonFor(decoration: standard), isNull);
      // And the borderless constructor, whose default is no decoration at all.
      expect(const CupertinoTextField.borderless().decoration, isNull);
    });

    test('an enabled search bar is expressible', () {
      expect(NativeCupertinoSearchBar.fallbackReason(enabled: true), isNull);
    });
  });

  group('one property the system field cannot honour, one reason', () {
    test('every one of them takes the field off the native path', () {
      final Map<String, String?> reasons = oneWrongProperty();
      for (final MapEntry<String, String?> entry in reasons.entries) {
        expect(
          entry.value,
          isNotNull,
          reason: '${entry.key} was accepted, so a field that sets it loses it',
        );
      }
    });

    test('and each of them has a reason of its own', () {
      // What keeps the loop above from being a ritual. If the entries were
      // ever collapsed into one catch-all reason — or if two properties were
      // written against the same map key, which in a Dart map literal means
      // the second silently replaces the first — every assertion above would
      // still pass while the answer had stopped saying which property it was.
      final Map<String, String?> reasons = oneWrongProperty();
      expect(reasons.values.toSet(), hasLength(reasons.length));
    });
  });

  group('the entries that are conditional on another argument', () {
    test('the context menu upstream installs itself is not a reason', () {
      // `defaultContextMenu` is the caller saying "that builder is the one
      // CupertinoTextField put there, not mine". The system field has its own
      // edit menu, which is what upstream's default builder draws an imitation
      // of, so the two agree and there is nothing to express.
      expect(reasonFor(contextMenuBuilder: ownContextMenu), isNull);
      // The pair is not independent: the call site computes
      // `defaultContextMenu` from the builder, so (true, a custom builder) is
      // a combination only a test can make. It is read as "default", above.
      expect(reasonFor(contextMenuBuilder: ownContextMenu, defaultContextMenu: false), isNotNull);
    });

    test('a builder is needed for a custom menu to be a reason at all', () {
      // Both halves of the `&&`, one at a time. Neither alone refuses.
      expect(reasonFor(defaultContextMenu: false), isNull);
      expect(reasonFor(contextMenuBuilder: ownContextMenu, defaultContextMenu: true), isNull);
    });

    test('a field asked for no context menu at all is refused', () {
      // A null `contextMenuBuilder` is not "the default" — upstream's default
      // is a builder, and null means *suppress the menu*: EditableText builds
      // its selection overlay with `contextMenuBuilder: null` and no toolbar
      // is ever shown. The native field has no way to say that; there is no
      // context-menu member anywhere in TextFieldProperties. So
      // `CupertinoTextField(contextMenuBuilder: null)` renders a UITextField
      // that shows the system edit menu on long press, which is the property
      // being dropped in silence that this function exists to prevent.
      //
      // The entry reads `!defaultContextMenu && contextMenuBuilder != null`,
      // and the second half is what lets this through: with no builder there
      // is nothing to compare, and the absence is read as agreement.
      expect(reasonFor(contextMenuBuilder: null, defaultContextMenu: false), isNotNull);
    }, skip: '#60: Found by this test: a suppressed context menu is not a fallback '
        'reason, so CupertinoTextField(contextMenuBuilder: null) silently gets '
        'the system edit menu back. Reported; lib/ not touched.');

    test('the two line-count conditionals belong to the multiline routing', () {
      // Not duplicated here — `editing_model_test.dart` owns them. What is
      // worth pinning from this side is that `expands` is unreachable through
      // the widget: upstream asserts expands implies maxLines == null, which
      // the call site reads as multiline, which switches the entry off. So the
      // reason can only fire for a caller of fallbackReason that is not
      // CupertinoTextField, and the assertion is what guarantees that.
      expect(() => CupertinoTextField(expands: true), throwsAssertionError);
      expect(reasonFor(maxLines: null, expands: true), isNotNull);
      expect(reasonFor(multiline: true, maxLines: null, expands: true), isNull);
    });
  });

  group('a default that is not null, read in both directions', () {
    // Three entries say "differs from the default" rather than "is set". Each
    // is asserted twice, because a comparison written backwards passes one
    // direction and fails the other: a field at the default must be
    // expressible, and the same field one step off it must not. One direction
    // alone would be green for `cursorWidth == 2.0` as easily as for
    // `cursorWidth != 2.0`.

    test('the default cursor width is not a reason and any other width is', () {
      expect(reasonFor(cursorWidth: 2.0), isNull);
      expect(reasonFor(cursorWidth: 3.0), isNotNull);
      expect(reasonFor(cursorWidth: 0.0), isNotNull);
      // Compared as a double, so the int literal upstream's callers often pass
      // is the default and not a near miss.
      expect(reasonFor(cursorWidth: 2), isNull);
      expect(reasonFor(cursorWidth: 2.5), isNotNull);
    });

    test('interactive selection on is not a reason and off is', () {
      // Inverted against the other two: the flag is a bool, so the entry is
      // `!enableInteractiveSelection` and the mistake to catch is a missing
      // `!` rather than a wrong `!=`.
      expect(reasonFor(enableInteractiveSelection: true), isNull);
      expect(reasonFor(enableInteractiveSelection: false), isNotNull);
    });

    test('the system bullet is not a reason and another character is', () {
      // UITextField's secure entry draws its own bullet and takes no
      // substitute, so only a caller who asked for a different one loses
      // something. A null reads as "not set" for the search field's sake,
      // which passes null where CupertinoTextField always passes a string.
      expect(reasonFor(obscuringCharacter: '•'), isNull);
      expect(reasonFor(obscuringCharacter: null), isNull);
      expect(reasonFor(obscuringCharacter: '*'), isNotNull);
      expect(reasonFor(obscuringCharacter: '●'), isNotNull);
    });

    test('a cursor height or an explicit showCursor is a reason at any value', () {
      // The neighbours of cursorWidth, to show the "differs from the default"
      // reading is not applied where there is no default to differ from.
      // `showCursor: true` is what the system field does anyway and is still a
      // reason: upstream's showCursor drives the blink, and the native field
      // has no property for it, so agreeing by accident is not expressing it.
      expect(reasonFor(cursorHeight: null), isNull);
      expect(reasonFor(cursorHeight: 2.0), isNotNull);
      expect(reasonFor(showCursor: true), isNotNull);
      expect(reasonFor(showCursor: false), isNotNull);
    });
  });

  group('the decoration, the one argument looked into rather than counted', () {
    test('a fill and a uniform border are what the native field can draw', () {
      expect(reasonFor(decoration: const BoxDecoration()), isNull);
      expect(reasonFor(decoration: const BoxDecoration(color: Color(0xFFFFFFFF))), isNull);
      expect(
        reasonFor(
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFFF),
            border: Border.all(width: 2.0),
            borderRadius: BorderRadius.circular(8.0),
          ),
        ),
        isNull,
      );
    });

    test('a border whose sides differ is not', () {
      // Four sides go down the wire as one colour and one width, so a border
      // that is not uniform cannot be sent. Width, colour and style each
      // count, because `isUniform` is all three.
      expect(
        reasonFor(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(width: 2.0), bottom: BorderSide(width: 1.0)),
          ),
        ),
        isNotNull,
      );
      expect(
        reasonFor(
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: Color(0xFF000000)),
              bottom: BorderSide(color: Color(0xFFFF0000)),
              left: BorderSide(color: Color(0xFF000000)),
              right: BorderSide(color: Color(0xFF000000)),
            ),
          ),
        ),
        isNotNull,
      );
      // A single side is a border three of whose sides are BorderSide.none,
      // which is not uniform either — an underlined field keeps the painter.
      expect(
        reasonFor(
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(width: 1.0))),
        ),
        isNotNull,
      );
    });

    test('a gradient, an image and a shadow are each a reason', () {
      expect(
        reasonFor(
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: <Color>[Color(0xFF000000), Color(0xFFFFFFFF)]),
          ),
        ),
        isNotNull,
      );
      expect(
        reasonFor(
          decoration: const BoxDecoration(image: DecorationImage(image: AssetImage('a.png'))),
        ),
        isNotNull,
      );
      expect(
        reasonFor(
          decoration: const BoxDecoration(boxShadow: <BoxShadow>[BoxShadow(blurRadius: 4.0)]),
        ),
        isNotNull,
      );
    });

    test('all three of them together are still one reason', () {
      // Surprising but correct, and the reason it is worth a test: the three
      // share a map entry, so a decoration wrong in three ways says so once
      // while a decoration wrong in two *different* ways — unpaintable fill
      // and mismatched border — says so twice. The count of reasons is not
      // the count of mistakes.
      final String? three = reasonFor(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: <Color>[Color(0xFF000000), Color(0xFFFFFFFF)]),
          image: DecorationImage(image: AssetImage('a.png')),
          boxShadow: <BoxShadow>[BoxShadow(blurRadius: 4.0)],
        ),
      );
      final String? one = reasonFor(
        decoration: const BoxDecoration(boxShadow: <BoxShadow>[BoxShadow(blurRadius: 4.0)]),
      );
      expect(three, one);
      expect(
        reasonFor(
          decoration: const BoxDecoration(
            boxShadow: <BoxShadow>[BoxShadow(blurRadius: 4.0)],
            border: Border(top: BorderSide(width: 2.0), bottom: BorderSide(width: 1.0)),
          ),
        ),
        '$one, ${reasonFor(decoration: const BoxDecoration(
          border: Border(top: BorderSide(width: 2.0), bottom: BorderSide(width: 1.0)),
        ))}',
      );
    });

    test('a decoration that is not a rectangle, or not a Border, is refused', () {
      // Three shapes a BoxDecoration can take that the wire cannot carry and
      // that no entry asks about. The wire has backgroundColor, borderColor,
      // borderWidth and one borderRadius, and the call site in
      // `lib/src/text_field.dart` reads the radius through
      // `switch (decoration?.borderRadius) { final BorderRadius value => ... }`
      // and the border through `switch (decoration?.border) { final Border
      // border => border.top, _ => null }` — so anything directional falls
      // through to null and is dropped where it is read, with no reason given.
      //
      //  * a circle is drawn as a rectangle with square corners;
      //  * a uniform BorderDirectional is uniform, so it passes the border
      //    entry, and then loses its border entirely;
      //  * a BorderRadiusDirectional loses its rounding.
      expect(reasonFor(decoration: const BoxDecoration(shape: BoxShape.circle)), isNotNull);
      expect(
        reasonFor(
          decoration: const BoxDecoration(
            border: BorderDirectional(
              top: BorderSide(width: 2.0),
              bottom: BorderSide(width: 2.0),
              start: BorderSide(width: 2.0),
              end: BorderSide(width: 2.0),
            ),
          ),
        ),
        isNotNull,
      );
      expect(
        reasonFor(
          decoration: const BoxDecoration(
            borderRadius: BorderRadiusDirectional.horizontal(start: Radius.circular(8.0)),
          ),
        ),
        isNotNull,
      );
    }, skip: '#60: Found by this test: shape, BorderDirectional and '
        'BorderRadiusDirectional are all expressible as far as this function is '
        'concerned and are then discarded by the call site. Reported; lib/ not '
        'touched.');

    test('a blend mode is refused', () {
      // The fourth of the same kind, separate because it is the one a caller
      // is most likely to reach for deliberately: `backgroundBlendMode` makes
      // the fill composite against what is behind it, and the wire carries one
      // flat backgroundColor.
      expect(
        reasonFor(
          decoration: const BoxDecoration(
            color: Color(0x80FFFFFF),
            backgroundBlendMode: BlendMode.multiply,
          ),
        ),
        isNotNull,
      );
    }, skip: '#60: Found by this test: backgroundBlendMode has no entry, so the fill '
        'is sent as an ordinary colour. Reported; lib/ not touched.');
  });

  group('reasons that fire together', () {
    test('two wrong properties name both, in the order the map declares them', () {
      // Asserted as a composition rather than as a spelled-out string: the
      // two-reason answer must be the two one-reason answers joined with ', '.
      // That pins the order — map order, not argument order — and it also
      // proves each one-reason answer is exactly one entry, which no amount of
      // `contains` would.
      final String? both = reasonFor(prefix: const Text('@'), cursorWidth: 3.0);
      expect(both, '${reasonFor(prefix: const Text('@'))}, ${reasonFor(cursorWidth: 3.0)}');
      // Passing them the other way round changes nothing: the order is the
      // order the entries are written in the function, which is the order the
      // properties appear in CupertinoTextField's own constructor.
      expect(reasonFor(cursorWidth: 3.0, prefix: const Text('@')), both);
    });

    test('three of them keep the same order', () {
      final String? all = reasonFor(
        inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
        restorationId: 'the-field',
        textAlignVertical: TextAlignVertical.top,
      );
      expect(
        all,
        '${reasonFor(inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ])}, '
            '${reasonFor(restorationId: 'the-field')}, '
            '${reasonFor(textAlignVertical: TextAlignVertical.top)}',
      );
    });

    test('a field wrong in every way reports every one of them', () {
      // The other end of the empty case. Length is the assertion that matters:
      // an answer this long cannot be one entry misfiring, and an answer that
      // fell silent would be the function having stopped looking.
      final Map<String, String?> each = oneWrongProperty();
      final String? everything = reasonFor(
        inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
        prefix: const Text('@'),
        suffix: const Text('kg'),
        strutStyle: const StrutStyle(fontSize: 12.0),
        selectionControls: emptyTextSelectionControls,
        contextMenuBuilder: ownContextMenu,
        defaultContextMenu: false,
        spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
        magnifierConfiguration: TextMagnifierConfiguration.disabled,
        contentInsertionConfiguration: ContentInsertionConfiguration(
          onContentInserted: (KeyboardInsertedContent content) {},
        ),
        undoController: UndoHistoryController(),
        scrollController: ScrollController(),
        restorationId: 'the-field',
        showCursor: true,
        cursorWidth: 3.0,
        cursorHeight: 20.0,
        enableInteractiveSelection: false,
        obscuringCharacter: '*',
        textAlignVertical: TextAlignVertical.top,
      );
      expect(everything, each.values.join(', '));
    });

    test('the joined answer cannot be split back into its reasons', () {
      // Worth knowing before anyone tries. describeFallback joins with ', '
      // and several of the text field's own reasons contain ', ' inside them,
      // so one reason can arrive looking like two. Nothing in the package
      // parses it — shouldRenderNatively reads only whether it is null, and
      // the text is never shown anywhere — and this is the test that says so
      // to whoever reaches for `split`.
      final String? one = reasonFor(prefix: const Text('@'));
      expect(one, isNotNull);
      expect(one!.split(', ').length, greaterThan(1));
    });

    test('a map of reasons that are all absent is null, not an empty string', () {
      // Underneath all of the above. A null answer is what every call site
      // tests against, so describeFallback returning '' for a field with
      // nothing wrong would send every widget in the package to the Flutter
      // painter — and the map here is not empty, so it is the values being
      // false that produce the null.
      expect(
        CupertinoNativeBackend.describeFallback(<String, bool>{
          'a reason that is not present': false,
          'nor is this one': false,
        }),
        isNull,
      );
    });
  });

  group('the search bar, which asks one question about the running system', () {
    test('a disabled bar is refused where the running version is unknown', () {
      // UISearchBar.isEnabled is iOS 16.4, newer than this plugin's floor, so
      // a bar asked to be disabled on an older system would reach UIKit and
      // stay usable. Under `flutter test` the FFI bridge is not linked into
      // the test host, so the version reading is null and this is the
      // `running == null` arm — which the first two assertions pin, because a
      // test that silently changed arms would still be green while no longer
      // testing what its name says.
      expect(NativeBindings.isAvailable, isFalse);
      expect(NativeBindings.osVersion, isNull);
      expect(NativeCupertinoSearchBar.fallbackReason(enabled: false), isNotNull);
      // And the half that is about the value, not the system: an enabled bar
      // has nothing to express whatever the version, because isEnabled
      // defaults to true.
      expect(NativeCupertinoSearchBar.fallbackReason(enabled: true), isNull);
    });

    test('the 16.4 comparison itself cannot be reached from a test', () {
      // The other two arms — a system older than 16.4 and one new enough —
      // need a non-null reading, and there is no seam to inject one:
      // fallbackReason reads NativeBindings.osVersion itself, and that reads
      // the process. So this is as close as a test gets: the comparison the
      // gate would make, made here, the right way round. A `<=` in the
      // function would disable the native bar on exactly 16.4.
      expect(const CupertinoOSVersion(16, 3) < const CupertinoOSVersion(16, 4), isTrue);
      expect(const CupertinoOSVersion(16, 4) < const CupertinoOSVersion(16, 4), isFalse);
      expect(const CupertinoOSVersion(17) < const CupertinoOSVersion(16, 4), isFalse);
    });

    test('the bar has fourteen properties, and one of them needs the gate', () {
      // The function's doc counts the schema: fourteen properties, of which
      // isEnabled alone is newer than the iOS 15 floor. A fifteenth is a
      // property whoever adds it has to make the same judgement about, and
      // this count is how they are told. It is the only tripwire available —
      // the rest of the claim is about UIKit and lives in the header.
      expect((SearchBarProperties().encode() as List<Object?>).length, 14);
    });
  });

  group('the token field and the combo box, which refuse nothing at all', () {
    // Neither backend has a `fallbackReason`, and neither omission is an
    // oversight: both files say in prose that every field of their schema
    // lands on a real AppKit property older than the macOS 11 floor, so no
    // instance of either can be inexpressible. They are reached by platform
    // instead — `shouldRenderNatively` answers false off macOS, because UIKit
    // has neither control.
    //
    // An absence cannot be asserted directly; Dart has no way to ask for a
    // static that is not there. What is pinned here is the claim the absence
    // rests on, which is a count over a schema, plus the second half of the
    // claim: that nothing about the *host* can take the native path away
    // either, since neither control carries a version minimum.
    //
    // One gap is documented in native_combo_box.dart rather than refused:
    // ComboBoxProperties has no selection range where TextFieldProperties has
    // selectionStart and selectionEnd, so Dart cannot place the caret in a
    // combo box. With no fallbackReason there is nothing to notice it.

    test('a combo box is eleven properties, all of them expressible', () {
      expect((ComboBoxProperties().encode() as List<Object?>).length, 11);
    });

    test('a token field is ten properties, all of them expressible', () {
      expect((TokenFieldProperties().encode() as List<Object?>).length, 10);
    });

    test('and neither control is gated on a system version', () {
      // A minimum here would mean a host that cannot run the control, which
      // is the one thing besides configuration that takes the native path
      // away. Both are older than the floor, so both are null — and a future
      // minimum on either would land next to this test.
      expect(CupertinoNativeControl.comboBox.minimumMacOS, isNull);
      expect(CupertinoNativeControl.comboBox.minimumIOS, isNull);
      expect(CupertinoNativeControl.tokenField.minimumMacOS, isNull);
      expect(CupertinoNativeControl.tokenField.minimumIOS, isNull);
    });

    test('a text field can be told where the caret is, which is the difference', () {
      // The sibling comparison in the group's note, made testable from the
      // side that has the property: the selection crosses for a text field.
      // Its absence from ComboBoxProperties is compile-checked by there being
      // no field of that name to write here.
      final TextFieldProperties field = TextFieldProperties(selectionStart: 2, selectionEnd: 5);
      expect((field.encode() as List<Object?>)[3], 2);
      expect((field.encode() as List<Object?>)[4], 5);
    });
  });
}
