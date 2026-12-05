// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// CupertinoBox, which renders a real NSBox on macOS and paints one everywhere
// else. #91.
//
// As everywhere in `native/`, the native path is invisible here: the backend is
// off under `flutter test`, so every widget below is the painted box and the
// FFI bridge that measures a real NSBox is not linked into this process. Three
// things are still testable, and they are the three that would break quietly.
//
// The first is the geometry. A grouping box's whole job is to give what it
// holds the room AppKit would have given it, and because a platform view
// cannot parent a Flutter subtree, this package pads the child itself. The
// numbers come from a real NSBox -- nine of them, recorded on #91 and in
// `NativeCupertinoBox.contentInset` -- and the painted table must be the same
// nine, or a box that moves from a Mac to an iPhone moves what is in it.
//
// The second is the index alignment. CupertinoBoxStyle and
// CupertinoBoxTitlePosition travel to Swift as their indices, and
// `cupertino_ui_alt_box_content_inset` takes those indices as ints. The public
// enums, the generated wire enums and AppKit's own order therefore have to
// agree, and nothing but a test says so: a case inserted into the middle of
// either enum would compile, cross the bridge and draw a different box.
//
// The third is the contract when there is nothing to ask. `contentInset`
// reports null rather than a number it made up, and `resolveContentInset`
// answers with the painted table instead.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_box.dart';
import 'package:cupertino_ui_alt/src/native/generated/cupertino_native.g.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lays [box] out loosely and reports the size it took.
Future<Size> sizeOf(WidgetTester tester, CupertinoBox box) async {
  await tester.pumpWidget(CupertinoApp(home: Center(child: box)));
  return tester.getSize(find.byType(CupertinoBox));
}

/// A child with a size of its own, so that what the box adds is what is left.
const Widget _child = SizedBox(width: 100.0, height: 50.0);

void main() {
  group('the public enums are index-aligned with the wire', () {
    // Both enums cross the bridge as their index -- through Pigeon for the
    // properties and as a bare int for the FFI inset query -- so the order of
    // these three lists is the contract.
    test('CupertinoBoxStyle against NativeBoxType', () {
      expect(CupertinoBoxStyle.values.length, NativeBoxType.values.length);
      expect(CupertinoBoxStyle.primary.index, NativeBoxType.primary.index);
      expect(CupertinoBoxStyle.separator.index, NativeBoxType.separator.index);
      expect(CupertinoBoxStyle.custom.index, NativeBoxType.custom.index);
    });

    test('and the three are 0, 1 and 2, not AppKit raw values', () {
      // NSBox.BoxType is primary 0, separator 2 and custom 4, with two
      // deprecated types in the gaps. The wire carries 0, 1, 2 and Swift maps
      // them by name; see macos/Classes/Support/BoxTypeCodec.swift.
      expect(CupertinoBoxStyle.primary.index, 0);
      expect(CupertinoBoxStyle.separator.index, 1);
      expect(CupertinoBoxStyle.custom.index, 2);
    });

    test('CupertinoBoxTitlePosition against NativeBoxTitlePosition', () {
      expect(CupertinoBoxTitlePosition.values.length, 7);
      expect(CupertinoBoxTitlePosition.values.length, NativeBoxTitlePosition.values.length);
      expect(CupertinoBoxTitlePosition.none.index, NativeBoxTitlePosition.noTitle.index);
      expect(CupertinoBoxTitlePosition.aboveTop.index, NativeBoxTitlePosition.aboveTop.index);
      expect(CupertinoBoxTitlePosition.atTop.index, NativeBoxTitlePosition.atTop.index);
      expect(CupertinoBoxTitlePosition.belowTop.index, NativeBoxTitlePosition.belowTop.index);
      expect(
        CupertinoBoxTitlePosition.aboveBottom.index,
        NativeBoxTitlePosition.aboveBottom.index,
      );
      expect(CupertinoBoxTitlePosition.atBottom.index, NativeBoxTitlePosition.atBottom.index);
      expect(
        CupertinoBoxTitlePosition.belowBottom.index,
        NativeBoxTitlePosition.belowBottom.index,
      );
    });

    test('and they are AppKit NSBox.TitlePosition order, 0 through 6', () {
      expect(
        CupertinoBoxTitlePosition.values.map((CupertinoBoxTitlePosition p) => p.index).toList(),
        <int>[0, 1, 2, 3, 4, 5, 6],
      );
    });
  });

  group('the painted inset table is the nine numbers measured off NSBox', () {
    // Written out here rather than referenced, so this compares against what a
    // real box did on macOS 27 and not against the table the package ships.
    test('a primary box, at every title position', () {
      EdgeInsets inset(CupertinoBoxTitlePosition position) =>
          NativeCupertinoBox.paintedContentInset(
            style: CupertinoBoxStyle.primary,
            titlePosition: position,
          );

      expect(inset(CupertinoBoxTitlePosition.none), const EdgeInsets.all(5.0));
      expect(
        inset(CupertinoBoxTitlePosition.aboveTop),
        const EdgeInsets.fromLTRB(5.0, 17.0, 5.0, 5.0),
      );
      expect(
        inset(CupertinoBoxTitlePosition.atTop),
        const EdgeInsets.fromLTRB(5.0, 17.0, 5.0, 5.0),
      );
      expect(
        inset(CupertinoBoxTitlePosition.belowTop),
        const EdgeInsets.fromLTRB(5.0, 10.0, 5.0, 5.0),
      );
      expect(
        inset(CupertinoBoxTitlePosition.aboveBottom),
        const EdgeInsets.fromLTRB(5.0, 5.0, 5.0, 10.0),
      );
      expect(
        inset(CupertinoBoxTitlePosition.atBottom),
        const EdgeInsets.fromLTRB(5.0, 5.0, 5.0, 17.0),
      );
      expect(
        inset(CupertinoBoxTitlePosition.belowBottom),
        const EdgeInsets.fromLTRB(5.0, 5.0, 5.0, 17.0),
      );
    });

    test('a custom box is a flat 6 and reserves no title band', () {
      for (final CupertinoBoxTitlePosition position in CupertinoBoxTitlePosition.values) {
        expect(
          NativeCupertinoBox.paintedContentInset(
            style: CupertinoBoxStyle.custom,
            titlePosition: position,
          ),
          const EdgeInsets.all(6.0),
          reason: '$position',
        );
      }
    });

    test('and a separator holds nothing, so it insets nothing', () {
      for (final CupertinoBoxTitlePosition position in CupertinoBoxTitlePosition.values) {
        expect(
          NativeCupertinoBox.paintedContentInset(
            style: CupertinoBoxStyle.separator,
            titlePosition: position,
          ),
          EdgeInsets.zero,
          reason: '$position',
        );
      }
    });
  });

  group('with no NSBox to ask, the bridge says nothing', () {
    test('contentInset is null for every style and position', () {
      for (final CupertinoBoxStyle style in CupertinoBoxStyle.values) {
        for (final CupertinoBoxTitlePosition position in CupertinoBoxTitlePosition.values) {
          expect(
            NativeCupertinoBox.contentInset(style: style, titlePosition: position),
            isNull,
            reason: '$style $position reported an inset with no native side linked in',
          );
        }
      }
    });

    test('and resolveContentInset falls back to the painted table', () {
      for (final CupertinoBoxStyle style in CupertinoBoxStyle.values) {
        for (final CupertinoBoxTitlePosition position in CupertinoBoxTitlePosition.values) {
          expect(
            NativeCupertinoBox.resolveContentInset(style: style, titlePosition: position),
            NativeCupertinoBox.paintedContentInset(style: style, titlePosition: position),
            reason: '$style $position',
          );
        }
      }
    });
  });

  group('the painted box is its child plus that inset', () {
    testWidgets('an untitled primary box adds 5 on every edge', (WidgetTester tester) async {
      expect(
        await sizeOf(tester, const CupertinoBox(child: _child)),
        const Size(110.0, 60.0),
      );
    });

    testWidgets('a titled one makes a 17-point band at the top', (WidgetTester tester) async {
      expect(
        await sizeOf(tester, const CupertinoBox(title: 'Appearance', child: _child)),
        const Size(110.0, 72.0),
      );
    });

    testWidgets('and at the bottom, when the title sits there', (WidgetTester tester) async {
      expect(
        await sizeOf(
          tester,
          const CupertinoBox(
            title: 'Appearance',
            titlePosition: CupertinoBoxTitlePosition.atBottom,
            child: _child,
          ),
        ),
        const Size(110.0, 72.0),
      );
    });

    testWidgets('a half band, where NSBox gives one', (WidgetTester tester) async {
      expect(
        await sizeOf(
          tester,
          const CupertinoBox(
            title: 'Appearance',
            titlePosition: CupertinoBoxTitlePosition.belowTop,
            child: _child,
          ),
        ),
        const Size(110.0, 65.0),
      );
    });

    testWidgets('a custom box adds 6, title or no title', (WidgetTester tester) async {
      expect(
        await sizeOf(
          tester,
          const CupertinoBox(style: CupertinoBoxStyle.custom, child: _child),
        ),
        const Size(112.0, 62.0),
      );
      expect(
        await sizeOf(
          tester,
          const CupertinoBox(
            style: CupertinoBoxStyle.custom,
            title: 'Appearance',
            child: _child,
          ),
        ),
        const Size(112.0, 62.0),
      );
    });

    testWidgets('no title means no band, wherever it was to be put', (
      WidgetTester tester,
    ) async {
      // The title is what reserves the band, not the position: a box with
      // nothing to place is in NSNoTitle whatever it was asked for.
      for (final CupertinoBoxTitlePosition position in CupertinoBoxTitlePosition.values) {
        expect(
          await sizeOf(tester, CupertinoBox(titlePosition: position, child: _child)),
          const Size(110.0, 60.0),
          reason: '$position',
        );
      }
    });

    testWidgets('an empty box is just the inset', (WidgetTester tester) async {
      expect(await sizeOf(tester, const CupertinoBox()), const Size(10.0, 10.0));
    });

    testWidgets('a transparent box keeps every point of its layout', (
      WidgetTester tester,
    ) async {
      // `isTransparent` drops the drawing and nothing else, which is the only
      // reason to use it rather than no box at all.
      expect(
        await sizeOf(
          tester,
          const CupertinoBox(title: 'Appearance', transparent: true, child: _child),
        ),
        const Size(110.0, 72.0),
      );
    });
  });

  group('the painted box draws what it was given', () {
    testWidgets('the title, once', (WidgetTester tester) async {
      await tester.pumpWidget(
        const CupertinoApp(home: Center(child: CupertinoBox(title: 'Appearance', child: _child))),
      );
      expect(find.text('Appearance'), findsOneWidget);
    });

    testWidgets('and the child, in front of the box', (WidgetTester tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(child: CupertinoBox(title: 'Appearance', child: Text('Content'))),
        ),
      );
      expect(find.text('Content'), findsOneWidget);
    });

    testWidgets('in either text direction', (WidgetTester tester) async {
      for (final TextDirection direction in TextDirection.values) {
        await tester.pumpWidget(
          CupertinoApp(
            home: Directionality(
              textDirection: direction,
              child: const Center(child: CupertinoBox(title: 'Appearance', child: _child)),
            ),
          ),
        );
        expect(find.text('Appearance'), findsOneWidget, reason: '$direction');
        expect(tester.getSize(find.byType(CupertinoBox)), const Size(110.0, 72.0));
      }
    });
  });

  group('the painted box fills, as a real primary NSBox does', () {
    // macOS 26 and later draw a primary box as a filled rounded rectangle with
    // its title above the fill, not as a bordered rectangle. The painted box
    // follows, which means the fill starts below the title band rather than at
    // the top of the widget.
    Rect fillRect(WidgetTester tester) {
      return tester.getRect(
        find.descendant(
          of: find.byType(CupertinoBox),
          matching: find.byType(DecoratedBox),
        ),
      );
    }

    testWidgets('the whole box, when there is no title', (WidgetTester tester) async {
      await tester.pumpWidget(const CupertinoApp(home: Center(child: CupertinoBox(child: _child))));
      expect(fillRect(tester).size, const Size(110.0, 60.0));
    });

    testWidgets('and below the band, when there is', (WidgetTester tester) async {
      await tester.pumpWidget(
        const CupertinoApp(home: Center(child: CupertinoBox(title: 'Appearance', child: _child))),
      );
      final Rect box = tester.getRect(find.byType(CupertinoBox));
      final Rect fill = fillRect(tester);
      // The 17-point band, less the 5 points of it that sit inside the fill.
      expect(fill.top - box.top, 12.0);
      expect(fill.bottom, box.bottom);
      // Which leaves the content the same 5 points inside the fill that an
      // untitled box gives it.
      expect(tester.getRect(find.byType(SizedBox).last).top - fill.top, 5.0);
    });

    testWidgets('and a transparent box paints nothing at all', (WidgetTester tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(child: CupertinoBox(title: 'Appearance', transparent: true, child: _child)),
        ),
      );
      expect(
        find.descendant(of: find.byType(CupertinoBox), matching: find.byType(DecoratedBox)),
        findsNothing,
      );
    });
  });

  group('a separator is a rule, not a container', () {
    testWidgets('one point tall, as wide as it is allowed', (WidgetTester tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 200.0,
              child: CupertinoBox(style: CupertinoBoxStyle.separator),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(CupertinoBox)), const Size(200.0, 1.0));
    });

    test('and it refuses a child, rather than dropping one', () {
      // Through a variable, because a `const CupertinoBox` with a child would
      // fail the assertion at compile time rather than at the call -- which is
      // the better failure, and not one a test can catch.
      const Widget child = _child;
      const String title = 'Appearance';
      expect(
        () => CupertinoBox(style: CupertinoBoxStyle.separator, child: child),
        throwsAssertionError,
      );
      expect(
        () => CupertinoBox(style: CupertinoBoxStyle.separator, title: title),
        throwsAssertionError,
      );
    });
  });

  group('the custom properties are checked where AppKit would not check them', () {
    test('a negative border width or corner radius is a mistake', () {
      const double negative = -1.0;
      expect(() => CupertinoBox(borderWidth: negative), throwsAssertionError);
      expect(() => CupertinoBox(cornerRadius: negative), throwsAssertionError);
    });

    test('and zero is not', () {
      expect(const CupertinoBox(borderWidth: 0.0, cornerRadius: 0.0), isA<CupertinoBox>());
    });
  });
}
