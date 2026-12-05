// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// The tab bar's box, which is measured from a real UITabBar rather than
// written down. #82.
//
// As with `system_metrics_test.dart`, almost nothing about the *numbers* can
// be tested here: the synchronous FFI bridge is not linked into a
// `flutter test` process, so `CupertinoNativeSystem.tabBarHeight` reports null
// and every path falls back. Two things that matter are still testable, and
// both of them are about what must NOT have changed.
//
// The first is the fallback itself. Requirement four of #82 was that the
// painted bar not move: on macOS, Android, the web and under `flutter test`
// there is no `UITabBar`, and upstream's `height + bottomInset` is the right
// answer there. Every case below asserts exactly that sum, so a change that
// starts returning a measured number on the painted path fails here.
//
// The second is the two constants #82 moved out of `bottom_tab_bar.dart` into
// `native/backends/native_tab_bar.dart`, so that `CupertinoTabScaffold` could
// compare against them too. A move is the kind of edit that changes a value by
// accident -- it already did once, in #80, where a doc rewrite deleted an enum
// identifier -- so both are pinned against upstream's literals.
//
// The real numbers were measured on simulators and are recorded on #82 and in
// the bridge: a `UITabBarController` on iPhone through iOS 18 adds the inset to
// a base of 49, from iOS 26 adds it to the same 49 but will not take an inset
// below 34, and on iPad ignores the inset entirely at 50 and then 64.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_tab_bar.dart';
import 'package:flutter_test/flutter_test.dart';

/// Two tabs whose icons both have SF Symbols, so nothing but the platform
/// stops this bar from rendering natively.
const List<BottomNavigationBarItem> _nativeItems = <BottomNavigationBarItem>[
  BottomNavigationBarItem(icon: Icon(CupertinoIcons.circle), label: 'One'),
  BottomNavigationBarItem(icon: Icon(CupertinoIcons.square), label: 'Two'),
];

/// A tab whose icon cannot be reduced to a symbol, which is one of the two
/// reasons the bar keeps upstream's painter.
const List<BottomNavigationBarItem> _paintedItems = <BottomNavigationBarItem>[
  BottomNavigationBarItem(icon: SizedBox(width: 20.0, height: 20.0), label: 'One'),
  BottomNavigationBarItem(icon: Icon(CupertinoIcons.square), label: 'Two'),
];

void main() {
  group('the constants #82 moved still hold upstream\'s values', () {
    test('kUpstreamTabBarHeight is the 50 upstream writes inline', () {
      // Upstream's literal, written out rather than referenced, so this
      // compares against what upstream says and not against the constant this
      // fork moved. The same shape as the border assertion in
      // test/api_parity_test.dart, and for the same reason.
      expect(kUpstreamTabBarHeight, 50.0);
    });

    test('kUpstreamTabBarBorder is the Border upstream writes inline', () {
      expect(
        kUpstreamTabBarBorder,
        const Border(
          top: BorderSide(
            color: CupertinoDynamicColor.withBrightness(
              color: Color(0x4D000000),
              darkColor: Color(0x29000000),
            ),
            width: 0.0,
          ),
        ),
      );
    });

    test('and CupertinoTabBar still defaults to both of them', () {
      // The private aliases in bottom_tab_bar.dart are what the constructor
      // defaults name, so this is what says the aliasing worked. Without it,
      // the two tests above could pass while the widget defaulted to something
      // else entirely.
      final CupertinoTabBar bar = CupertinoTabBar(items: _nativeItems);
      expect(bar.height, kUpstreamTabBarHeight);
      expect(bar.border, kUpstreamTabBarBorder);
    });
  });

  group('without a UITabBar to measure, the box is upstream\'s sum', () {
    // These call boxHeight directly, which is the function both
    // CupertinoTabBar and CupertinoTabScaffold go through. A BuildContext is
    // needed only for the native-eligibility question, so any will do.
    Future<double> boxHeight(
      WidgetTester tester, {
      required List<BottomNavigationBarItem> items,
      required Border? border,
      required double height,
      required double bottomInset,
    }) async {
      late double result;
      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (BuildContext context) {
              result = NativeCupertinoTabBar.boxHeight(
                context: context,
                items: items,
                border: border,
                height: height,
                bottomInset: bottomInset,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return result;
    }

    testWidgets('for a bar left at its defaults', (WidgetTester tester) async {
      expect(
        await boxHeight(
          tester,
          items: _nativeItems,
          border: kUpstreamTabBarBorder,
          height: 50.0,
          bottomInset: 34.0,
        ),
        84.0,
      );
    });

    testWidgets('for every inset, including none at all', (WidgetTester tester) async {
      for (final double inset in <double>[0.0, 20.0, 25.0, 34.0, 44.0]) {
        expect(
          await boxHeight(
            tester,
            items: _nativeItems,
            border: kUpstreamTabBarBorder,
            height: 50.0,
            bottomInset: inset,
          ),
          50.0 + inset,
          reason: 'inset $inset',
        );
      }
    });

    testWidgets('for a caller who chose a height', (WidgetTester tester) async {
      // A chosen height is upstream's API and is honoured whatever the system
      // would rather have. This is the one branch that returns before the
      // bridge is consulted at all, so it is the only one that still means
      // something once the bridge is linked in.
      expect(
        await boxHeight(
          tester,
          items: _nativeItems,
          border: kUpstreamTabBarBorder,
          height: 72.0,
          bottomInset: 34.0,
        ),
        106.0,
      );
    });

    testWidgets('for a caller who chose a border', (WidgetTester tester) async {
      expect(
        await boxHeight(
          tester,
          items: _nativeItems,
          border: const Border(top: BorderSide(color: Color(0xFFFF0000))),
          height: 50.0,
          bottomInset: 34.0,
        ),
        84.0,
      );
    });

    testWidgets('and for items no UITabBarItem can hold', (WidgetTester tester) async {
      expect(
        await boxHeight(
          tester,
          items: _paintedItems,
          border: kUpstreamTabBarBorder,
          height: 50.0,
          bottomInset: 34.0,
        ),
        84.0,
      );
    });
  });

  group('the bridge says nothing rather than inventing a number', () {
    test('for every inset a caller might pass', () {
      for (final double inset in <double>[0.0, 20.0, 34.0, 44.0, 200.0]) {
        expect(
          CupertinoNativeSystem.tabBarHeight(bottomInset: inset),
          isNull,
          reason: 'inset $inset reported a height with no native side linked in',
        );
      }
    });

    test('and for an inset that cannot be one', () {
      // Rejected on the Dart side before the call, and again in Swift. Null
      // here either way, because the bridge is not linked in at all under
      // `flutter test` -- so this pins the contract and not the guard.
      expect(CupertinoNativeSystem.tabBarHeight(bottomInset: -1.0), isNull);
      expect(CupertinoNativeSystem.tabBarHeight(bottomInset: double.nan), isNull);
      expect(CupertinoNativeSystem.tabBarHeight(bottomInset: double.infinity), isNull);
    });
  });

  group('the painted bar and the scaffold still agree', () {
    // The invariant #82 is really about. CupertinoTabScaffold insets its
    // content by the box it believes the bar occupies; if that disagrees with
    // what the bar lays out at, the content stops short of the bar or runs
    // under it. Upstream keeps them in step by having both read
    // `preferredSize`, and this fork by having both call `boxHeight`.
    testWidgets('at the screen edge', (WidgetTester tester) async {
      late double reservedForTheBar;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.only(bottom: 34.0),
            viewPadding: EdgeInsets.only(bottom: 34.0),
          ),
          child: CupertinoApp(
            home: CupertinoTabScaffold(
              tabBar: CupertinoTabBar(items: _nativeItems),
              tabBuilder: (BuildContext context, int index) {
                // The default bar is translucent, so the scaffold reports the
                // obstructed area as padding rather than stopping the content
                // short of it.
                reservedForTheBar = MediaQuery.paddingOf(context).bottom;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(CupertinoTabBar)).height, 84.0);
      expect(reservedForTheBar, 84.0);
    });

    testWidgets('and where there is no bottom inset to add', (WidgetTester tester) async {
      // The row of #82's table that was 33 points wrong on a real device: a
      // bar anywhere the inset is 0 was handed 50 where iOS 26 wants 83. Under
      // test there is no UITabBar, so 50 is right here -- what this pins is
      // that the two sides still say the same 50.
      late double reservedForTheBar;
      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoTabScaffold(
            tabBar: CupertinoTabBar(items: _nativeItems),
            tabBuilder: (BuildContext context, int index) {
              reservedForTheBar = MediaQuery.paddingOf(context).bottom;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(tester.getSize(find.byType(CupertinoTabBar)).height, 50.0);
      expect(reservedForTheBar, 50.0);
    });

    testWidgets('and when the caller chose the height', (WidgetTester tester) async {
      late double reservedForTheBar;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.only(bottom: 34.0),
            viewPadding: EdgeInsets.only(bottom: 34.0),
          ),
          child: CupertinoApp(
            home: CupertinoTabScaffold(
              tabBar: CupertinoTabBar(items: _nativeItems, height: 72.0),
              tabBuilder: (BuildContext context, int index) {
                reservedForTheBar = MediaQuery.paddingOf(context).bottom;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(CupertinoTabBar)).height, 106.0);
      expect(reservedForTheBar, 106.0);
    });
  });
}
