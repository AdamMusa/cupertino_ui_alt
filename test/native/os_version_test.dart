// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// The version gate that decides whether a control whose system class arrived
// after this plugin's deployment floor has a backend on the machine it is
// running on.
//
// What is testable here is the comparison and the declarations. Whether the
// gate lets `NSComboButton` through is a property of the Mac the test happens
// to run on, so it is asserted as a consequence of the reported version rather
// than as a fixed answer.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CupertinoOSVersion orders versions', () {
    test('by major, then minor, then patch', () {
      expect(const CupertinoOSVersion(13) >= const CupertinoOSVersion(12), isTrue);
      expect(const CupertinoOSVersion(12) >= const CupertinoOSVersion(13), isFalse);
      expect(const CupertinoOSVersion(13, 1) >= const CupertinoOSVersion(13), isTrue);
      expect(const CupertinoOSVersion(13) >= const CupertinoOSVersion(13, 1), isFalse);
      expect(
        const CupertinoOSVersion(13, 4, 1) >= const CupertinoOSVersion(13, 4),
        isTrue,
      );
      expect(
        const CupertinoOSVersion(13, 4) >= const CupertinoOSVersion(13, 4, 1),
        isFalse,
      );
    });

    test('a version is not older than itself', () {
      // The gate is `running >= minimum`, so a machine on exactly the minimum
      // must pass. Off by one here and NSComboButton would be unreachable on
      // macOS 13.0.0 itself.
      const CupertinoOSVersion thirteen = CupertinoOSVersion(13);
      expect(thirteen >= thirteen, isTrue);
      expect(thirteen < thirteen, isFalse);
    });

    test('two versions that differ compare unequal', () {
      // Without this the rest of the group could pass vacuously.
      expect(const CupertinoOSVersion(13), isNot(const CupertinoOSVersion(14)));
      expect(const CupertinoOSVersion(13), const CupertinoOSVersion(13, 0, 0));
      expect(
        const CupertinoOSVersion(13).hashCode,
        const CupertinoOSVersion(13, 0, 0).hashCode,
      );
    });

    test('reads back as a version string', () {
      expect(const CupertinoOSVersion(17, 4, 1).toString(), '17.4.1');
    });
  });

  group('which controls declare a minimum', () {
    test('comboButton needs macOS 13', () {
      expect(
        CupertinoNativeControl.comboButton.minimumMacOS,
        const CupertinoOSVersion(13),
      );
    });

    test('pasteControl needs iOS 16 and contentUnavailableView iOS 17', () {
      expect(
        CupertinoNativeControl.pasteControl.minimumIOS,
        const CupertinoOSVersion(16),
      );
      expect(
        CupertinoNativeControl.contentUnavailableView.minimumIOS,
        const CupertinoOSVersion(17),
      );
    });

    test('glassContainer needs 26 on both platforms', () {
      // The first control here gated on both sides at once, and the first
      // gated on the same number on both: UIGlassContainerEffect and
      // NSGlassEffectContainerView shipped together in iOS 26 and macOS 26,
      // and there is no older class on either platform that merges glass.
      expect(
        CupertinoNativeControl.glassContainer.minimumIOS,
        const CupertinoOSVersion(26),
      );
      expect(
        CupertinoNativeControl.glassContainer.minimumMacOS,
        const CupertinoOSVersion(26),
      );
    });

    test('a minimum is declared for one platform only', () {
      // Each of these three is a control one platform has and the other does
      // not, so a minimum on the other side would be a minimum on a backend
      // that is not there — which would read as "supported above version N"
      // rather than "absent".
      expect(CupertinoNativeControl.comboButton.minimumIOS, isNull);
      expect(CupertinoNativeControl.pasteControl.minimumMacOS, isNull);
      expect(CupertinoNativeControl.contentUnavailableView.minimumMacOS, isNull);

      // The calendar is the other shape: both platforms have one, but only
      // UIKit's is recent. `NSDatePicker` has drawn a month grid at every
      // version this package supports, so a macOS minimum here would be
      // inventing a floor that does not exist.
      expect(CupertinoNativeControl.calendarView.minimumIOS, const CupertinoOSVersion(16));
      expect(CupertinoNativeControl.calendarView.minimumMacOS, isNull);
    });

    test('every other control is satisfied by the deployment floor', () {
      // A control that quietly grows a minimum should have to say so here.
      // The floors themselves are in the podspecs; anything above them is a
      // runtime decision and belongs in these lists.
      final List<CupertinoNativeControl> gatedOnMacOS = CupertinoNativeControl.values
          .where((CupertinoNativeControl c) => c.minimumMacOS != null)
          .toList();
      expect(gatedOnMacOS, <CupertinoNativeControl>[
        CupertinoNativeControl.comboButton,
        CupertinoNativeControl.glassContainer,
      ]);

      final List<CupertinoNativeControl> gatedOnIOS = CupertinoNativeControl.values
          .where((CupertinoNativeControl c) => c.minimumIOS != null)
          .toList();
      // Declaration order, which is where glassContainer sits in the enum.
      expect(gatedOnIOS, <CupertinoNativeControl>[
        CupertinoNativeControl.pasteControl,
        CupertinoNativeControl.contentUnavailableView,
        CupertinoNativeControl.glassContainer,
        CupertinoNativeControl.calendarView,
      ]);
    });
  });

  group('the gate under flutter test', () {
    test('no control is reported as backed, because none can be', () {
      // Platform views do not composite under WidgetTester, so the backend is
      // off entirely here. This is the same reason upstream's suite runs
      // unmodified, and it is worth pinning: a change that made
      // supportedControls answer from the host Mac rather than from the
      // process would make every widget in that suite try to embed a platform
      // view.
      expect(CupertinoNativeBackend.isAvailable, isFalse);
      expect(CupertinoNativeBackend.isFlutterTest, isTrue);
    });
  });
}
