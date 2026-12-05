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

    test('every other control is satisfied by the deployment floor', () {
      // A control that quietly grows a minimum should have to say so here.
      // The floor itself is in the podspecs; anything above it is a runtime
      // decision and belongs in this list.
      final List<CupertinoNativeControl> gated = CupertinoNativeControl.values
          .where((CupertinoNativeControl c) => c.minimumMacOS != null)
          .toList();
      expect(gated, <CupertinoNativeControl>[CupertinoNativeControl.comboButton]);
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
