// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// CupertinoScrubber, which is a real NSScrubber on macOS. #94.
//
// The native path is invisible here, as everywhere in `native/`: the backend is
// off under `flutter test`, so every widget below is the composed row and no
// NSScrubber exists in this process. What is still testable is everything that
// would break quietly.
//
// The first is the wire mapping. This control was filed as a question -- are a
// scrubber's items describable at all? -- and `wireItems` is the answer
// crossing the bridge. An item whose symbol lost to its title, or an enum that
// shifted by one, would compile and would be wrong on the one platform that has
// the control.
//
// The second is the layout arithmetic. The composed row is also the box the
// system control is given, so a flow row that came out the wrong width would
// hand NSScrubber the wrong frame. The numbers below are AppKit's own, probed
// on macOS 27: an item size of 50 by 30, zero spacing, and a proportional
// layout that divides the width by the visible count exactly.
//
// The third is the clamping. AppKit does not clamp `selectedIndex` -- writing
// 99 to a five-item scrubber leaves it at 99, measured -- so this widget has to,
// and a selection pointing past the items must read as no selection rather than
// as item 99.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_scrubber.dart';
import 'package:cupertino_ui_alt/src/native/generated/cupertino_native.g.dart';
import 'package:flutter/rendering.dart' show RenderFlex;
import 'package:flutter_test/flutter_test.dart';

/// Five items of three kinds, so that a mapping which dropped one kind or
/// reordered the list shows up as a wrong value rather than a coincidence.
const List<CupertinoScrubberItem> _items = <CupertinoScrubberItem>[
  CupertinoScrubberItem.text('Sun'),
  CupertinoScrubberItem.text('Mon'),
  CupertinoScrubberItem.symbol('cloud'),
  CupertinoScrubberItem(title: 'both', symbol: 'sun.max'),
  CupertinoScrubberItem(),
];

Future<void> _pump(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(CupertinoApp(home: Center(child: widget)));
}

void main() {
  group('the items are describable, which is what #94 asked', () {
    test('wireItems keeps the order and both fields', () {
      final List<NativeScrubberItem> wire = NativeCupertinoScrubber.wireItems(_items);
      expect(wire.length, 5);
      expect(wire[0].title, 'Sun');
      expect(wire[0].symbol, isNull);
      expect(wire[1].title, 'Mon');
      expect(wire[2].title, isNull);
      expect(wire[2].symbol, 'cloud');
      // Both fields travel. Which one wins is the native side's call -- the
      // symbol does, because the two AppKit item views are different classes
      // -- and the wire carries the pair so that decision stays in one place.
      expect(wire[3].title, 'both');
      expect(wire[3].symbol, 'sun.max');
      expect(wire[4].title, isNull);
      expect(wire[4].symbol, isNull);
    });

    test('wireItems of nothing is an empty list, not null', () {
      // A null `items` in the properties struct means "this widget has no
      // value here" and would leave the previous row standing. An empty row is
      // a row with no items, which is a different thing.
      expect(NativeCupertinoScrubber.wireItems(<CupertinoScrubberItem>[]), isEmpty);
    });

    test('an item is its own value', () {
      expect(
        const CupertinoScrubberItem.text('Sun'),
        const CupertinoScrubberItem(title: 'Sun'),
      );
      expect(
        const CupertinoScrubberItem.text('Sun'),
        isNot(const CupertinoScrubberItem.symbol('Sun')),
      );
      expect(
        const CupertinoScrubberItem.text('Sun').hashCode,
        const CupertinoScrubberItem(title: 'Sun').hashCode,
      );
    });
  });

  group('the wire enums line up with the schema', () {
    test('layout', () {
      expect(
        NativeCupertinoScrubber.wireLayout(CupertinoScrubberLayout.flow),
        NativeScrubberLayout.flow,
      );
      expect(
        NativeCupertinoScrubber.wireLayout(CupertinoScrubberLayout.proportional),
        NativeScrubberLayout.proportional,
      );
      expect(CupertinoScrubberLayout.values.length, NativeScrubberLayout.values.length);
    });

    test('selection style, including the hidden case that means AppKit nil', () {
      expect(
        NativeCupertinoScrubber.wireSelectionStyle(CupertinoScrubberSelectionStyle.hidden),
        NativeScrubberSelectionStyle.hidden,
      );
      expect(
        NativeCupertinoScrubber.wireSelectionStyle(
          CupertinoScrubberSelectionStyle.roundedBackground,
        ),
        NativeScrubberSelectionStyle.roundedBackground,
      );
      expect(
        NativeCupertinoScrubber.wireSelectionStyle(
          CupertinoScrubberSelectionStyle.outlineOverlay,
        ),
        NativeScrubberSelectionStyle.outlineOverlay,
      );
      expect(
        CupertinoScrubberSelectionStyle.values.length,
        NativeScrubberSelectionStyle.values.length,
      );
    });

    test('item alignment, which is spelled unaligned on both sides', () {
      // Not cosmetic: `case .none` against an optional enum in Swift binds
      // Optional.none and never the enum's own case, and the compiler reports
      // it only as a non-exhaustive switch. The schema renames it, so this
      // side has to as well, and the names have to stay in step.
      expect(
        NativeCupertinoScrubber.wireItemAlignment(CupertinoScrubberItemAlignment.unaligned),
        NativeScrubberItemAlignment.unaligned,
      );
      expect(
        NativeCupertinoScrubber.wireItemAlignment(CupertinoScrubberItemAlignment.trailing),
        NativeScrubberItemAlignment.trailing,
      );
      expect(
        CupertinoScrubberItemAlignment.values.map((CupertinoScrubberItemAlignment v) => v.name),
        NativeScrubberItemAlignment.values.map((NativeScrubberItemAlignment v) => v.name),
      );
    });

    test('mode', () {
      expect(CupertinoScrubberMode.values.map((CupertinoScrubberMode v) => v.name), <String>[
        'fixed',
        'free',
      ]);
      expect(
        NativeScrubberMode.values.map((NativeScrubberMode v) => v.name),
        CupertinoScrubberMode.values.map((CupertinoScrubberMode v) => v.name),
      );
    });

    test('nothing selected is -1 on the wire, which is NSScrubber own spelling', () {
      expect(NativeCupertinoScrubber.wireSelectedIndex(null), -1);
      expect(NativeCupertinoScrubber.wireSelectedIndex(0), 0);
      expect(NativeCupertinoScrubber.wireSelectedIndex(4), 4);
    });
  });

  group('the composed row lays out to AppKit measurements', () {
    testWidgets('a flow row is itemHeight tall and takes the width it is given', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        const SizedBox(width: 300.0, child: CupertinoScrubber(items: _items)),
      );
      expect(
        tester.getSize(find.byType(CupertinoScrubber)),
        const Size(300.0, kCupertinoScrubberHeight),
      );
      // The two numbers are AppKit's: intrinsicContentSize (-1, 30) and a flow
      // item size of 50 by 30, probed on macOS 27.
      expect(kCupertinoScrubberHeight, 30.0);
      expect(kCupertinoScrubberItemWidth, 50.0);
    });

    testWidgets('a flow item is itemWidth wide, and spacing goes between them', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        const SizedBox(
          width: 400.0,
          child: CupertinoScrubber(items: _items, itemWidth: 90.0, itemSpacing: 6.0),
        ),
      );
      // Five items at 90, and four 6-point gaps between them -- the gaps are
      // between items only, measured: an item size of 90 with spacing 6 put
      // the second item's origin at 96, not 102. Read off the Row's own
      // children rather than by finding SizedBoxes, because an item's own
      // CupertinoIcon brings one of those along.
      final List<Size> sizes = _cellSizes(tester);
      expect(sizes.map((Size s) => s.width).toList(growable: false), <double>[
        90.0, 6.0, 90.0, 6.0, 90.0, 6.0, 90.0, 6.0, 90.0,
      ]);
    });

    testWidgets('a proportional row divides the width by the visible count', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        const SizedBox(
          width: 380.0,
          child: CupertinoScrubber(
            items: _items,
            layout: CupertinoScrubberLayout.proportional,
            visibleItems: 5,
          ),
        ),
      );
      // 380 across 5 is exactly 76, which is what the real proportional layout
      // reported for the same two numbers.
      final List<Size> sizes = _cellSizes(tester);
      expect(sizes.length, 5);
      expect(sizes.map((Size s) => s.width).toSet(), <double>{76.0});
    });

    testWidgets('an unbounded width is finite, not infinite', (WidgetTester tester) async {
      // The regression this file was missing. `CupertinoScrubber` is laid out
      // in whatever box its parent gives it, and that box is not always
      // bounded: a `CupertinoListTile` trailing slot, a `Row` child and an
      // intrinsic-width pass all offer an unbounded one. The first draft sized
      // the composed row with `width: double.infinity`, which is finite under a
      // tight parent and infinite under any of those -- and because this
      // subtree is also what `NativeMeasuredView` lays out to size the platform
      // view, an infinite width there silently truncated the list the widget
      // was sitting in. Nothing in this suite caught it, because every case
      // above hands the widget a bounded width.
      await _pump(
        tester,
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[CupertinoScrubber(items: _items)],
        ),
      );
      final Size size = tester.getSize(find.byType(CupertinoScrubber));
      expect(size.width.isFinite, isTrue);
      expect(size.height, kCupertinoScrubberHeight);
      // Five items at the default 50 points, because an unbounded width leaves
      // the row sized to its own content -- which is what NSScrubber does too:
      // it reports no intrinsic width at all.
      expect(size.width, 5 * kCupertinoScrubberItemWidth);
    });

    testWidgets('an unbounded width with no items is zero wide, not infinite', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[CupertinoScrubber(items: <CupertinoScrubberItem>[])],
        ),
      );
      expect(
        tester.getSize(find.byType(CupertinoScrubber)),
        const Size(0.0, kCupertinoScrubberHeight),
      );
    });

    testWidgets('an empty row is still itemHeight tall', (WidgetTester tester) async {
      await _pump(
        tester,
        const SizedBox(
          width: 200.0,
          child: CupertinoScrubber(items: <CupertinoScrubberItem>[]),
        ),
      );
      expect(
        tester.getSize(find.byType(CupertinoScrubber)),
        const Size(200.0, kCupertinoScrubberHeight),
      );
    });

    testWidgets('itemHeight moves the row, because the 30 is advice', (
      WidgetTester tester,
    ) async {
      // Measured: a scrubber given a 56-point box lays its items out at 56 and
      // goes on reporting an intrinsic height of 30.
      await _pump(
        tester,
        const SizedBox(
          width: 200.0,
          child: CupertinoScrubber(items: _items, itemHeight: 56.0),
        ),
      );
      expect(tester.getSize(find.byType(CupertinoScrubber)), const Size(200.0, 56.0));
    });
  });

  group('selection', () {
    testWidgets('tapping an item reports its index', (WidgetTester tester) async {
      final List<int> picked = <int>[];
      await _pump(
        tester,
        SizedBox(
          width: 300.0,
          child: CupertinoScrubber(
            items: _items,
            onSelectedIndexChanged: picked.add,
          ),
        ),
      );
      await tester.tap(find.text('Mon'));
      expect(picked, <int>[1]);
    });

    testWidgets('a row with no callback reports nothing', (WidgetTester tester) async {
      await _pump(
        tester,
        const SizedBox(width: 300.0, child: CupertinoScrubber(items: _items)),
      );
      expect(find.byType(GestureDetector), findsNothing);
    });

    testWidgets('a disabled row reports nothing', (WidgetTester tester) async {
      final List<int> picked = <int>[];
      await _pump(
        tester,
        SizedBox(
          width: 300.0,
          child: CupertinoScrubber(
            items: _items,
            enabled: false,
            onSelectedIndexChanged: picked.add,
          ),
        ),
      );
      await tester.tap(find.text('Mon'), warnIfMissed: false);
      expect(picked, isEmpty);
      // Dimmed in the composed row only. The real control is not dimmed and
      // cannot be: NSScrubber is not an NSControl and has no isEnabled.
      expect(find.byType(Opacity), findsOneWidget);
    });

    testWidgets('an enabled row is not dimmed', (WidgetTester tester) async {
      await _pump(
        tester,
        SizedBox(
          width: 300.0,
          child: CupertinoScrubber(items: _items, onSelectedIndexChanged: (int _) {}),
        ),
      );
      expect(find.byType(Opacity), findsNothing);
    });

    testWidgets('an index past the items marks nothing', (WidgetTester tester) async {
      // AppKit accepts 99 verbatim, measured, so the widget has to clamp. The
      // observable consequence in the composed row is that no item is filled.
      await _pump(
        tester,
        const SizedBox(
          width: 300.0,
          child: CupertinoScrubber(items: _items, selectedIndex: 99),
        ),
      );
      expect(_markedCells(tester), 0);
      await _pump(
        tester,
        const SizedBox(
          width: 300.0,
          child: CupertinoScrubber(items: _items, selectedIndex: -5),
        ),
      );
      expect(_markedCells(tester), 0);
    });

    testWidgets('a valid index marks exactly one item', (WidgetTester tester) async {
      await _pump(
        tester,
        const SizedBox(
          width: 300.0,
          child: CupertinoScrubber(items: _items, selectedIndex: 2),
        ),
      );
      expect(_markedCells(tester), 1);
    });

    testWidgets('the hidden style marks nothing, which is AppKit own default', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        const SizedBox(
          width: 300.0,
          child: CupertinoScrubber(
            items: _items,
            selectedIndex: 2,
            selectionBackgroundStyle: CupertinoScrubberSelectionStyle.hidden,
            selectionOverlayStyle: CupertinoScrubberSelectionStyle.hidden,
          ),
        ),
      );
      expect(_markedCells(tester), 0);
    });

    testWidgets('the rounded background still fills, when asked for', (
      WidgetTester tester,
    ) async {
      // The style is no longer the default -- on macOS AppKit draws nothing
      // for it in a window -- but the composed row still honours it, because
      // the row is what iOS and `flutter test` get and a caller who asks for
      // the fill there should see the fill.
      await _pump(
        tester,
        const SizedBox(
          width: 300.0,
          child: CupertinoScrubber(
            items: _items,
            selectedIndex: 2,
            selectionBackgroundStyle:
                CupertinoScrubberSelectionStyle.roundedBackground,
            selectionOverlayStyle: CupertinoScrubberSelectionStyle.hidden,
          ),
        ),
      );
      expect(_filledCells(tester), 1);
    });

    testWidgets('the two selection styles stack', (WidgetTester tester) async {
      await _pump(
        tester,
        const SizedBox(
          width: 300.0,
          child: CupertinoScrubber(
            items: _items,
            selectedIndex: 2,
            selectionBackgroundStyle: CupertinoScrubberSelectionStyle.roundedBackground,
            selectionOverlayStyle: CupertinoScrubberSelectionStyle.outlineOverlay,
          ),
        ),
      );
      final List<BoxDecoration> both = _decorations(tester)
          .where((BoxDecoration d) => d.color != null && d.border != null)
          .toList(growable: false);
      expect(both.length, 1);
    });

    test('the default marks the selection, unlike a fresh NSScrubber', () {
      // Declared, not inherited: both of AppKit's selection styles are nil out
      // of the box, measured, so a scrubber left alone marks nothing. This
      // widget chooses otherwise and the test records the choice so that
      // changing it is a decision rather than a drift.
      //
      // The ring and not the fill, because the fill is the Touch Bar's: a row
      // asking for `roundedBackground` and nothing else was checked on screen
      // with the row selected, floating selection views and not, and marked
      // the selected item in no way at all. The ring draws.
      const CupertinoScrubber row = CupertinoScrubber(items: _items);
      expect(
        row.selectionOverlayStyle,
        CupertinoScrubberSelectionStyle.outlineOverlay,
      );
      expect(
        row.selectionBackgroundStyle,
        CupertinoScrubberSelectionStyle.hidden,
      );
    });
  });

  group('the defaults are the control own, where it has one', () {
    test('every behaviour default matches the probed NSScrubber', () {
      const CupertinoScrubber row = CupertinoScrubber(items: _items);
      expect(row.layout, CupertinoScrubberLayout.flow);
      expect(row.mode, CupertinoScrubberMode.fixed);
      expect(row.itemAlignment, CupertinoScrubberItemAlignment.unaligned);
      expect(row.showsArrowButtons, isFalse);
      expect(row.showsAdditionalContentIndicators, isFalse);
      expect(row.floatsSelectionViews, isFalse);
      expect(row.continuous, isFalse);
      expect(row.itemWidth, kCupertinoScrubberItemWidth);
      expect(row.itemHeight, kCupertinoScrubberHeight);
      expect(row.itemSpacing, 0.0);
      expect(row.backgroundColor, isNull);
      expect(row.enabled, isTrue);
      expect(row.selectedIndex, isNull);
    });

    test('a zero or negative measurement is a caller error', () {
      const double zero = 0.0;
      const double negative = -1.0;
      const int none = 0;
      expect(
        () => CupertinoScrubber(items: _items, itemWidth: zero),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => CupertinoScrubber(items: _items, itemHeight: zero),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => CupertinoScrubber(items: _items, itemSpacing: negative),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => CupertinoScrubber(items: _items, visibleItems: none),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('the control registry', () {
    test('the scrubber is macOS only and needs no version gate', () {
      // NSScrubber is macOS 10.12.2, below this plugin's 11.0 floor, so there
      // is nothing to gate: an entry carrying a minimum would be claiming the
      // class can be missing when it cannot.
      expect(CupertinoNativeControl.scrubber.minimumMacOS, isNull);
      expect(CupertinoNativeControl.scrubber.minimumIOS, isNull);
      expect(CupertinoNativeControl.scrubber.viewType, 'cupertino_ui_alt/scrubber');
    });

    test('the backend is off under flutter test, so every row above was painted', () {
      expect(CupertinoNativeBackend.isAvailable, isFalse);
    });
  });
}

/// The sizes of the row's own children, in order: the cells, and under the flow
/// layout the gaps between them.
///
/// Taken off the `RenderFlex` rather than by finding `SizedBox` widgets,
/// because an item that draws a symbol builds a `CupertinoIcon`, which brings a
/// `SizedBox` of its own along and would be counted as a cell.
List<Size> _cellSizes(WidgetTester tester) {
  final RenderObject row = tester.renderObject(find.byType(Row));
  return <Size>[
    for (final RenderBox child in (row as RenderFlex).getChildrenAsList()) child.size,
  ];
}

/// How many cells in the composed row carry a selection fill.
int _filledCells(WidgetTester tester) {
  return _decorations(tester).where((BoxDecoration d) => d.color != null).length;
}

/// The cells the composed row marks, by either style.
///
/// Separate from [_filledCells] because the two styles draw differently and
/// the declared default is the ring: a test that means "one item is marked"
/// must not be a test that means "one item is filled", or changing which style
/// the widget defaults to breaks tests that were never about the fill.
int _markedCells(WidgetTester tester) {
  return _decorations(tester)
      .where((BoxDecoration d) => d.color != null || d.border != null)
      .length;
}

/// The decorations of the row's cells, leaving out the row's own background
/// box, which carries a null colour when no `backgroundColor` was given.
List<BoxDecoration> _decorations(WidgetTester tester) {
  return find
      .byType(DecoratedBox)
      .evaluate()
      .map((Element e) => (e.widget as DecoratedBox).decoration)
      .whereType<BoxDecoration>()
      .where((BoxDecoration d) => d.borderRadius != null)
      .toList(growable: false);
}
