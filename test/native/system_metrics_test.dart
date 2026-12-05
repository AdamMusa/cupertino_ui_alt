// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// The system bar metrics, which are read from UIKit rather than hardcoded.
//
// Almost nothing about the *numbers* can be tested here. The synchronous FFI
// bridge is not linked into a `flutter test` process, so
// `CupertinoNativeSystem.systemBarHeight` reports null for every bar and the
// widgets fall back to their Cupertino metrics. That is the one thing worth
// pinning: the fallback is what every non-Apple platform gets, and it has to
// be the Cupertino minimum rather than whatever iOS happens to want this year.
//
// The real numbers were measured on simulators and are recorded on #78: a
// standard `UIToolbar` is 44 points through iOS 18 and 48 from iOS 26, and a
// `UINavigationBar` went 44 to 54 in the same release. A test cannot see
// either, which is exactly why reading them at runtime replaced writing them
// down.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the bar index is a wire contract with the Swift side', () {
    test('the order matches SystemBar in ios/Classes/FFIBridge.swift', () {
      // The enum's index is what crosses the C ABI, so reordering these
      // silently asks UIKit for the wrong bar. The Swift side declares the
      // same three raw values and nothing checks the two agree but this.
      expect(CupertinoSystemBar.toolbar.index, 0);
      expect(CupertinoSystemBar.tabBar.index, 1);
      expect(CupertinoSystemBar.navigationBar.index, 2);
      expect(CupertinoSystemBar.values.length, 3);
    });
  });

  group('without the bridge, every bar reports nothing', () {
    test('rather than a number a test host invented', () {
      // Not a quirk of the test environment to work around: a null here is
      // the honest answer on every platform with no such bar, and the callers
      // are written to fall back rather than to trust a zero.
      for (final CupertinoSystemBar bar in CupertinoSystemBar.values) {
        expect(
          CupertinoNativeSystem.systemBarHeight(bar),
          isNull,
          reason: '$bar reported a height with no native side linked in',
        );
      }
    });

    test('and the bridge itself says it is unavailable', () {
      expect(CupertinoNativeSystem.isAvailable, isFalse);
    });
  });

  group('the toolbar falls back to the Cupertino minimum', () {
    testWidgets('44 points, not the 48 iOS 26 gives a UIToolbar', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Align(
            alignment: Alignment.topCenter,
            child: CupertinoToolbar(
              items: <CupertinoToolbarItem>[
                CupertinoToolbarItem(label: 'Done', onPressed: () {}),
              ],
            ),
          ),
        ),
      );

      // 44 is kMinInteractiveDimensionCupertino. It is the right answer for a
      // bar this package paints, and the wrong one for a real `UIToolbar` on
      // iOS 26 -- which is why the native path asks instead of reading this.
      expect(tester.getSize(find.byType(CupertinoToolbar)).height, 44.0);
    });
  });
}
