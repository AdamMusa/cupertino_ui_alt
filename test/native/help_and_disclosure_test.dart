// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// CupertinoHelpButton and CupertinoDisclosureButton, which are one AppKit
// class -- NSButton -- wearing two bezel styles. #103.
//
// The native path is invisible here, as everywhere in `native/`: the backend
// is off under `flutter test`, so every widget below is the painted one. What
// is testable is the part that would be wrong without anybody noticing.
//
// The boxes, first. Both of these are controls whose size is the system's and
// not the caller's: measured off NSButton.intrinsicContentSize on macOS 27,
// 24 by 24 for the help button and the bezeled chevron, and a flat 13 by 13
// for the plain one. The painted implementation is also the measure the system
// button fills, so a painted box that drifted would move the real control too.
//
// Then the direction of the chevron, which is the entire meaning of the
// control. Rendered at 4x from a real NSButton, it points right when collapsed
// and down when expanded; a fallback that had those the wrong way round would
// look fine and say the opposite of what is true.
//
// And last, that neither draws its label. Both bezels report the same
// intrinsic size for a title of 0, 1, 8 and 40 characters, so the string is an
// accessibility label and nothing else -- it must reach the semantics tree and
// must not reach the screen.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
// For the measured boxes, which are not part of the public surface: a caller
// is given the control, not its metrics.
import 'package:cupertino_ui_alt/src/native/cupertino_disclosure_button.dart';
import 'package:cupertino_ui_alt/src/native/cupertino_help_button.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Size> sizeOf(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(CupertinoApp(home: Center(child: widget)));
  return tester.getSize(find.byWidget(widget));
}

void main() {
  group('the help button is the box AppKit gives it', () {
    test('which is the measured 24, exported as a constant', () {
      expect(kCupertinoHelpButtonSize, 24.0);
    });

    testWidgets('and the widget takes exactly that', (WidgetTester tester) async {
      expect(
        await sizeOf(tester, CupertinoHelpButton(onPressed: () {})),
        const Size(24.0, 24.0),
      );
    });

    testWidgets('whatever its label says, because the bezel draws none', (
      WidgetTester tester,
    ) async {
      for (final String label in <String>['', '?', 'Help', 'M' * 40]) {
        expect(
          await sizeOf(tester, CupertinoHelpButton(semanticsLabel: label, onPressed: () {})),
          const Size(24.0, 24.0),
          reason: 'label of ${label.length} characters',
        );
      }
    });

    testWidgets('and the label reaches semantics, not the screen', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: CupertinoHelpButton(semanticsLabel: 'Help with exporting', onPressed: () {}),
          ),
        ),
      );
      expect(find.text('Help with exporting'), findsNothing);
      expect(
        tester.getSemantics(find.byType(CupertinoHelpButton)),
        matchesSemantics(label: 'Help with exporting', isButton: true, isEnabled: true, hasEnabledState: true, hasTapAction: true),
      );
    });

    testWidgets('a press reports once', (WidgetTester tester) async {
      int presses = 0;
      await tester.pumpWidget(
        CupertinoApp(home: Center(child: CupertinoHelpButton(onPressed: () => presses++))),
      );
      await tester.tap(find.byType(CupertinoHelpButton));
      expect(presses, 1);
    });

    testWidgets('and a button with no callback takes none', (WidgetTester tester) async {
      await tester.pumpWidget(
        const CupertinoApp(home: Center(child: CupertinoHelpButton())),
      );
      await tester.tap(find.byType(CupertinoHelpButton));
      expect(
        tester.getSemantics(find.byType(CupertinoHelpButton)),
        matchesSemantics(label: 'Help', isButton: true, hasEnabledState: true),
      );
    });

    testWidgets('as does one that was disabled while still holding one', (
      WidgetTester tester,
    ) async {
      int presses = 0;
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: CupertinoHelpButton(enabled: false, onPressed: () => presses++),
          ),
        ),
      );
      await tester.tap(find.byType(CupertinoHelpButton));
      expect(presses, 0);
    });
  });

  group('the disclosure control is two sizes, and they are the system\'s', () {
    test('13 for the plain chevron and 24 for the bezeled one', () {
      expect(kCupertinoDisclosureButtonPlainSize, 13.0);
      expect(kCupertinoDisclosureButtonBezeledSize, 24.0);
    });

    testWidgets('and the widget takes exactly those', (WidgetTester tester) async {
      expect(
        await sizeOf(tester, const CupertinoDisclosureButton(expanded: false)),
        const Size(13.0, 13.0),
      );
      expect(
        await sizeOf(
          tester,
          const CupertinoDisclosureButton(
            expanded: false,
            style: CupertinoDisclosureButtonStyle.bezeled,
          ),
        ),
        const Size(24.0, 24.0),
      );
    });

    testWidgets('neither of which moves with the state or the label', (
      WidgetTester tester,
    ) async {
      for (final bool expanded in <bool>[false, true]) {
        for (final String label in <String>['', 'Advanced', 'M' * 40]) {
          expect(
            await sizeOf(
              tester,
              CupertinoDisclosureButton(
                expanded: expanded,
                semanticsLabel: label,
                onChanged: (bool _) {},
              ),
            ),
            const Size(13.0, 13.0),
            reason: 'expanded $expanded, label of ${label.length} characters',
          );
        }
      }
    });

    test('and plain is the default, as the bare chevron is the Mac\'s', () {
      expect(
        const CupertinoDisclosureButton(expanded: false).style,
        CupertinoDisclosureButtonStyle.plain,
      );
    });
  });

  group('the chevron points where a real NSButton points it', () {
    // Read pixel by pixel off a button in a real window on macOS 27, because
    // this is the control's entire meaning and the two styles disagree:
    // `.disclosure` turns the way a sidebar's triangle does, and
    // `.pushDisclosure` is the "show more / show less" button.
    Future<IconData> glyph(
      WidgetTester tester, {
      required bool expanded,
      required CupertinoDisclosureButtonStyle style,
    }) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: CupertinoDisclosureButton(
              expanded: expanded,
              style: style,
              onChanged: (bool _) {},
            ),
          ),
        ),
      );
      return tester.widget<CupertinoIcon>(find.byType(CupertinoIcon)).icon!;
    }

    testWidgets('the plain one points right when closed, down when open', (
      WidgetTester tester,
    ) async {
      const CupertinoDisclosureButtonStyle plain = CupertinoDisclosureButtonStyle.plain;
      expect(
        await glyph(tester, expanded: false, style: plain),
        CupertinoIcons.chevron_right,
      );
      expect(
        await glyph(tester, expanded: true, style: plain),
        CupertinoIcons.chevron_down,
      );
    });

    testWidgets('and the bezeled one down when closed, up when open', (
      WidgetTester tester,
    ) async {
      const CupertinoDisclosureButtonStyle bezeled = CupertinoDisclosureButtonStyle.bezeled;
      expect(
        await glyph(tester, expanded: false, style: bezeled),
        CupertinoIcons.chevron_down,
      );
      expect(
        await glyph(tester, expanded: true, style: bezeled),
        CupertinoIcons.chevron_up,
      );
    });

    testWidgets('so the two styles never draw the same glyph in the same state', (
      WidgetTester tester,
    ) async {
      // The assertion that would have caught the first version of this widget,
      // which drew both styles the plain one's way.
      for (final bool expanded in <bool>[false, true]) {
        expect(
          await glyph(tester, expanded: expanded, style: CupertinoDisclosureButtonStyle.plain),
          isNot(
            await glyph(
              tester,
              expanded: expanded,
              style: CupertinoDisclosureButtonStyle.bezeled,
            ),
          ),
          reason: 'expanded $expanded',
        );
      }
    });
  });

  group('the disclosure control reports the state it moved to', () {
    testWidgets('closed to open', (WidgetTester tester) async {
      final List<bool> reported = <bool>[];
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: CupertinoDisclosureButton(expanded: false, onChanged: reported.add),
          ),
        ),
      );
      await tester.tap(find.byType(CupertinoDisclosureButton));
      expect(reported, <bool>[true]);
    });

    testWidgets('and open to closed', (WidgetTester tester) async {
      final List<bool> reported = <bool>[];
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: CupertinoDisclosureButton(expanded: true, onChanged: reported.add),
          ),
        ),
      );
      await tester.tap(find.byType(CupertinoDisclosureButton));
      expect(reported, <bool>[false]);
    });

    testWidgets('but holds no state of its own: a parent that refuses is obeyed', (
      WidgetTester tester,
    ) async {
      // The widget shows what it was given and nothing else. A parent that
      // takes the report and does not act on it leaves the chevron where it
      // was -- which is what lets a disclosure be refused, and is why this is
      // shaped like CupertinoSwitch rather than holding a bool.
      int reports = 0;
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: CupertinoDisclosureButton(expanded: false, onChanged: (bool _) => reports++),
          ),
        ),
      );
      await tester.tap(find.byType(CupertinoDisclosureButton));
      await tester.pump();
      expect(reports, 1);
      expect(
        tester.widget<CupertinoIcon>(find.byType(CupertinoIcon)).icon,
        CupertinoIcons.chevron_right,
      );
    });

    testWidgets('and with no callback it reports nothing and takes no tap', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const CupertinoApp(home: Center(child: CupertinoDisclosureButton(expanded: false))),
      );
      await tester.tap(find.byType(CupertinoDisclosureButton));
      expect(tester.takeException(), isNull);
    });
  });

  group('both controls are buttons to a screen reader', () {
    testWidgets('and the disclosure one publishes its expansion', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: CupertinoDisclosureButton(
              expanded: true,
              semanticsLabel: 'Advanced',
              onChanged: (bool _) {},
            ),
          ),
        ),
      );
      final Finder semantics = find.descendant(
        of: find.byType(CupertinoDisclosureButton),
        matching: find.byType(Semantics),
      );
      expect(
        tester.getSemantics(semantics.first),
        matchesSemantics(
          label: 'Advanced',
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          hasTapAction: true,
          hasExpandedState: true,
          isExpanded: true,
        ),
      );
    });

    testWidgets('and says so when it is closed', (WidgetTester tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: CupertinoDisclosureButton(
              expanded: false,
              semanticsLabel: 'Advanced',
              onChanged: (bool _) {},
            ),
          ),
        ),
      );
      final Finder semantics = find.descendant(
        of: find.byType(CupertinoDisclosureButton),
        matching: find.byType(Semantics),
      );
      expect(
        tester.getSemantics(semantics.first),
        matchesSemantics(
          label: 'Advanced',
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          hasTapAction: true,
          hasExpandedState: true,
        ),
      );
    });
  });

  group('both are macOS-only, which is a platform fact and not a gate', () {
    testWidgets('and under flutter test there is no backend at all', (
      WidgetTester tester,
    ) async {
      // What every test above really rests on: the backend is off in this
      // process, so each widget here is the painted one. `supportedControls`
      // is not that switch -- it answers for the platform the suite happens to
      // run on -- so this asks the switch itself.
      expect(CupertinoNativeBackend.isAvailable, isFalse);
    });

    testWidgets('and each one still builds with no native side to reach', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CupertinoHelpButton(onPressed: () {}),
                CupertinoDisclosureButton(expanded: false, onChanged: (bool _) {}),
                const CupertinoDisclosureButton(
                  expanded: true,
                  style: CupertinoDisclosureButtonStyle.bezeled,
                ),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(CupertinoHelpButton), findsOneWidget);
      expect(find.byType(CupertinoDisclosureButton), findsNWidgets(2));
    });
  });
}
