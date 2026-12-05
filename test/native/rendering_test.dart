// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// The decision at the top of the native layer, and the encoders every backend
// shares. Part of #29.
//
// Four things are tested here, in rising order of how much rests on them.
//
// `NativeCodec` is the plumbing: colours, the theme struct, and the two
// "is this widget expressible as a string" helpers. Mechanical, except that
// `encodeColor` has to resolve a `CupertinoDynamicColor` against the tree
// before packing it, so the same widget sends a different integer in a dark
// app than in a light one.
//
// `CupertinoNativeRendering` is the public escape hatch, and #44 and #45 both
// name it as the answer to a cost a caller might not want to pay. So its
// semantics -- nearest scope wins, and a rebuild only where something changed
// -- are a documented promise rather than an implementation detail.
//
// `describeFallback` is three lines long and the whole no-silent-divergence
// contract passes through it. The one that matters is that it returns **null**
// rather than the empty string when nothing is wrong, because
// `shouldRenderNatively` tests `fallback != null`: an empty string there would
// turn the native backend off for every control in the package. There is a
// test below whose only job is to prove that, so this file cannot become a
// tautology if the return type is ever "helpfully" changed.
//
// `shouldRenderNatively` is the gate itself, and the thing worth pinning is
// the one guarantee upstream's 2101 forked tests silently depend on: under
// `flutter test` it is false for every control, under every scope, whatever
// the widget asked for. `os_version_test.dart` pins the two flags that make
// that true; this pins the behaviour they are there to produce.

import 'dart:io';

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:cupertino_ui_alt/src/native/generated/cupertino_native.g.dart';
import 'package:cupertino_ui_alt/src/native/native_codec.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps [child] under a [CupertinoApp] and hands back the context it built in,
/// which is what every [NativeCodec] entry point needs.
Future<BuildContext> contextIn(
  WidgetTester tester, {
  CupertinoThemeData? theme,
  Brightness platformBrightness = Brightness.light,
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  late BuildContext captured;
  await tester.pumpWidget(
    CupertinoApp(
      theme: theme,
      home: MediaQuery(
        data: MediaQueryData(
          platformBrightness: platformBrightness,
          textScaler: textScaler,
        ),
        child: Builder(
          builder: (BuildContext context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    ),
  );
  return captured;
}

void main() {
  group('NativeCodec.encodeColor', () {
    testWidgets('null is null, and not a transparent colour', (WidgetTester tester) async {
      // The distinction the whole protocol is built on: a struct field that
      // arrived null means "the caller named nothing here", so encoding an
      // absent colour as 0x00000000 would be sending transparent black.
      final BuildContext context = await contextIn(tester);
      expect(NativeCodec.encodeColor(null, context), isNull);
      expect(NativeCodec.encodeColor(const Color(0x00000000), context), 0x00000000);
    });

    testWidgets('packs the channels in ARGB order', (WidgetTester tester) async {
      final BuildContext context = await contextIn(tester);
      // Four values that are distinct in every channel, so a swapped pair
      // cannot pass.
      expect(NativeCodec.encodeColor(const Color(0x12345678), context), 0x12345678);
      expect(NativeCodec.encodeColor(const Color(0xFFFF0000), context), 0xFFFF0000);
      expect(NativeCodec.encodeColor(const Color(0xFF00FF00), context), 0xFF00FF00);
      expect(NativeCodec.encodeColor(const Color(0xFF0000FF), context), 0xFF0000FF);
    });

    testWidgets('a channel outside 0..1 is clamped rather than wrapped', (
      WidgetTester tester,
    ) async {
      // `Color.from` takes doubles and does not constrain them -- a wide-gamut
      // colour legitimately has components above 1. Without the clamp those
      // would overflow their byte and corrupt the channel above.
      final BuildContext context = await contextIn(tester);
      expect(
        NativeCodec.encodeColor(
          const Color.from(alpha: 1.0, red: 1.5, green: -0.5, blue: 1.0),
          context,
        ),
        0xFFFF00FF,
      );
    });

    testWidgets('a half-way channel rounds rather than truncates', (
      WidgetTester tester,
    ) async {
      // 0.5 * 255 is 127.5. `.round()` gives 128; `.toInt()` would give 127,
      // which is the kind of difference nobody sees until two halves of one
      // screen are drawn by different code.
      final BuildContext context = await contextIn(tester);
      expect(
        NativeCodec.encodeColor(
          const Color.from(alpha: 1.0, red: 0.5, green: 0.5, blue: 0.5),
          context,
        ),
        0xFF808080,
      );
    });

    testWidgets('a dynamic colour is resolved against the tree it is in', (
      WidgetTester tester,
    ) async {
      // The reason this function takes a BuildContext at all. The native side
      // reconstructs a UIColor from an integer and has no idea Flutter's
      // colour resolution exists, so the choice between the two variants has
      // to be made here.
      const CupertinoDynamicColor dynamic = CupertinoDynamicColor.withBrightness(
        color: Color(0xFFAABBCC),
        darkColor: Color(0xFF112233),
      );

      final BuildContext light = await contextIn(
        tester,
        theme: const CupertinoThemeData(brightness: Brightness.light),
      );
      expect(NativeCodec.encodeColor(dynamic, light), 0xFFAABBCC);

      final BuildContext dark = await contextIn(
        tester,
        theme: const CupertinoThemeData(brightness: Brightness.dark),
      );
      expect(NativeCodec.encodeColor(dynamic, dark), 0xFF112233);
    });

    testWidgets('with no theme above it, a dynamic colour resolves light', (
      WidgetTester tester,
    ) async {
      // Not a hypothetical: `encodeColor` is called from backends that may sit
      // outside a CupertinoApp. `maybeResolve` never answers null for a colour
      // that is not null, so the `?? color` beside it is unreachable -- the
      // real question is which variant an unthemed tree picks, and it is the
      // light one, from `MediaQuery.maybePlatformBrightnessOf` defaulting.
      const CupertinoDynamicColor pair = CupertinoDynamicColor.withBrightness(
        color: Color(0xFFAABBCC),
        darkColor: Color(0xFF112233),
      );
      late BuildContext bare;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(
            builder: (BuildContext context) {
              bare = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(NativeCodec.encodeColor(pair, bare), 0xFFAABBCC);
    });
  });

  group('NativeCodec.theme', () {
    testWidgets('the app theme wins over the platform brightness', (
      WidgetTester tester,
    ) async {
      // A dark-themed app on a light-mode system must get dark switches, or
      // the control disagrees with every Flutter widget beside it.
      final BuildContext context = await contextIn(
        tester,
        theme: const CupertinoThemeData(brightness: Brightness.dark),
      );
      expect(NativeCodec.theme(context).brightness, NativeBrightness.dark);
    });

    testWidgets('a theme with no brightness of its own follows the platform', (
      WidgetTester tester,
    ) async {
      final BuildContext light = await contextIn(tester);
      expect(NativeCodec.theme(light).brightness, NativeBrightness.light);

      final BuildContext dark = await contextIn(
        tester,
        platformBrightness: Brightness.dark,
      );
      expect(NativeCodec.theme(dark).brightness, NativeBrightness.dark);
    });

    testWidgets('the text scale is carried, because the system control sizes text', (
      WidgetTester tester,
    ) async {
      final BuildContext context = await contextIn(
        tester,
        textScaler: const TextScaler.linear(1.5),
      );
      expect(NativeCodec.theme(context).textScaleFactor, 1.5);
    });

    testWidgets('no accent colour is sent, deliberately', (WidgetTester tester) async {
      // Documented in the function: every control that takes a colour from the
      // theme is handed it already resolved, so sending the accent again would
      // encode a colour on every rebuild for nobody to read. Pinned because
      // "the theme struct should carry primaryColor" is an obvious-looking
      // change that would make upstream's resolution no longer authoritative.
      final BuildContext context = await contextIn(
        tester,
        theme: const CupertinoThemeData(primaryColor: Color(0xFFFF9500)),
      );
      final NativeTheme theme = NativeCodec.theme(context);
      expect(theme.brightness, isNotNull);
      expect(theme.textScaleFactor, isNotNull);
      // Two fields, and no third.
      expect(theme.encode(), hasLength(2));
    });
  });

  group('NativeCodec.titleOf', () {
    test('plain text has a native form', () {
      expect(NativeCodec.titleOf(const Text('Save')), 'Save');
    });

    test('empty text is an empty title, not an absent one', () {
      // Null means "this widget has no native form", which sends the control
      // to the Flutter painter. A deliberately blank label is expressible.
      expect(NativeCodec.titleOf(const Text('')), '');
    });

    test('rich text has none, because flattening it would lose the styling', () {
      expect(
        NativeCodec.titleOf(const Text.rich(TextSpan(text: 'Save'))),
        isNull,
      );
    });

    test('anything that is not a Text has none', () {
      expect(NativeCodec.titleOf(const SizedBox.shrink()), isNull);
      expect(NativeCodec.titleOf(const Icon(CupertinoIcons.share)), isNull);
      // Including a widget that merely contains one. A native control holds a
      // string, and a Padding around a Text is a layout the control cannot
      // reproduce.
      expect(
        NativeCodec.titleOf(const Padding(padding: EdgeInsets.zero, child: Text('Save'))),
        isNull,
      );
    });
  });

  group('NativeCodec.symbolOf', () {
    test('a CupertinoIcon knows its own symbol', () {
      expect(NativeCodec.symbolOf(const CupertinoIcon(CupertinoIcons.share)),
          'square.and.arrow.up');
      expect(
        NativeCodec.symbolOf(const CupertinoIcon.symbol('bolt.horizontal')),
        'bolt.horizontal',
      );
    });

    test('a plain Icon is looked up in the font', () {
      expect(NativeCodec.symbolOf(const Icon(CupertinoIcons.heart)), 'heart');
      // Not every glyph in the font has a symbol that draws the same thing;
      // 1219 of them do, and one that does not keeps the Flutter glyph.
      expect(
        NativeCodec.symbolOf(
          const Icon(IconData(0x1, fontFamily: 'CupertinoIcons', fontPackage: 'cupertino_icons')),
        ),
        isNull,
      );
    });

    test('a glyph from another font has none, whatever its code point', () {
      // A Material icon can share a code point with a Cupertino one, so the
      // family has to be checked and not only the number.
      const IconData elsewhere = IconData(0xf442, fontFamily: 'MaterialIcons');
      // Spelled as a literal so the two IconDatas really do share a number,
      // which is the only thing this test is about.
      expect(elsewhere.codePoint, CupertinoIcons.heart.codePoint);
      expect(NativeCodec.symbolOf(const Icon(elsewhere)), isNull);
      // The same code point in the right family still resolves, so the
      // assertion above is about the family and not about the number.
      expect(NativeCodec.symbolOf(const Icon(CupertinoIcons.heart)), 'heart');
      // A package is part of the identity too: the same family name from a
      // different package is a different font.
      expect(
        NativeCodec.symbolOf(
          const Icon(IconData(0xf442, fontFamily: 'CupertinoIcons', fontPackage: 'elsewhere')),
        ),
        isNull,
      );
    });

    test('an Icon with no glyph has none', () {
      expect(NativeCodec.symbolOf(const Icon(null)), isNull);
    });

    test('anything that is not an icon has none', () {
      expect(NativeCodec.symbolOf(const Text('share')), isNull);
      expect(NativeCodec.symbolOf(const SizedBox.shrink()), isNull);
    });
  });

  group('the SF Symbol table', () {
    // Generated by `tool/gen_sf_symbols.dart`, 1219 entries, and until now
    // untested. The README quotes its size, and `CupertinoSfSymbols` says in
    // its own doc comment that the number is "exposed for tests and for the
    // readme's numbers, which should never be hand-maintained" -- so the last
    // test here is the one that makes that true.

    test('every entry names a symbol that could exist', () {
      for (final String name in CupertinoSfSymbols.names) {
        expect(name, isNotEmpty);
        // SF Symbol names are dot-separated lower-case words. A stray space
        // or capital would be a name the system cannot look up, and it would
        // draw nothing rather than fail.
        expect(name, matches(RegExp(r'^[a-z0-9.]+$')), reason: name);
        expect(name, isNot(startsWith('.')), reason: name);
        expect(name, isNot(endsWith('.')), reason: name);
      }
    });

    test('the count, the names and the table agree', () {
      expect(CupertinoSfSymbols.names, hasLength(CupertinoSfSymbols.resolvedCount));
      expect(CupertinoSfSymbols.resolvedCount, greaterThan(1000));
    });

    test('has and nameFor answer the same question', () {
      expect(CupertinoSfSymbols.has(CupertinoIcons.heart), isTrue);
      expect(CupertinoSfSymbols.nameFor(CupertinoIcons.heart), isNotNull);
      const IconData foreign = IconData(0xf442, fontFamily: 'MaterialIcons');
      expect(CupertinoSfSymbols.has(foreign), isFalse);
      expect(CupertinoSfSymbols.nameFor(foreign), isNull);
      expect(CupertinoSfSymbols.has(null), isFalse);
      expect(CupertinoSfSymbols.nameFor(null), isNull);
    });

    test('the README quotes the table rather than a remembered number', () {
      // The promise in the doc comment, kept. `flutter test` runs from the
      // package root, so the file is right here.
      final String readme = File('README.md').readAsStringSync();
      // One optional adjective, because the sentence is prose and not a
      // format: it reads "1219 of the 1234 distinct glyphs" today and said
      // "of the 1234 glyphs" before. The two numbers are what this is pinning;
      // the wording between them is the README's business.
      final RegExp claim = RegExp(r'(\d+) of the (\d+) (?:\w+ )?glyphs');
      final RegExpMatch? match = claim.firstMatch(readme);
      expect(
        match,
        isNotNull,
        reason: 'the README no longer states how many glyphs resolve; if that '
            'sentence moved, move this test with it rather than deleting it',
      );
      expect(
        int.parse(match!.group(1)!),
        CupertinoSfSymbols.resolvedCount,
        reason: 'the README says ${match.group(1)} glyphs resolve and the table '
            'holds ${CupertinoSfSymbols.resolvedCount}',
      );
      // The second number is how many glyphs `CupertinoIcons` names at all,
      // which Dart cannot count at runtime -- there is no reflection over a
      // class's constants -- so it is left to `tool/gen_sf_symbols.dart`.
    });
  });

  group('describeFallback', () {
    test('nothing wrong is null, and this is the whole contract', () {
      expect(CupertinoNativeBackend.describeFallback(<String, bool>{}), isNull);
      expect(
        CupertinoNativeBackend.describeFallback(<String, bool>{
          'a is set': false,
          'b is set': false,
        }),
        isNull,
      );
    });

    test('and specifically not the empty string', () {
      // The guard on the test above, and the reason it is worth two tests.
      // `shouldRenderNatively` asks `fallback != null`, so a version of this
      // function that returned '' for "no reasons" would read as a reason and
      // silently turn the native backend off for every control in the
      // package -- with the whole suite still green, because under
      // `flutter test` the backend is off anyway.
      //
      // That consequence is therefore the one thing here that cannot be
      // tested from `flutter test`: the gate returns false for either value.
      // What is testable is the distinction itself, so it is asserted
      // directly rather than through the gate.
      expect(CupertinoNativeBackend.describeFallback(<String, bool>{}), isNot(''));
      expect(CupertinoNativeBackend.describeFallback(<String, bool>{'a': false}), isNot(''));
    });

    test('one reason is itself, with no decoration', () {
      expect(
        CupertinoNativeBackend.describeFallback(<String, bool>{'thumbIcon is set': true}),
        'thumbIcon is set',
      );
    });

    test('several reasons join in the order the backend declared them', () {
      // A caller reads this string, in an assertion message or a debug
      // property, so the order is the author's and not the map's hash order.
      expect(
        CupertinoNativeBackend.describeFallback(<String, bool>{
          'z is set': true,
          'a is set': true,
          'm is set': false,
          'b is set': true,
        }),
        'z is set, a is set, b is set',
      );
    });
  });

  group('CupertinoNativeRendering', () {
    testWidgets('no scope in the tree is no scope, not a default one', (
      WidgetTester tester,
    ) async {
      late CupertinoNativeRendering? found;
      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (BuildContext context) {
              found = CupertinoNativeRendering.maybeOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(found, isNull);
    });

    testWidgets('the nearest scope wins', (WidgetTester tester) async {
      late CupertinoNativeRendering outerSaw;
      late CupertinoNativeRendering innerSaw;
      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoNativeRendering(
            mode: CupertinoNativeRenderingMode.never,
            child: Builder(
              builder: (BuildContext context) {
                outerSaw = CupertinoNativeRendering.maybeOf(context)!;
                return CupertinoNativeRendering(
                  disabled: const <CupertinoNativeControl>{CupertinoNativeControl.textField},
                  child: Builder(
                    builder: (BuildContext context) {
                      innerSaw = CupertinoNativeRendering.maybeOf(context)!;
                      return const SizedBox.shrink();
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );
      expect(outerSaw.mode, CupertinoNativeRenderingMode.never);
      // The inner scope does not inherit `never` from the outer one. That is
      // what makes it usable to re-enable a subtree inside a disabled one.
      expect(innerSaw.mode, CupertinoNativeRenderingMode.auto);
      expect(innerSaw.disabled, <CupertinoNativeControl>{CupertinoNativeControl.textField});
    });

    testWidgets('a dependent rebuilds when the scope changes and not otherwise', (
      WidgetTester tester,
    ) async {
      // The child is `const`, so it is the identical widget on every pump and
      // its element has no reason of its own to rebuild. Anything that does
      // rebuild it therefore came from `updateShouldNotify`. A `Builder` here
      // would prove nothing: a new closure is a new widget, and it would
      // rebuild whether the scope changed or not.
      _Dependent.builds = 0;
      Future<void> pump(
        CupertinoNativeRenderingMode mode,
        Set<CupertinoNativeControl> disabled,
      ) {
        return tester.pumpWidget(
          CupertinoApp(
            home: CupertinoNativeRendering(
              mode: mode,
              disabled: disabled,
              child: const _Dependent(),
            ),
          ),
        );
      }

      await pump(CupertinoNativeRenderingMode.auto, const <CupertinoNativeControl>{});
      expect(_Dependent.builds, 1);

      // Same values, a new scope widget: `updateShouldNotify` must say no, or
      // every control in the subtree rebuilds on every frame of an animation
      // happening anywhere above the scope.
      await pump(CupertinoNativeRenderingMode.auto, const <CupertinoNativeControl>{});
      expect(_Dependent.builds, 1);

      await pump(CupertinoNativeRenderingMode.never, const <CupertinoNativeControl>{});
      expect(_Dependent.builds, 2);

      // An equal set that is a different object is also no change, which is
      // what `setEquals` is there for rather than `==`.
      await pump(CupertinoNativeRenderingMode.never, <CupertinoNativeControl>{
        ...const <CupertinoNativeControl>{},
      });
      expect(_Dependent.builds, 2);

      await pump(CupertinoNativeRenderingMode.never, <CupertinoNativeControl>{
        CupertinoNativeControl.switchControl,
      });
      expect(_Dependent.builds, 3);

      await pump(CupertinoNativeRenderingMode.never, <CupertinoNativeControl>{
        CupertinoNativeControl.switchControl,
      });
      expect(_Dependent.builds, 3);

      // A second member is a change; dropping back to one is another.
      await pump(CupertinoNativeRenderingMode.never, <CupertinoNativeControl>{
        CupertinoNativeControl.switchControl,
        CupertinoNativeControl.slider,
      });
      expect(_Dependent.builds, 4);
    });

    testWidgets('an empty disabled set is not described', (WidgetTester tester) async {
      // `ifEmpty: null` does not remove the property from `getProperties()` --
      // the node is still there, with nothing to say. So the thing to assert
      // is the description, which is what a reader of a diagnostics dump
      // actually sees.
      const CupertinoNativeRendering plain = CupertinoNativeRendering(
        child: SizedBox.shrink(),
      );
      expect(plain.toStringDeep(), contains('mode: auto'));
      expect(plain.toStringDeep(), isNot(contains('disabled')));

      const CupertinoNativeRendering pinned = CupertinoNativeRendering(
        mode: CupertinoNativeRenderingMode.never,
        disabled: <CupertinoNativeControl>{CupertinoNativeControl.slider},
        child: SizedBox.shrink(),
      );
      expect(pinned.toStringDeep(), contains('mode: never'));
      expect(pinned.toStringDeep(), contains('disabled'));
      expect(pinned.toStringDeep(), contains('slider'));
    });
  });

  group('shouldRenderNatively under flutter test', () {
    testWidgets('is false for every control, whatever the scope says', (
      WidgetTester tester,
    ) async {
      // The guarantee upstream's forked suite rests on. If this ever came back
      // true, 2101 tests would start trying to embed platform views that have
      // no compositor, and the parity claim in the readme would be false
      // without a single test failing to say so.
      final List<CupertinoNativeControl> wrong = <CupertinoNativeControl>[];
      for (final CupertinoNativeRenderingMode mode in CupertinoNativeRenderingMode.values) {
        await tester.pumpWidget(
          CupertinoApp(
            home: CupertinoNativeRendering(
              mode: mode,
              child: Builder(
                builder: (BuildContext context) {
                  for (final CupertinoNativeControl control
                      in CupertinoNativeControl.values) {
                    if (CupertinoNativeBackend.shouldRenderNatively(context, control)) {
                      wrong.add(control);
                    }
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );
      }
      expect(wrong, isEmpty);
    });

    testWidgets('is false with no scope in the tree at all', (WidgetTester tester) async {
      // The no-scope path returns true before the gate is reached if the
      // guards are ever reordered, so it is checked separately from the
      // scoped one rather than assumed to behave the same.
      final List<CupertinoNativeControl> wrong = <CupertinoNativeControl>[];
      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (BuildContext context) {
              for (final CupertinoNativeControl control in CupertinoNativeControl.values) {
                if (CupertinoNativeBackend.shouldRenderNatively(context, control)) {
                  wrong.add(control);
                }
              }
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(wrong, isEmpty);
    });

    test('every control has a channel name of its own', () {
      // Not strictly the gate, but the other half of what makes a control
      // addressable: two controls sharing a view-type id would send each
      // other's structs.
      final Set<String> ids = CupertinoNativeControl.values
          .map((CupertinoNativeControl c) => c.viewType)
          .toSet();
      expect(ids, hasLength(CupertinoNativeControl.values.length));
      for (final String id in ids) {
        expect(id, startsWith('cupertino_ui_alt/'));
      }
    });
  });
}

/// A `const` dependent on the rendering scope, so that a rebuild can only have
/// come from [CupertinoNativeRendering.updateShouldNotify].
class _Dependent extends StatelessWidget {
  const _Dependent();

  static int builds = 0;

  @override
  Widget build(BuildContext context) {
    CupertinoNativeRendering.maybeOf(context);
    builds += 1;
    return const SizedBox.shrink();
  }
}
