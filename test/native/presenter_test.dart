// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// The helpers every presenter in this package shares, and the one piece of
// them with arithmetic in it: the anchor rect a popover points at.
//
// Worth its own tests because the failure is invisible in the common case. A
// widget at the top left of an untransformed page has the same rect however it
// is computed, so an anchor that ignores transforms looks right until somebody
// puts the share button inside a scaled subtree -- and then the sheet points at
// empty screen, on an iPad, at runtime, where nothing here can catch it.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:cupertino_ui_alt/src/native/generated/cupertino_native.g.dart';
import 'package:cupertino_ui_alt/src/native/native_presenter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the anchor is where the widget is on screen', (WidgetTester tester) async {
    late BuildContext captured;
    await tester.pumpWidget(
      CupertinoApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 30, top: 50),
            child: SizedBox(
              width: 120,
              height: 40,
              child: Builder(
                builder: (BuildContext context) {
                  captured = context;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      ),
    );

    final NativeRect? anchor = presenterAnchorOf(captured);
    expect(anchor, isNotNull);
    expect(anchor!.x, 30.0);
    expect(anchor.y, 50.0);
    expect(anchor.width, 120.0);
    expect(anchor.height, 40.0);
  });

  testWidgets('a scaled widget anchors to the size the user sees', (
    WidgetTester tester,
  ) async {
    late BuildContext captured;
    await tester.pumpWidget(
      CupertinoApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: Transform.scale(
            scale: 2.0,
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 100,
              height: 20,
              child: Builder(
                builder: (BuildContext context) {
                  captured = context;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      ),
    );

    // The box is 100x20 in its own coordinates and 200x40 on screen. The
    // second is what a popover has to point at: UIKit and AppKit are given a
    // rect in the host view, and the host view is where the scale has already
    // happened.
    final NativeRect? anchor = presenterAnchorOf(captured);
    expect(anchor, isNotNull);
    expect(anchor!.width, 200.0);
    expect(anchor.height, 40.0);
  });

  testWidgets('no render object is no anchor, not a wrong one', (
    WidgetTester tester,
  ) async {
    // A caller presenting from `initState`, or from a widget that has already
    // left the tree. Null is the honest answer and the native side has a
    // documented fall back for it; a zero rect would send an iPad popover to
    // the top-left corner.
    late BuildContext captured;
    await tester.pumpWidget(
      CupertinoApp(
        home: Builder(
          builder: (BuildContext context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pumpWidget(const CupertinoApp(home: SizedBox.shrink()));
    expect(presenterAnchorOf(captured), isNull);
    expect(presenterAnchorOf(null), isNull);
  });

  _presenterTests();

  test('ids are not reused', () {
    final int first = nextPresenterId();
    final int second = nextPresenterId();
    expect(second, greaterThan(first));
  });

  testWidgets('no presenter is available under flutter test', (
    WidgetTester tester,
  ) async {
    // Not a quirk of the harness: it is the no-fallback rule. There is no
    // system share sheet in a test process, and the presenters answer null
    // rather than drawing something that is not one. Every presenter's own
    // tests rest on this.
    late BuildContext captured;
    await tester.pumpWidget(
      CupertinoApp(
        home: Builder(
          builder: (BuildContext context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(isPresenterAvailable(captured), isFalse);
    expect(isPresenterAvailable(captured, macOnly: true), isFalse);
    expect(isPresenterAvailable(null), isFalse);
  });
}

/// The four presenters, under the one condition a test process can produce.
///
/// `flutter test` has no system share sheet and no file picker, so every one of
/// these answers null — and that is not a limitation of the tests, it is the
/// contract. These four break the rule the rest of the package follows: there
/// is no composed form, so where the system interface is absent they do
/// nothing visible and say so. Null is the signal, and the thing worth pinning
/// is that it is **distinct from the user cancelling**, which is a result
/// saying `completed: false`, or an empty list, or a box holding a null path.
///
/// What a test cannot reach is the system interface itself. Those were probed
/// against the real classes instead, and the numbers are in the source.
void _presenterTests() {
  group('the no-fallback rule', () {
    testWidgets('the share sheet answers null rather than imitating one', (
      WidgetTester tester,
    ) async {
      late BuildContext captured;
      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (BuildContext context) {
              captured = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(CupertinoShareSheet.isAvailable(captured), isFalse);
      final CupertinoShareResult? result = await CupertinoShareSheet.show(
        captured,
        items: <CupertinoShareItem>[const CupertinoShareItem.text('hello')],
      );
      // Null, not `completed: false`. A caller that wants to grey the button
      // out has to be able to tell "there is nothing here" from "they changed
      // their mind", and the only difference is this.
      expect(result, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the streaming pickers hand back no handle', (
      WidgetTester tester,
    ) async {
      late BuildContext captured;
      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (BuildContext context) {
              captured = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      // No handle at all, rather than a handle that never reports: a caller
      // holding one would wait for an `onClosed` that cannot come.
      expect(
        CupertinoColorPicker.show(captured, onChanged: (Color _) {}),
        isNull,
      );
      expect(
        CupertinoFontPicker.show(captured, onChanged: (CupertinoFontSelection _) {}),
        isNull,
      );
      expect(CupertinoColorPicker.isAvailable(captured), isFalse);
      expect(CupertinoFontPicker.isAvailable(captured), isFalse);
    });

    testWidgets('all three file-picker modes answer null', (WidgetTester tester) async {
      late BuildContext captured;
      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (BuildContext context) {
              captured = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(await CupertinoFilePicker.openFiles(captured), isNull);
      expect(await CupertinoFilePicker.openDirectory(captured), isNull);
      expect(await CupertinoFilePicker.save(captured), isNull);
      // Saving is the one thing iOS has no interface for at all, so it is
      // false there even where the rest is true. Here everything is false,
      // which is why this only pins that the narrower one is not somehow
      // wider.
      expect(CupertinoFilePicker.isSaveAvailable(captured), isFalse);
      expect(CupertinoFilePicker.isAvailable(captured), isFalse);
    });

    test('dismissing what was never presented is a no-op', () async {
      // A `dispose` that cleans up after a picker it has already walked away
      // from calls these unconditionally, so they have to be safe when nothing
      // is up — and safe here, where there is no native side to send to.
      await CupertinoShareSheet.dismiss();
      await CupertinoFilePicker.dismiss();
    });
  });

  group('the values that cross the channel', () {
    test('a share item carries exactly one of the three', () {
      // The wire struct is "exactly one field set" and the three named
      // constructors are the only way to build one, so this is the invariant
      // rather than a convention.
      const CupertinoShareItem text = CupertinoShareItem.text('hello');
      expect(text.text, 'hello');
      expect(text.url, isNull);
      expect(text.filePath, isNull);

      final CupertinoShareItem link = CupertinoShareItem.link(
        Uri.parse('https://example.com'),
      );
      expect(link.url, isNotNull);
      expect(link.text, isNull);
      expect(link.filePath, isNull);

      const CupertinoShareItem file = CupertinoShareItem.file('/tmp/a.png');
      expect(file.filePath, '/tmp/a.png');
      expect(file.text, isNull);
      expect(file.url, isNull);
    });

    test('a font selection styles by family, never by PostScript name', () {
      // The measured reason, kept here so it cannot regress quietly: Flutter
      // resolves a non-asset `fontFamily` through Core Text's family-name
      // attribute, and a PostScript name matches nothing there — the text
      // would fall back to the system font with no error at all. So the exact
      // face is unreachable through `TextStyle` and `postScriptName` is for
      // persisting and handing back, not for styling.
      const CupertinoFontSelection selection = CupertinoFontSelection(
        familyName: 'Helvetica Neue',
        postScriptName: 'HelveticaNeue-CondensedBlack',
        size: 17,
        bold: true,
      );
      final TextStyle style = selection.toTextStyle();
      expect(style.fontFamily, 'Helvetica Neue');
      expect(style.fontFamily, isNot('HelveticaNeue-CondensedBlack'));
      expect(style.fontSize, 17);
      expect(style.fontWeight, FontWeight.bold);
    });

    test('a picked path is told apart from a cancelled picker', () {
      // Why the two single-path modes box their answer at all: `null` from the
      // call means there was no picker, and a box holding a null path means
      // there was one and the user walked away. Collapsing them would lose the
      // difference the whole tranche turns on.
      const CupertinoFilePickerPath chosen = CupertinoFilePickerPath('/tmp/a.txt');
      const CupertinoFilePickerPath cancelled = CupertinoFilePickerPath(null);
      expect(chosen.isChosen, isTrue);
      expect(cancelled.isChosen, isFalse);
    });
  });
}
