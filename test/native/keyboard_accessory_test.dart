// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Tranche 12: the bar above the keyboard.
//
// `CupertinoKeyboardAccessory` is the one widget in this package whose *native*
// half is not a platform view: the bar is a `UIToolbar` set as the focused
// `UITextField`'s `inputAccessoryView`, so there is no view id, no measured
// box, and nothing a widget test can see of it. What a widget test can see is
// the other half, and it is the half that matters most here — the composed bar,
// which is what runs under `flutter test`, on macOS, on every non-Apple
// platform, and on iOS whenever the focused field kept upstream's painted
// implementation. `inputFormatters` alone puts a great many ordinary form
// fields in that last case.
//
// So the suppression logic is the thing to pin. The composed bar must be drawn
// exactly when no native field is carrying one, and must be gone the moment one
// is — a bar drawn twice is worse than a bar drawn never, and both failures are
// invisible to the type system.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:flutter_test/flutter_test.dart';

/// The logical height of the keyboard these tests pretend is up.
const double kKeyboard = 300.0;

/// Raises a keyboard of [logical] points by setting the view's own inset.
///
/// The accessory reads `MediaQuery.viewInsetsOf` inside the overlay, which
/// comes from the view, so this is the knob that moves it. The view's insets
/// are in physical pixels, hence the ratio.
void raiseKeyboard(WidgetTester tester, {double logical = kKeyboard}) {
  final double ratio = tester.view.devicePixelRatio;
  tester.view.viewInsets = FakeViewPadding(bottom: logical * ratio);
  addTearDown(tester.view.resetViewInsets);
}

/// A [CupertinoApp] with an accessory bar of [items] around [child].
Widget app({
  required List<CupertinoToolbarItem> items,
  Color? itemColor,
  Widget child = const SizedBox.shrink(),
}) {
  return CupertinoApp(
    home: CupertinoPageScaffold(
      child: CupertinoKeyboardAccessory(items: items, itemColor: itemColor, child: child),
    ),
  );
}

/// One flexible space and one Done button, which is the bar nearly every iOS
/// form puts above the keyboard.
List<CupertinoToolbarItem> doneBar({VoidCallback? onPressed, String label = 'Done'}) {
  return <CupertinoToolbarItem>[
    const CupertinoToolbarItem.flexibleSpace(),
    CupertinoToolbarItem(
      label: label,
      style: CupertinoToolbarItemStyle.done,
      onPressed: onPressed,
    ),
  ];
}

void main() {
  setUp(() {
    _Dependent.builds = 0;
  });

  group('the composed bar, which is what runs here', () {
    testWidgets('nothing is drawn while no keyboard is up', (WidgetTester tester) async {
      // The widget is in the tree and the items are real; the bar is absent
      // because there is nothing for it to sit above. Written as an absence
      // test on purpose: the failure mode of an overlay child is that it is
      // always there, and nothing else in the suite would notice.
      await tester.pumpWidget(app(items: doneBar()));
      expect(find.text('Done'), findsNothing);
    });

    testWidgets('the bar appears above the keyboard', (WidgetTester tester) async {
      raiseKeyboard(tester);
      await tester.pumpWidget(app(items: doneBar()));
      await tester.pump();
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('its bottom edge sits exactly on the keyboard', (WidgetTester tester) async {
      // The one geometric claim this widget makes. A bar at the wrong height
      // is the single most likely way for this to be wrong and still render,
      // so the number is asserted rather than eyeballed.
      raiseKeyboard(tester);
      await tester.pumpWidget(app(items: doneBar()));
      await tester.pump();
      final Rect bar = tester.getRect(find.byType(CupertinoToolbar));
      expect(bar.bottom, tester.view.physicalSize.height / tester.view.devicePixelRatio - kKeyboard);
      // And it spans the width: `UIToolbar` does, and so must this.
      expect(bar.left, 0.0);
      expect(bar.right, tester.view.physicalSize.width / tester.view.devicePixelRatio);
    });

    testWidgets('it goes away again when the keyboard does', (WidgetTester tester) async {
      raiseKeyboard(tester);
      await tester.pumpWidget(app(items: doneBar()));
      await tester.pump();
      expect(find.text('Done'), findsOneWidget);
      tester.view.resetViewInsets();
      await tester.pump();
      expect(find.text('Done'), findsNothing);
    });

    testWidgets('an item fires, and a disabled one does not', (WidgetTester tester) async {
      int pressed = 0;
      raiseKeyboard(tester);
      await tester.pumpWidget(app(items: doneBar(onPressed: () => pressed += 1)));
      await tester.pump();
      await tester.tap(find.text('Done'));
      expect(pressed, 1);

      // A null callback is what disables an item, here as everywhere else in
      // this package. The item is still drawn -- UIKit draws a disabled
      // UIBarButtonItem too -- and tapping it does nothing.
      await tester.pumpWidget(app(items: doneBar()));
      await tester.pump();
      expect(find.text('Done'), findsOneWidget);
      await tester.tap(find.text('Done'));
      expect(pressed, 1);
    });

    testWidgets('the item colour reaches the composed bar', (WidgetTester tester) async {
      raiseKeyboard(tester);
      await tester.pumpWidget(
        app(items: doneBar(onPressed: () {}), itemColor: const Color(0xFFFF0000)),
      );
      await tester.pump();
      final CupertinoToolbar bar = tester.widget(find.byType(CupertinoToolbar));
      expect(bar.itemColor, const Color(0xFFFF0000));
    });

    testWidgets('an empty bar is refused rather than drawn', (WidgetTester tester) async {
      // A `UIToolbar` with no items is a visible empty bar above the keyboard,
      // not the absence of one, so there is no sensible thing to do with an
      // empty list. The assert says what to do instead.
      expect(
        () => CupertinoKeyboardAccessory(
          items: const <CupertinoToolbarItem>[],
          child: const SizedBox.shrink(),
        ),
        throwsA(
          isA<AssertionError>().having(
            (AssertionError e) => e.message.toString(),
            'message',
            contains('at least one item'),
          ),
        ),
      );
    });
  });

  group('the claim, which is how the two halves avoid drawing two bars', () {
    testWidgets('a claim hides the composed bar and a release brings it back', (
      WidgetTester tester,
    ) async {
      // This is the native half's side of the contract, exercised without a
      // native field: on iOS a focused `NativeCupertinoTextField` claims the
      // bar because UIKit is already drawing it as `inputAccessoryView`. Under
      // `flutter test` no field ever claims, which is exactly why this has to
      // be tested through the handle instead -- otherwise the suppression path
      // has no coverage at all.
      late CupertinoKeyboardAccessoryHandle handle;
      raiseKeyboard(tester);
      await tester.pumpWidget(
        app(
          items: doneBar(onPressed: () {}),
          child: Builder(
            builder: (BuildContext context) {
              handle = CupertinoKeyboardAccessory.maybeOf(context)!;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Done'), findsOneWidget);

      final Object field = Object();
      handle.claim(field);
      await tester.pump();
      await tester.pump();
      expect(find.text('Done'), findsNothing, reason: 'a claimed bar must not be composed too');

      handle.release(field);
      await tester.pump();
      await tester.pump();
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('two claims from one field release once', (WidgetTester tester) async {
      // A field claims on every focus change and can be rebuilt while focused,
      // so a claim has to be idempotent. Were this a counter, a field that
      // claimed twice and released once would suppress the composed bar for
      // every other field in the subtree, forever.
      late CupertinoKeyboardAccessoryHandle handle;
      raiseKeyboard(tester);
      await tester.pumpWidget(
        app(
          items: doneBar(onPressed: () {}),
          child: Builder(
            builder: (BuildContext context) {
              handle = CupertinoKeyboardAccessory.maybeOf(context)!;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pump();
      final Object field = Object();
      handle.claim(field);
      handle.claim(field);
      await tester.pump();
      await tester.pump();
      expect(find.text('Done'), findsNothing);
      handle.release(field);
      await tester.pump();
      await tester.pump();
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('two fields, and the bar stays hidden until both let go', (
      WidgetTester tester,
    ) async {
      // Two native fields can both be claimants for a moment while focus moves
      // from one to the other, and the composed bar must not flash in between.
      late CupertinoKeyboardAccessoryHandle handle;
      raiseKeyboard(tester);
      await tester.pumpWidget(
        app(
          items: doneBar(onPressed: () {}),
          child: Builder(
            builder: (BuildContext context) {
              handle = CupertinoKeyboardAccessory.maybeOf(context)!;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pump();
      final Object first = Object();
      final Object second = Object();
      handle.claim(first);
      handle.claim(second);
      await tester.pump();
      await tester.pump();
      expect(find.text('Done'), findsNothing);
      handle.release(first);
      await tester.pump();
      await tester.pump();
      expect(find.text('Done'), findsNothing, reason: 'the second field is still carrying it');
      handle.release(second);
      await tester.pump();
      await tester.pump();
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('releasing a token that never claimed does nothing', (WidgetTester tester) async {
      late CupertinoKeyboardAccessoryHandle handle;
      raiseKeyboard(tester);
      await tester.pumpWidget(
        app(
          items: doneBar(onPressed: () {}),
          child: Builder(
            builder: (BuildContext context) {
              handle = CupertinoKeyboardAccessory.maybeOf(context)!;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pump();
      handle.release(Object());
      await tester.pump();
      await tester.pump();
      expect(find.text('Done'), findsOneWidget);
    });
  });

  group('the handle, which is all a field is given', () {
    testWidgets('there is none above an unwrapped field', (WidgetTester tester) async {
      CupertinoKeyboardAccessoryHandle? found = _sentinel;
      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (BuildContext context) {
              found = CupertinoKeyboardAccessory.maybeOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(found, isNull);
    });

    testWidgets('it carries the items and the colour the widget was given', (
      WidgetTester tester,
    ) async {
      late CupertinoKeyboardAccessoryHandle handle;
      final List<CupertinoToolbarItem> items = doneBar(onPressed: () {});
      await tester.pumpWidget(
        app(
          items: items,
          itemColor: const Color(0xFF00FF00),
          child: Builder(
            builder: (BuildContext context) {
              handle = CupertinoKeyboardAccessory.maybeOf(context)!;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(handle.items, same(items));
      expect(handle.itemColor, const Color(0xFF00FF00));
    });

    testWidgets('pressed runs the item at that index, and nothing else', (
      WidgetTester tester,
    ) async {
      // The index the native side sends counts spacers, exactly as
      // `UIToolbar.items` does. Index 0 here is the flexible space, which has
      // no callback and must not be mistaken for the button beside it.
      int pressed = 0;
      late CupertinoKeyboardAccessoryHandle handle;
      await tester.pumpWidget(
        app(
          items: doneBar(onPressed: () => pressed += 1),
          child: Builder(
            builder: (BuildContext context) {
              handle = CupertinoKeyboardAccessory.maybeOf(context)!;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      handle.pressed(1);
      expect(pressed, 1);
      handle.pressed(0);
      expect(pressed, 1, reason: 'a spacer has no callback to run');
    });

    testWidgets('an index from a bar that has since changed is ignored', (
      WidgetTester tester,
    ) async {
      // A tap can arrive from a `UIToolbar` built out of items the Dart side
      // has already replaced, so the index is range checked rather than
      // trusted. Reaching past the end would throw inside a platform channel
      // callback, where there is nothing to catch it.
      late CupertinoKeyboardAccessoryHandle handle;
      await tester.pumpWidget(
        app(
          items: doneBar(onPressed: () {}),
          child: Builder(
            builder: (BuildContext context) {
              handle = CupertinoKeyboardAccessory.maybeOf(context)!;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(() => handle.pressed(2), returnsNormally);
      expect(() => handle.pressed(-1), returnsNormally);
      expect(() => handle.pressed(9999), returnsNormally);
    });
  });

  group('what counts as a change, which decides when UIKit rebuilds the bar', () {
    // `updateShouldNotify` on the scope. A field depends on it, and a field
    // that rebuilds sends the whole struct down again -- so a scope that
    // notified on every frame would have UIKit rebuilding the bar on every
    // frame, and one that never notified would leave a stale bar above the
    // keyboard. Neither is visible without these.

    /// How many times a field under the bar was rebuilt.
    testWidgets('the same list and colour is not a change', (WidgetTester tester) async {
      final List<CupertinoToolbarItem> items = doneBar(onPressed: () {});
      await tester.pumpWidget(app(items: items, child: dependent));
      final int first = _Dependent.builds;
      await tester.pumpWidget(app(items: items, child: dependent));
      expect(_Dependent.builds, first, reason: 'nothing about the bar changed');
    });

    testWidgets('a list rebuilt inline, with equal items, is not a change', (
      WidgetTester tester,
    ) async {
      // The case that makes this worth writing: a caller who writes the items
      // inline in `build` hands over a new List of new CupertinoToolbarItems
      // every frame. Compared by identity alone that is a change every frame.
      await tester.pumpWidget(app(items: doneBar(onPressed: () {}), child: dependent));
      final int first = _Dependent.builds;
      await tester.pumpWidget(app(items: doneBar(onPressed: () {}), child: dependent));
      expect(_Dependent.builds, first);
    });

    testWidgets('a different label is a change', (WidgetTester tester) async {
      await tester.pumpWidget(app(items: doneBar(onPressed: () {}), child: dependent));
      final int first = _Dependent.builds;
      await tester.pumpWidget(
        app(items: doneBar(onPressed: () {}, label: 'Next'), child: dependent),
      );
      expect(_Dependent.builds, greaterThan(first));
    });

    testWidgets('an item becoming disabled is a change', (WidgetTester tester) async {
      // Whether the callback is null is the only thing about it that crosses
      // the wire, as `UIBarButtonItem.isEnabled`.
      await tester.pumpWidget(app(items: doneBar(onPressed: () {}), child: dependent));
      final int first = _Dependent.builds;
      await tester.pumpWidget(app(items: doneBar(), child: dependent));
      expect(_Dependent.builds, greaterThan(first));
    });

    testWidgets('a different colour is a change', (WidgetTester tester) async {
      await tester.pumpWidget(app(items: doneBar(onPressed: () {}), child: dependent));
      final int first = _Dependent.builds;
      await tester.pumpWidget(
        app(
          items: doneBar(onPressed: () {}),
          itemColor: const Color(0xFF123456),
          child: dependent,
        ),
      );
      expect(_Dependent.builds, greaterThan(first));
    });

    testWidgets('a longer list is a change', (WidgetTester tester) async {
      await tester.pumpWidget(app(items: doneBar(onPressed: () {}), child: dependent));
      final int first = _Dependent.builds;
      await tester.pumpWidget(
        app(
          items: <CupertinoToolbarItem>[
            ...doneBar(onPressed: () {}),
            const CupertinoToolbarItem.fixedSpace(8.0),
          ],
          child: dependent,
        ),
      );
      expect(_Dependent.builds, greaterThan(first));
    });

    testWidgets('a swapped callback is not a change, and the new one still runs', (
      WidgetTester tester,
    ) async {
      // The deliberate hole in the comparison, and the reason it is safe:
      // `pressed` reads `widget.items` at the moment of the press, so the bar
      // UIKit already built keeps working and the newest callback is the one
      // that runs. Comparing closures would make every inline callback a
      // change, which is the common case.
      int firstCount = 0;
      int secondCount = 0;
      late CupertinoKeyboardAccessoryHandle handle;
      Widget withCallback(VoidCallback callback) {
        return app(
          items: doneBar(onPressed: callback),
          child: Builder(
            builder: (BuildContext context) {
              handle = CupertinoKeyboardAccessory.maybeOf(context)!;
              return dependent;
            },
          ),
        );
      }

      await tester.pumpWidget(withCallback(() => firstCount += 1));
      final int builds = _Dependent.builds;
      await tester.pumpWidget(withCallback(() => secondCount += 1));
      expect(_Dependent.builds, builds, reason: 'the bar UIKit built is still the right bar');
      handle.pressed(1);
      expect(firstCount, 0);
      expect(secondCount, 1);
    });
  });
}

/// The one instance of [_Dependent] these tests use.
///
/// A single top-level constant, not `const _Dependent()` written at each call
/// site: `--track-widget-creation` is on under `flutter test` and makes each
/// constructor call's location part of the constant, so two syntactically
/// identical `const _Dependent()`s are different instances. Different
/// instances make `Element.updateChild` rebuild the child whatever the
/// inherited widget said, which measures nothing. Measured in tranche 9; see
/// the note in `describers_test.dart`.
// ignore: library_private_types_in_public_api
const _Dependent dependent = _Dependent();

/// A sentinel distinguishable from null, so a `maybeOf` that was never called
/// cannot pass a test that asserts it returned null.
final CupertinoKeyboardAccessoryHandle? _sentinel = null;

/// Counts how often something depending on the accessory scope is rebuilt.
///
/// Const, and so not rebuilt for being a new widget: a `Builder` child is a
/// different widget on every pump and would rebuild whatever the scope said,
/// which measures nothing.
class _Dependent extends StatelessWidget {
  const _Dependent();

  static int builds = 0;

  @override
  Widget build(BuildContext context) {
    CupertinoKeyboardAccessory.maybeOf(context);
    builds += 1;
    return const SizedBox.shrink();
  }
}
