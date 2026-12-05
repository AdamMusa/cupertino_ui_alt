// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// The secondary-click trigger `CupertinoContextMenu` grew for #81.
//
// Here rather than in `test/context_menu_test.dart` because that file is
// forked verbatim from upstream and nothing in this package may edit it. This
// is not a test of the native layer -- `CupertinoContextMenu` has no native
// backend and #73 decided it never will -- but `native/` is where this
// package's own tests live.
//
// What is being tested is a platform branch, so every test pins the platform
// through `TargetPlatformVariant`: the macOS tests assert the new behaviour
// and the iOS ones assert that upstream's is untouched, which is the half that
// would otherwise rot silently. The variant is used rather than a `setUp` that
// assigns `debugDefaultTargetPlatformOverride`, because the binding checks
// that foundation debug variables are unset at the end of the test *body* --
// before any `tearDown` runs -- and fails the test if one was left set.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Counts pushes of `_ContextMenuRoute`, which is how this file can say *when*
/// the menu opened rather than only whether it did.
///
/// `_ContextMenuRouteStatic` is the settled widget and is not in the tree until
/// the route's own open transition has run, so it cannot answer a question
/// about the first few frames. The push can.
class _Pushes extends NavigatorObserver {
  int count = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if ('${route.runtimeType}'.startsWith('_ContextMenuRoute')) {
      count += 1;
    }
  }
}

const TargetPlatformVariant onMacOS = TargetPlatformVariant(<TargetPlatform>{
  TargetPlatform.macOS,
});
const TargetPlatformVariant onIOS = TargetPlatformVariant(<TargetPlatform>{TargetPlatform.iOS});

void main() {
  Widget app(_Pushes pushes) {
    return CupertinoApp(
      navigatorObservers: <NavigatorObserver>[pushes],
      home: CupertinoPageScaffold(
        child: Center(
          child: CupertinoContextMenu(
            actions: const <CupertinoContextMenuAction>[
              CupertinoContextMenuAction(child: Text('Copy')),
              CupertinoContextMenuAction(child: Text('Delete')),
            ],
            // Sized by itself, because the preview rebuilds the child without
            // whatever constrained it in the page.
            child: Container(width: 120.0, height: 80.0, color: CupertinoColors.activeBlue),
          ),
        ),
      ),
    );
  }

  // The widget `_ContextMenuRoute` builds, found the way upstream's own tests
  // find it: by private type name, since neither is exported.
  Finder openMenu() {
    return find.descendant(
      of: find.byType(CupertinoApp),
      matching: find.byWidgetPredicate(
        (Widget w) => '${w.runtimeType}' == '_ContextMenuRouteStatic',
      ),
    );
  }

  Future<void> secondaryTap(WidgetTester tester) {
    return tester.tap(find.byType(CupertinoContextMenu), buttons: kSecondaryButton);
  }

  Future<void> controlTap(WidgetTester tester) async {
    await simulateKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.tap(find.byType(CupertinoContextMenu));
    await simulateKeyUpEvent(LogicalKeyboardKey.controlLeft);
  }

  // Upstream's own tests settle twice around the release, because the decoy
  // animation and the route's open transition are two separate animations.
  Future<void> pressAndHold(WidgetTester tester) async {
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byType(CupertinoContextMenu)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  // One frame and a little: far short of the 800 ms `_previewLongPressTimeout`,
  // so anything that has happened by now did not happen by press and hold.
  Future<void> twoFrames(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
  }

  group('on macOS, a secondary click opens the menu', () {
    testWidgets('where before #81 it did nothing at all', (WidgetTester tester) async {
      final _Pushes pushes = _Pushes();
      await tester.pumpWidget(app(pushes));
      expect(openMenu(), findsNothing);

      await secondaryTap(tester);
      await tester.pumpAndSettle();

      expect(openMenu(), findsOneWidget);
      expect(pushes.count, 1);
    }, variant: onMacOS);

    testWidgets('without waiting out the long-press timeout', (WidgetTester tester) async {
      final _Pushes pushes = _Pushes();
      await tester.pumpWidget(app(pushes));
      await secondaryTap(tester);
      await twoFrames(tester);

      // Already pushed, two frames in.
      expect(pushes.count, 1);
    }, variant: onMacOS);

    testWidgets('where the same two frames of a press and hold open nothing', (
      WidgetTester tester,
    ) async {
      // The control for the test above: without it that one would pass even if
      // the route were being pushed instantly by any gesture at all.
      final _Pushes pushes = _Pushes();
      await tester.pumpWidget(app(pushes));
      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(find.byType(CupertinoContextMenu)),
      );
      await twoFrames(tester);

      expect(pushes.count, 0);

      // Release it. A press left down when the tree is torn down reverses the
      // decoy controller from `dispose`, and upstream's status listener reads
      // `ModalRoute.of` there, which throws on a deactivated element. Not this
      // change's business, but it fails the test if left.
      await gesture.up();
      await tester.pumpAndSettle();
    }, variant: onMacOS);

    testWidgets('and it is the same menu, with the same actions', (WidgetTester tester) async {
      final _Pushes pushes = _Pushes();
      await tester.pumpWidget(app(pushes));
      await secondaryTap(tester);
      await tester.pumpAndSettle();

      // The point of reusing the long-press path rather than writing a second
      // one: nothing about the route changes, so the actions are there and
      // they are the caller's.
      expect(find.descendant(of: openMenu(), matching: find.text('Copy')), findsOneWidget);
      expect(find.descendant(of: openMenu(), matching: find.text('Delete')), findsOneWidget);
    }, variant: onMacOS);

    testWidgets('and a Control-click does the same, whichever button it arrives as', (
      WidgetTester tester,
    ) async {
      // On a Mac, Control-click is a synonym for a right-click. Whether the
      // engine delivers it as a secondary button or as a primary one with the
      // modifier set could not be measured on the machine this was built on,
      // so both paths exist. This covers the primary-with-modifier one; the
      // tests above cover the other.
      final _Pushes pushes = _Pushes();
      await tester.pumpWidget(app(pushes));
      await controlTap(tester);
      await twoFrames(tester);

      expect(pushes.count, 1);
    }, variant: onMacOS);

    testWidgets('while the press and hold still works', (WidgetTester tester) async {
      final _Pushes pushes = _Pushes();
      await tester.pumpWidget(app(pushes));
      await pressAndHold(tester);

      expect(openMenu(), findsOneWidget);
      expect(pushes.count, 1);
    }, variant: onMacOS);

    testWidgets('and a plain click still opens nothing', (WidgetTester tester) async {
      final _Pushes pushes = _Pushes();
      await tester.pumpWidget(app(pushes));
      await tester.tap(find.byType(CupertinoContextMenu));
      await tester.pumpAndSettle();

      expect(openMenu(), findsNothing);
      expect(pushes.count, 0);
    }, variant: onMacOS);
  });

  group('on iOS, nothing upstream does changes', () {
    testWidgets('a secondary click opens nothing', (WidgetTester tester) async {
      // iOS has no right-click, and the recognizer is not wired for the
      // secondary button there, so no secondary pointer is claimed.
      final _Pushes pushes = _Pushes();
      await tester.pumpWidget(app(pushes));
      await secondaryTap(tester);
      await tester.pumpAndSettle();

      expect(openMenu(), findsNothing);
      expect(pushes.count, 0);
    }, variant: onIOS);

    testWidgets('a Control-click does not short-circuit the press and hold', (
      WidgetTester tester,
    ) async {
      final _Pushes pushes = _Pushes();
      await tester.pumpWidget(app(pushes));
      await controlTap(tester);
      await twoFrames(tester);

      expect(pushes.count, 0);
    }, variant: onIOS);

    testWidgets('and the press and hold still works', (WidgetTester tester) async {
      final _Pushes pushes = _Pushes();
      await tester.pumpWidget(app(pushes));
      await pressAndHold(tester);

      expect(openMenu(), findsOneWidget);
      expect(pushes.count, 1);
    }, variant: onIOS);
  });
}
