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
//    `skip:` with the reason. Tranche 9 fixed all three as #60, so the three
//    tests run now and the groups around them have grown: the decoration
//    group covers the two halves of "one corner radius" and the two kinds of
//    border geometry separately, and the context-menu group covers a
//    suppressed menu as a reason of its own. Added in the same tranche, for
//    #61: the search field's own three reasons, which were a map inlined in
//    `_buildNative` that no test could reach, and are now
//    `NativeCupertinoTextField.searchFallbackReason`.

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

/// [NativeCupertinoTextField.searchFallbackReason] with every argument at the
/// value [CupertinoSearchTextField] gives it when the caller names nothing, so
/// each test names only the property it is about.
///
/// Every default is read off a default-constructed widget rather than restated
/// here, so a change to one of them reaches these tests instead of going
/// around them. That is why the parameters are nullable where the function's
/// own are not: `itemColor` and `itemSize` have no null to mean "default", and
/// `plain.itemColor` is not a constant expression.
///
/// The function itself keeps all eight required, deliberately: a property
/// added to the search field has to be answered at the call site in
/// `lib/src/search_field.dart` rather than defaulting to "expressible", which
/// is the whole failure #70 is about.
String? searchReasonFor({
  Object? onSuffixTap,
  Widget? prefixIcon,
  Widget? suffixIcon,
  Color? backgroundColor,
  Object? borderRadius,
  Object? decoration,
  Color? itemColor,
  double? itemSize,
}) {
  const CupertinoSearchTextField plain = CupertinoSearchTextField();
  return NativeCupertinoTextField.searchFallbackReason(
    onSuffixTap: onSuffixTap,
    prefixIcon: prefixIcon ?? plain.prefixIcon,
    suffixIcon: suffixIcon ?? plain.suffixIcon,
    backgroundColor: backgroundColor,
    borderRadius: borderRadius,
    decoration: decoration,
    itemColor: itemColor ?? plain.itemColor,
    itemSize: itemSize ?? plain.itemSize,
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

    test('the two ways of not having the default menu are two reasons, not one', () {
      // This used to be one entry reading `!defaultContextMenu &&
      // contextMenuBuilder != null`, and the test here asserted that neither
      // half alone refused -- which is how `contextMenuBuilder: null` got
      // through. There are two entries now, and they are not the same answer:
      // a reason that could not tell "your menu" from "no menu" would be
      // telling whoever reads it the wrong thing about the field they wrote.
      final String? custom = reasonFor(
        contextMenuBuilder: ownContextMenu,
        defaultContextMenu: false,
      );
      final String? suppressed = reasonFor(defaultContextMenu: false);
      expect(custom, isNotNull);
      expect(suppressed, isNotNull);
      expect(custom, isNot(suppressed));
      // And the half that still is not a reason: upstream's own builder, which
      // is what `defaultContextMenu: true` means, whatever is passed beside it.
      expect(reasonFor(contextMenuBuilder: ownContextMenu, defaultContextMenu: true), isNull);
      expect(reasonFor(), isNull);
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
      // The entry used to read `!defaultContextMenu && contextMenuBuilder !=
      // null`, and the second half was what let this through: with no builder
      // there was nothing to compare, and the absence was read as agreement.
      //
      // The reading of null was checked in the SDK before the entry was split:
      // `EditableText._createSelectionOverlay` passes `contextMenuBuilder:
      // null` straight to `TextSelectionOverlay`, whose `showToolbar` returns
      // before inserting anything when its builder is null, and whose
      // `_handleSelectionChanged` disposes the overlay outright when the
      // builder and `selectionControls` are both null. No toolbar either way.
      expect(reasonFor(contextMenuBuilder: null, defaultContextMenu: false), isNotNull);
    });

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
      // Three shapes a BoxDecoration can take that the wire cannot carry. The
      // wire has backgroundColor, borderColor, borderWidth and one
      // borderRadius, and the call site in `lib/src/text_field.dart` used to
      // read the radius through `switch (decoration?.borderRadius) { final
      // BorderRadius value => ... }` and the border through `switch
      // (decoration?.border) { final Border border => border.top, _ => null }`
      // — so anything directional fell through to null and was dropped where
      // it was read, with no reason given.
      //
      //  * a circle is drawn as a rectangle with square corners;
      //  * a BorderRadiusDirectional lost its rounding, unless its corners all
      //    agree — which is resolved now rather than refused.
      //
      // The uniform `BorderDirectional` that used to be the third item here
      // is no longer refused either: #70 fixed the cast that made one throw,
      // both border classes render, and the call sites read `top` off a
      // uniform one of either. See the group at the end of this file.
      expect(reasonFor(decoration: const BoxDecoration(shape: BoxShape.circle)), isNotNull);
      expect(
        reasonFor(
          decoration: const BoxDecoration(
            borderRadius: BorderRadiusDirectional.horizontal(start: Radius.circular(8.0)),
          ),
        ),
        isNotNull,
      );
    });

    test('an uneven border is refused whichever class it is', () {
      // This test used to assert that a *uniform* BorderDirectional was
      // refused for being directional, with its own reason, distinct from the
      // uneven-border one. #70 removed that: the only thing left refused is
      // unevenness, and `isUniform` is declared on `BoxBorder`, so the one
      // entry answers for both classes. That is what is pinned now.
      final String? directional = reasonFor(
        decoration: const BoxDecoration(
          border: BorderDirectional(top: BorderSide(width: 2.0), start: BorderSide(width: 1.0)),
        ),
      );
      final String? uneven = reasonFor(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(width: 2.0), bottom: BorderSide(width: 1.0)),
        ),
      );
      expect(directional, isNotNull);
      expect(uneven, isNotNull);
      // One reason, not two: the same sentence for the same fault.
      expect(directional, uneven);
      // And an uneven directional border says it once rather than twice. The
      // assertion this replaces expected `'$uneven, $directional'`, from when
      // unevenness and directionality were two entries that could both fire.
      expect(directional, isNot(contains('$uneven, ')));
    });

    test('a directional radius whose corners all agree is resolved, not refused', () {
      // The other half of the judgement in #60, and the half that survived it.
      // A BorderDirectional was refused outright at the time, because
      // CupertinoTextField's own build method read
      // `widget.decoration?.border as Border?` before any of this was reached
      // and threw on one — so there was no painted rendering for a native one
      // to match. #70 moved that cast, so the border is resolved now too, by
      // the same argument this test makes for the radius. The wire carries one
      // radius, so a directional radius whose four corners agree is a radius
      // the system field can draw and the call sites resolve it.
      expect(
        reasonFor(
          decoration: const BoxDecoration(borderRadius: BorderRadiusDirectional.all(
            Radius.circular(8.0),
          )),
        ),
        isNull,
      );
      expect(
        reasonFor(
          decoration: const BoxDecoration(
            borderRadius: BorderRadiusDirectional.horizontal(
              start: Radius.circular(8.0),
              end: Radius.circular(8.0),
            ),
          ),
        ),
        isNull,
      );
    });

    test('one corner radius is two claims, and the reason says which one failed', () {
      // `borderRadius: radius?.topLeft.x` is the whole of what crosses the
      // wire, so "uniform" here means two things: four corners that agree, and
      // a corner that is circular rather than elliptical. They are two entries
      // and two strings, so a caller is told which of the two they tripped.
      final String? uneven = reasonFor(
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.only(topLeft: Radius.circular(20.0)),
        ),
      );
      final String? elliptical = reasonFor(
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.elliptical(10.0, 4.0)),
        ),
      );
      expect(uneven, isNotNull);
      expect(elliptical, isNotNull);
      expect(uneven, isNot(elliptical));
      // Both at once, in map order. A radius that is elliptical *and* uneven
      // loses two different numbers off the wire and says so twice.
      expect(
        reasonFor(
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.only(topLeft: Radius.elliptical(10.0, 4.0)),
          ),
        ),
        '$uneven, $elliptical',
      );
      // And the directions, which is what `_cornerRadii` reads both of: the
      // same shape written directionally gives the same answers.
      expect(
        reasonFor(
          decoration: const BoxDecoration(
            borderRadius: BorderRadiusDirectional.only(topStart: Radius.circular(20.0)),
          ),
        ),
        uneven,
      );
    });

    test('a radius at zero, and none at all, are both the plain field', () {
      // The empty directions of the two entries above. Neither an absent
      // radius nor BorderRadius.zero has corners that disagree or a corner
      // that is elliptical, and a comparison written backwards — `length < 2`,
      // or `radius.x == radius.y` — would refuse every field in the package.
      expect(reasonFor(decoration: const BoxDecoration()), isNull);
      expect(reasonFor(decoration: const BoxDecoration(borderRadius: BorderRadius.zero)), isNull);
      expect(
        reasonFor(decoration: const BoxDecoration(borderRadius: BorderRadius.all(Radius.zero))),
        isNull,
      );
    });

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
    });

    test('the circle and the blend mode are each a reason of their own', () {
      // Four decoration entries were added at once for #60 and all four had to
      // be distinguishable, for the reason the single-property group states:
      // two keys written the same in a map literal means the second silently
      // replaces the first, and every isNotNull above would still pass.
      final Set<String?> reasons = <String?>{
        reasonFor(decoration: const BoxDecoration(shape: BoxShape.circle)),
        reasonFor(
          decoration: const BoxDecoration(
            color: Color(0x80FFFFFF),
            backgroundBlendMode: BlendMode.multiply,
          ),
        ),
        reasonFor(
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.only(topLeft: Radius.circular(20.0)),
          ),
        ),
        reasonFor(
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.all(Radius.elliptical(10.0, 4.0)),
          ),
        ),
        reasonFor(decoration: const BoxDecoration(border: _OddBorder())),
      };
      // Five entries were added for #60 and one of them — the directional
      // border — was withdrawn by #70, so the fifth member here is the
      // BoxBorder subclass that replaced it.
      expect(reasons, hasLength(5));
      expect(reasons, everyElement(isNotNull));
    });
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

  group('the search field, which has eight questions of its own', () {
    // `NativeCupertinoTextField.searchFallbackReason`. Until #61 this was a
    // map literal inlined in `CupertinoSearchTextField._buildNative`, fed
    // straight to `shouldRenderNatively` and never named — so nothing in the
    // suite could ask it anything, and the two icon reasons it was missing
    // were missing for as long as that was true.

    test('the icons a search field is born with are what the system draws', () {
      // Read off the widget rather than rebuilt here, so a change to the
      // default glyphs reaches this test instead of going around it. These two
      // have to stay expressible: UISearchTextField and NSSearchField draw
      // their own magnifier and their own clear button, and sending ours would
      // draw each of them twice.
      const CupertinoSearchTextField plain = CupertinoSearchTextField();
      expect(
        searchReasonFor(
          onSuffixTap: null,
          prefixIcon: plain.prefixIcon,
          suffixIcon: plain.suffixIcon,
        ),
        isNull,
      );
    });

    test('either icon replaced is a reason, and not the same reason', () {
      const CupertinoSearchTextField plain = CupertinoSearchTextField();
      final String? prefix = searchReasonFor(
        onSuffixTap: null,
        prefixIcon: const Icon(CupertinoIcons.person),
        suffixIcon: plain.suffixIcon,
      );
      final String? suffix = searchReasonFor(
        onSuffixTap: null,
        prefixIcon: plain.prefixIcon,
        suffixIcon: const Icon(CupertinoIcons.clear_thick),
      );
      expect(prefix, isNotNull);
      expect(suffix, isNotNull);
      expect(prefix, isNot(suffix));
      // And both at once, in map order, which is the order the constructor
      // declares them in.
      expect(
        searchReasonFor(
          onSuffixTap: null,
          prefixIcon: const Icon(CupertinoIcons.person),
          suffixIcon: const Icon(CupertinoIcons.clear_thick),
        ),
        '$prefix, $suffix',
      );
    });

    test('the same glyph dressed differently is still not the system\'s', () {
      // The reason the comparison is every field and not just `icon`. The
      // system's magnifier is the system's: it is drawn in the colour and at
      // the size UISearchTextField picks, and `itemColor`/`itemSize` reach it
      // through an IconTheme the native path does not have. So a default glyph
      // given a colour, a size, a weight or a shadow of its own is as
      // inexpressible as a different glyph.
      const CupertinoSearchTextField plain = CupertinoSearchTextField();
      for (final Icon dressed in <Icon>[
        const Icon(CupertinoIcons.search, color: Color(0xFFFF0000)),
        const Icon(CupertinoIcons.search, size: 40.0),
        const Icon(CupertinoIcons.search, weight: 700.0),
        const Icon(CupertinoIcons.search, shadows: <Shadow>[Shadow(blurRadius: 2.0)]),
        const Icon(CupertinoIcons.search, semanticLabel: 'find'),
      ]) {
        expect(
          searchReasonFor(
            onSuffixTap: null,
            prefixIcon: dressed,
            suffixIcon: plain.suffixIcon,
          ),
          isNotNull,
          reason: '$dressed was read as the system magnifier',
        );
      }
      // And a prefixIcon that is not an Icon at all. The slot is typed Widget.
      expect(
        searchReasonFor(
          onSuffixTap: null,
          prefixIcon: const Text('@'),
          suffixIcon: plain.suffixIcon,
        ),
        isNotNull,
      );
    });

    test('the comparison is on what the Icon says, not on which Icon it is', () {
      // The measurement the fix rests on, kept here because the obvious
      // simplification of `isSystemSearchIcon` is `icon == const
      // Icon(CupertinoIcons.search)`, and that is always false. `Icon` does
      // not override `==`, so equality is identity — and const *widget*
      // instances are not canonicalised under `--track-widget-creation`, which
      // is on for debug builds and for `flutter test`. Every widget
      // constructor call gets its own creation location and the location is
      // part of the constant.
      //
      // These two assertions are the only thing in this file that depends on
      // how the test host was compiled, and they name the flag so a failure
      // explains itself: with `--no-track-widget-creation` both are true, and
      // the comparison in `isSystemSearchIcon` is right either way.
      const String tracked = 'this assumes the default --track-widget-creation';
      expect(
        identical(const Icon(CupertinoIcons.search), const Icon(CupertinoIcons.search)),
        isFalse,
        reason: tracked,
      );
      expect(
        const Icon(CupertinoIcons.search) == const Icon(CupertinoIcons.search),
        isFalse,
        reason: tracked,
      );
      // It is only the widget: a plain const class and the IconData itself do
      // canonicalise, which is what makes the field-by-field read work.
      expect(identical(CupertinoIcons.search, CupertinoIcons.search), isTrue);
      // So an Icon built at run time, with the default glyph and nothing else,
      // has to be accepted — an identity test would refuse it, and would
      // refuse the constructor's own default too.
      const CupertinoSearchTextField plain = CupertinoSearchTextField();
      // Built through a list so the expression cannot be const-folded back
      // into the same constant the default is, which is the whole point.
      final IconData glyph = <IconData>[CupertinoIcons.search].first;
      expect(
        searchReasonFor(
          onSuffixTap: null,
          prefixIcon: Icon(glyph),
          suffixIcon: plain.suffixIcon,
        ),
        isNull,
      );
    });

    test('the box is the system\'s, so all three ways to name one are refused', () {
      // #70. Before this, `backgroundColor`, `borderRadius` and `decoration`
      // were not parameters of this function at all: a search field given any
      // of them rendered natively and the native field drew its own box, so
      // the colour was gone with nothing on the screen or in the logs saying
      // so. The decisive fact is in the platform views -- both of them return
      // before reading any of the decoration when the field is a search field:
      //
      //  * `ios/Classes/Views/NativeTextFieldView.swift`:
      //    `if field is UISearchTextField { field.borderStyle = .roundedRect;
      //    return }`
      //  * `macos/Classes/Views/NativeTextFieldView.swift` turns the bezel on
      //    and returns.
      //
      // So there is no version of this where the native field honours them.
      // Refusing costs a search field with a background colour its native
      // form, which is a real cost for a very ordinary argument -- and the
      // alternative is the colour being dropped, which is the thing this
      // package exists not to do.
      final String? background = searchReasonFor(backgroundColor: const Color(0xFFEEEEEE));
      final String? radius = searchReasonFor(borderRadius: BorderRadius.circular(4.0));
      final String? decoration = searchReasonFor(
        decoration: const BoxDecoration(color: Color(0xFFEEEEEE)),
      );
      expect(background, isNotNull);
      expect(radius, isNotNull);
      expect(decoration, isNotNull);
      // Three separate reasons and not one shared wording, because the caller
      // is told which of their arguments is the one that cost them the native
      // control, and the three are set by three different arguments.
      expect(<String?>{background, radius, decoration}, hasLength(3));
      // `decoration` excludes each of the other two by the widget's own
      // asserts, but `backgroundColor` and `borderRadius` may be named
      // together -- so two of these can fire at once, and both are reported.
      expect(
        searchReasonFor(
          backgroundColor: const Color(0xFFEEEEEE),
          borderRadius: BorderRadius.circular(4.0),
        ),
        '$background, $radius',
      );
    });

    test('the default box is expressible, which is what makes the rest a '
        'refusal and not a ban', () {
      // The other direction, and the one that matters more: an ordinary search
      // field -- the overwhelming majority of them -- must still reach the
      // native control. All three of these are null on a default-constructed
      // widget, and a reason written backwards would send every search field
      // in every app to the Flutter painter while every test above stayed
      // green.
      const CupertinoSearchTextField plain = CupertinoSearchTextField();
      expect(plain.backgroundColor, isNull);
      expect(plain.borderRadius, isNull);
      expect(plain.decoration, isNull);
      expect(searchReasonFor(), isNull);
    });

    test('the glyph colour and size the caller names are the system\'s to '
        'pick', () {
      // #70's other half, and it fails one step earlier than the three box
      // properties above. Those cross the wire to an `applyDecoration` that
      // returns before reading them; these two are not on the wire at all.
      // They reach the two icons through an IconTheme the *painted* path
      // installs (`search_field.dart:678`, `:689`), and the native path hands
      // down no leftView/rightView to theme -- UISearchTextField and
      // NSSearchField draw their magnifier and clear button in their own
      // colour and at their own size. So the values never left Dart.
      //
      // The test above ('the same glyph dressed differently') already refuses
      // a caller who dresses the Icon itself; these two arguments are the same
      // request made at the widget level, and went equally unanswered.
      expect(searchReasonFor(itemColor: const Color(0xFFFF0000)), isNotNull);
      expect(searchReasonFor(itemSize: 40.0), isNotNull);
      // Compared against the constructor's own defaults and not against null,
      // because neither argument is nullable: there is no "the caller named
      // nothing" value to test for. Read off the widget rather than restated,
      // so a change to either default reaches this test.
      const CupertinoSearchTextField plain = CupertinoSearchTextField();
      expect(searchReasonFor(itemColor: plain.itemColor), isNull);
      expect(searchReasonFor(itemSize: plain.itemSize), isNull);
      // And the defaults are what this function was written against. If one of
      // these changes, the comparison in `searchFallbackReason` is comparing
      // against a value the widget no longer has, and every plain search field
      // becomes a refusal -- so the two literals live here, asserted, rather
      // than only in the function.
      expect(plain.itemColor, CupertinoColors.secondaryLabel);
      expect(plain.itemSize, 20.0);
    });

    test('a replaced clear-button behaviour is a reason, as it already was', () {
      const CupertinoSearchTextField plain = CupertinoSearchTextField();
      expect(
        searchReasonFor(
          onSuffixTap: () {},
          prefixIcon: plain.prefixIcon,
          suffixIcon: plain.suffixIcon,
        ),
        isNotNull,
      );
    });

    test('the properties both entry points have are asked once, by the function '
        'that explains them', () {
      // cursorWidth, cursorHeight and restorationId used to be asked in the
      // search field's own map as well as in `fallbackReason`, and the search
      // field's copy said only `'restorationId is set'` where the shared one
      // says why. Worse, the values handed to the shared one were hardcoded to
      // their defaults, so it was answering about a field nobody configured.
      // The three are not parameters here any more, which this call is what
      // compile-checks, and the wording that survived is the explaining one.
      //
      // This is also the one call in the file that names the real function and
      // every one of its arguments, rather than going through
      // `searchReasonFor`. The helper's own defaults would hide a parameter
      // being added or renamed; this call will not compile when one is.
      expect(reasonFor(restorationId: 'the-field'), contains('EditableText'));
      expect(
        NativeCupertinoTextField.searchFallbackReason(
          onSuffixTap: null,
          prefixIcon: const Icon(CupertinoIcons.search),
          suffixIcon: const Icon(CupertinoIcons.xmark_circle_fill),
          backgroundColor: null,
          borderRadius: null,
          decoration: null,
          itemColor: CupertinoColors.secondaryLabel,
          itemSize: 20.0,
        ),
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
      // Positions 6 and 7. They were 3 and 4 until `textRevision` went ahead
      // of them for #76, and 4 and 5 until the two accessory properties did
      // for #72. The indices are hardcoded on purpose: this test is about the
      // wire layout, so it should move when the layout does.
      expect((field.encode() as List<Object?>)[6], 2);
      expect((field.encode() as List<Object?>)[7], 5);
    });
  });

  group('a directional border, which upstream threw on', () {
    // #70. Upstream's own build method read the border as
    // `widget.decoration?.border as Border?`, and `BoxDecoration.border` is a
    // `BoxBorder` — so a `BorderDirectional` was a legal value that crashed
    // the widget, before any native code was reached. Our fork moves the cast.
    //
    // These are widget tests rather than `fallbackReason` calls because the
    // bug was in the painted path: the point is that the tree pumps at all.

    testWidgets('a uniform one renders instead of throwing', (WidgetTester tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: CupertinoTextField(
              decoration: BoxDecoration(
                border: BorderDirectional(
                  top: BorderSide(color: Color(0xFF000000)),
                  start: BorderSide(color: Color(0xFF000000)),
                  end: BorderSide(color: Color(0xFF000000)),
                  bottom: BorderSide(color: Color(0xFF000000)),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(CupertinoTextField), findsOneWidget);
    });

    testWidgets('and so does a non-uniform one', (WidgetTester tester) async {
      // The cast threw for every BorderDirectional, uniform or not, so the
      // non-uniform case is a crash fixed as well — it merely keeps the
      // painter afterwards rather than rendering natively.
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: CupertinoTextField(
              decoration: BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(color: Color(0xFFFF0000), width: 4.0),
                  bottom: BorderSide(color: Color(0xFF00FF00)),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a search field, which reaches the same line', (WidgetTester tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: CupertinoSearchTextField(
              decoration: BoxDecoration(
                border: BorderDirectional(bottom: BorderSide(color: Color(0xFF000000))),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    test('a uniform one is expressible, and a non-uniform one is not', () {
      // The reason that used to refuse every directional border is gone: the
      // call sites read `top` from a uniform one of either class, so there is
      // nothing left to drop. What remains refused is the border whose sides
      // differ, which one wire borderColor cannot carry — and that entry is
      // the same one a non-uniform `Border` trips.
      const BorderSide side = BorderSide(color: Color(0xFF000000));
      expect(
        reasonFor(
          multiline: false,
          decoration: const BoxDecoration(
            border: BorderDirectional(top: side, start: side, end: side, bottom: side),
          ),
        ),
        isNull,
      );
      expect(
        reasonFor(
          multiline: false,
          decoration: const BoxDecoration(
            border: BorderDirectional(start: side),
          ),
        ),
        contains('non-uniform'),
      );
    });

    test('a BoxBorder that is neither class is still refused', () {
      // Nothing in Flutter is a third one, so this is about a caller's own
      // subclass: the call sites read `top` off the two they know, and there
      // is no general way to take a BoxBorder apart.
      expect(
        reasonFor(multiline: false, decoration: const BoxDecoration(border: _OddBorder())),
        contains('neither a Border nor a BorderDirectional'),
      );
    });
  });
}

/// A `BoxBorder` that is neither [Border] nor [BorderDirectional], which is
/// the one border shape the native path still cannot read.
class _OddBorder extends BoxBorder {
  const _OddBorder();

  @override
  BorderSide get bottom => BorderSide.none;

  @override
  BorderSide get top => BorderSide.none;

  @override
  bool get isUniform => true;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) {}

  @override
  ShapeBorder scale(double t) => this;
}
