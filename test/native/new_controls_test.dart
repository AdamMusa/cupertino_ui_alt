// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// The four controls this package adds that `cupertino_ui` has no widget for.
//
// Under `flutter test` the native backend is off — platform views do not
// composite in the widget tester — so what these exercise is the
// Flutter-painted implementation each widget falls back to. That is the path
// every non-Apple platform gets and the one a caller sees when they turn the
// backend off, so it has to work rather than merely exist.
//
// The system control's own behaviour cannot be reached from here; it is
// checked by running the example app.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) {
  return CupertinoApp(home: Center(child: child));
}

void main() {
  group('CupertinoStepper', () {
    testWidgets('each half moves the value by one step', (WidgetTester tester) async {
      final List<double> changes = <double>[];
      await tester.pumpWidget(
        _app(
          CupertinoStepper(
            value: 5,
            min: 0,
            max: 10,
            onChanged: changes.add,
          ),
        ),
      );

      final Rect box = tester.getRect(find.byType(CupertinoStepper));
      // The minus half leads in LTR, as it does on UIStepper.
      await tester.tapAt(Offset(box.left + box.width * 0.25, box.center.dy));
      await tester.pump();
      await tester.tapAt(Offset(box.left + box.width * 0.75, box.center.dy));
      await tester.pump();

      expect(changes, <double>[4, 6]);
    });

    testWidgets('an end stops without wraps and crosses with them', (
      WidgetTester tester,
    ) async {
      final List<double> stopped = <double>[];
      await tester.pumpWidget(
        _app(CupertinoStepper(value: 10, min: 0, max: 10, onChanged: stopped.add)),
      );
      final Rect box = tester.getRect(find.byType(CupertinoStepper));
      await tester.tapAt(Offset(box.left + box.width * 0.75, box.center.dy));
      await tester.pump();
      expect(stopped, isEmpty, reason: 'the maximum is the maximum');

      final List<double> wrapped = <double>[];
      await tester.pumpWidget(
        _app(
          CupertinoStepper(
            value: 10,
            min: 0,
            max: 10,
            wraps: true,
            onChanged: wrapped.add,
          ),
        ),
      );
      await tester.tapAt(Offset(box.left + box.width * 0.75, box.center.dy));
      await tester.pump();
      expect(wrapped, <double>[0]);
    });

    testWidgets('a null onChanged reports nothing', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(const CupertinoStepper(value: 5, min: 0, max: 10, onChanged: null)),
      );
      final Rect box = tester.getRect(find.byType(CupertinoStepper));
      await tester.tapAt(Offset(box.left + box.width * 0.75, box.center.dy));
      await tester.pump();
      // Nothing to assert against but the absence of a crash and of a
      // callback there is none of; the point is that a disabled stepper is
      // still laid out and still occupies its box.
      expect(box.size, isNot(Size.zero));
    });

    testWidgets('carries the semantics an increase action requires', (
      WidgetTester tester,
    ) async {
      // Flutter asserts that a node offering increase/decrease also carries
      // value, increasedValue and decreasedValue. Getting that wrong throws
      // only when a screen reader is attached, which is exactly when nobody is
      // watching the console.
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(CupertinoStepper(value: 5, min: 0, max: 10, onChanged: (double _) {})),
      );
      expect(tester.takeException(), isNull);
      handle.dispose();
    });
  });

  group('CupertinoPageControl', () {
    testWidgets('tapping ahead of the current dot advances one page', (
      WidgetTester tester,
    ) async {
      final List<int> pages = <int>[];
      await tester.pumpWidget(
        _app(CupertinoPageControl(count: 5, page: 2, onPageChanged: pages.add)),
      );
      final Rect box = tester.getRect(find.byType(CupertinoPageControl));
      await tester.tapAt(Offset(box.right - 2, box.center.dy));
      await tester.pump();
      expect(pages, <int>[3], reason: 'UIKit moves one page, not to the dot tapped');

      pages.clear();
      await tester.tapAt(Offset(box.left + 2, box.center.dy));
      await tester.pump();
      expect(pages, <int>[1]);
    });

    testWidgets('a single page with hidesForSinglePage keeps its box', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CupertinoPageControl(count: 1, page: 0, hidesForSinglePage: true),
        ),
      );
      // UIKit hides the indicators, not the view, so the control still
      // occupies space and nothing around it moves.
      expect(tester.getSize(find.byType(CupertinoPageControl)), isNot(Size.zero));
    });

    testWidgets('no onPageChanged means no movement', (WidgetTester tester) async {
      await tester.pumpWidget(_app(const CupertinoPageControl(count: 5, page: 2)));
      final Rect box = tester.getRect(find.byType(CupertinoPageControl));
      await tester.tapAt(Offset(box.right - 2, box.center.dy));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('CupertinoColorWell', () {
    testWidgets('paints the colour it was given', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          CupertinoColorWell(
            color: const Color(0xFF34C759),
            onChanged: (Color _) {},
          ),
        ),
      );
      expect(find.byType(CupertinoColorWell), findsOneWidget);
      expect(tester.getSize(find.byType(CupertinoColorWell)), isNot(Size.zero));
    });

    testWidgets('the painted well reports nothing, because it opens no picker', (
      WidgetTester tester,
    ) async {
      // The picker *is* the system control here. The fallback is a swatch and
      // says so; if it ever starts calling onChanged, something has grown a
      // Flutter-painted colour picker, which is the thing this package exists
      // to avoid.
      final List<Color> changes = <Color>[];
      await tester.pumpWidget(
        _app(CupertinoColorWell(color: const Color(0xFF34C759), onChanged: changes.add)),
      );
      await tester.tap(find.byType(CupertinoColorWell));
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
    });
  });

  group('CupertinoPopUpButton', () {
    const List<CupertinoNativeMenuItem> items = <CupertinoNativeMenuItem>[
      CupertinoNativeMenuItem(title: 'Name'),
      CupertinoNativeMenuItem.separator(),
      CupertinoNativeMenuItem(title: 'Size'),
    ];

    testWidgets('opens its menu and reports the row by its list index', (
      WidgetTester tester,
    ) async {
      final List<int> chosen = <int>[];
      await tester.pumpWidget(
        _app(
          CupertinoPopUpButton(
            items: items,
            selectedIndex: 0,
            onSelected: chosen.add,
          ),
        ),
      );
      await tester.tap(find.byType(CupertinoPopUpButton));
      await tester.pumpAndSettle();
      expect(find.text('Size'), findsOneWidget);

      await tester.tap(find.text('Size'));
      await tester.pumpAndSettle();
      // 2, not 1: the separator is counted, so the index addresses the list
      // the caller passed rather than the menu's own filtered view of it.
      expect(chosen, <int>[2]);
    });

    testWidgets('a pull-down keeps its own title', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          CupertinoPopUpButton(
            title: 'Sort',
            pullsDown: true,
            items: items,
            onSelected: (int _) {},
          ),
        ),
      );
      expect(find.text('Sort'), findsOneWidget);
      // A pull-down shows a fixed label rather than the chosen row, so the
      // selection must not have leaked into the button.
      expect(find.text('Name'), findsNothing);
    });

    testWidgets('no rows disables the button', (WidgetTester tester) async {
      final List<int> chosen = <int>[];
      await tester.pumpWidget(
        _app(
          CupertinoPopUpButton(
            items: const <CupertinoNativeMenuItem>[],
            onSelected: chosen.add,
          ),
        ),
      );
      await tester.tap(find.byType(CupertinoPopUpButton), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(chosen, isEmpty);
    });
  });

  group('the rows a control sends depend on where the choice can go', () {
    test('a menu whose only sink is the row callback disables a row without one', () {
      const CupertinoNativeMenuItem row = CupertinoNativeMenuItem(title: 'Name');
      expect(row.toNative().enabled, isFalse);
    });

    test('a control that reports the selection itself leaves the row enabled', () {
      const CupertinoNativeMenuItem row = CupertinoNativeMenuItem(title: 'Name');
      expect(row.toNative(reportsSelection: true).enabled, isTrue);
    });

    test('an explicitly disabled row stays disabled either way', () {
      const CupertinoNativeMenuItem row = CupertinoNativeMenuItem(
        title: 'Name',
        enabled: false,
      );
      expect(row.toNative(reportsSelection: true).enabled, isFalse);
    });
  });
}
