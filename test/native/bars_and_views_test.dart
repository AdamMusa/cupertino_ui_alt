// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// The four iOS classes this package adds that `cupertino_ui` has no widget
// for: UIToolbar, UISearchBar, UIPasteControl and UIContentUnavailableView.
//
// Under `flutter test` the native backend is off — platform views do not
// composite in the widget tester — so what these exercise is the composed
// implementation each widget falls back to. That is the path every non-Apple
// platform gets, the path iOS 15 gets for the two version-gated controls, and
// the one a caller sees when they turn the backend off, so it has to work
// rather than merely exist.
//
// The system control's own behaviour cannot be reached from here; it is
// checked by running the example app.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) {
  return CupertinoApp(home: Center(child: child));
}

void main() {
  group('CupertinoToolbar', () {
    testWidgets('a tap reports the item that was pressed', (WidgetTester tester) async {
      final List<String> pressed = <String>[];
      await tester.pumpWidget(
        _app(
          CupertinoToolbar(
            items: <CupertinoToolbarItem>[
              CupertinoToolbarItem(label: 'Share', onPressed: () => pressed.add('Share')),
              const CupertinoToolbarItem.flexibleSpace(),
              CupertinoToolbarItem(label: 'Done', onPressed: () => pressed.add('Done')),
            ],
          ),
        ),
      );

      await tester.tap(find.text('Done'));
      await tester.pump();
      expect(pressed, <String>['Done']);
    });

    testWidgets('a null onPressed disables the item', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          const CupertinoToolbar(
            items: <CupertinoToolbarItem>[CupertinoToolbarItem(label: 'Share')],
          ),
        ),
      );
      await tester.tap(find.text('Share'), warnIfMissed: false);
      await tester.pump();
      // Nothing to catch but the absence of a crash; the point is that a
      // disabled item is still laid out and still occupies its slot, so a bar
      // does not reflow when an action becomes unavailable.
      expect(tester.getSize(find.byType(CupertinoToolbar)).height, greaterThan(0.0));
    });

    testWidgets('the bar is the same height however it is filled', (
      WidgetTester tester,
    ) async {
      // The composed bar is also what measures the UIToolbar, so its height
      // must not depend on the items: a bar that grew with a long label would
      // move the native control too.
      await tester.pumpWidget(
        _app(
          CupertinoToolbar(
            items: <CupertinoToolbarItem>[
              CupertinoToolbarItem(label: 'A', onPressed: () {}),
            ],
          ),
        ),
      );
      final double plain = tester.getSize(find.byType(CupertinoToolbar)).height;

      await tester.pumpWidget(
        _app(
          CupertinoToolbar(
            items: <CupertinoToolbarItem>[
              CupertinoToolbarItem(
                icon: CupertinoIcons.share,
                label: 'A rather long label',
                onPressed: () {},
              ),
              const CupertinoToolbarItem.fixedSpace(40),
              CupertinoToolbarItem(icon: CupertinoIcons.trash, onPressed: () {}),
            ],
          ),
        ),
      );
      expect(tester.getSize(find.byType(CupertinoToolbar)).height, plain);
    });
  });

  group('CupertinoSearchBar', () {
    testWidgets('typing reports the text', (WidgetTester tester) async {
      final List<String> changes = <String>[];
      await tester.pumpWidget(_app(CupertinoSearchBar(onChanged: changes.add)));

      await tester.enterText(find.byType(CupertinoSearchTextField), 'ravel');
      await tester.pump();
      expect(changes, <String>['ravel']);
    });

    testWidgets('cancel clears the field and reports once', (WidgetTester tester) async {
      final TextEditingController controller = TextEditingController(text: 'ravel');
      addTearDown(controller.dispose);
      int cancelled = 0;
      await tester.pumpWidget(
        _app(
          CupertinoSearchBar(
            controller: controller,
            showsCancelButton: true,
            onCancel: () => cancelled++,
          ),
        ),
      );

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      // Both paths clear the field themselves, because a bare UISearchBar does
      // not — see SearchBarEvents.onCancel. If only one of them did, a
      // cancelled query would survive on one platform and not the other.
      expect(controller.text, isEmpty);
      expect(cancelled, 1);
    });

    testWidgets('one scope title draws no scope bar', (WidgetTester tester) async {
      // UISearchBar shows no scope bar for fewer than two titles whatever
      // showsScopeBar says, and the composed bar has to agree or the two paths
      // are different heights.
      await tester.pumpWidget(
        _app(
          const CupertinoSearchBar(
            showsScopeBar: true,
            scopeTitles: <String>['All'],
          ),
        ),
      );
      final double one = tester.getSize(find.byType(CupertinoSearchBar)).height;

      await tester.pumpWidget(
        _app(
          const CupertinoSearchBar(
            showsScopeBar: true,
            scopeTitles: <String>['All', 'Titles'],
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(CupertinoSearchBar)).height,
        greaterThan(one),
        reason: 'two titles is where the scope bar appears',
      );
    });

    testWidgets('a scope bar is taller than the bar that has none', (
      WidgetTester tester,
    ) async {
      // The composed bar fixes the platform view's box, and `UISearchBar` is
      // the one control here that does not survive a box shorter than it asks
      // for: it lays the scope bar out below its own full height either way,
      // so a short box clips the scope container and leaves the segmented
      // control inside it invisible. The native side measures itself and
      // raises the floor -- see SearchBarEvents.onMeasured -- but that only
      // ever adds height, so the composed bar still has to grow for a scope
      // bar on its own. Pinned here because a composed bar that did not would
      // make the two paths different shapes on every machine.
      await tester.pumpWidget(_app(const CupertinoSearchBar()));
      final double plain = tester.getSize(find.byType(CupertinoSearchBar)).height;

      await tester.pumpWidget(
        _app(
          const CupertinoSearchBar(
            showsScopeBar: true,
            scopeTitles: <String>['All', 'Titles'],
          ),
        ),
      );
      expect(tester.getSize(find.byType(CupertinoSearchBar)).height, greaterThan(plain));
    });

    testWidgets('choosing a scope reports its index', (WidgetTester tester) async {
      final List<int> scopes = <int>[];
      await tester.pumpWidget(
        _app(
          CupertinoSearchBar(
            showsScopeBar: true,
            scopeTitles: const <String>['All', 'Titles'],
            onScopeChanged: scopes.add,
          ),
        ),
      );
      await tester.tap(find.text('Titles'));
      await tester.pumpAndSettle();
      expect(scopes, <int>[1]);
    });
  });

  group('CupertinoPasteButton', () {
    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (MethodCall call) async {
            if (call.method == 'Clipboard.getData') {
              return <String, dynamic>{'text': 'pasted'};
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    testWidgets('the fallback reads the clipboard and reports it', (
      WidgetTester tester,
    ) async {
      final List<List<String>> pastes = <List<String>>[];
      await tester.pumpWidget(_app(CupertinoPasteButton(onPasted: pastes.add)));

      await tester.tap(find.byType(CupertinoPasteButton));
      await tester.pumpAndSettle();
      expect(pastes, <List<String>>[
        <String>['pasted'],
      ]);
    });

    testWidgets('a disabled button reads nothing', (WidgetTester tester) async {
      final List<List<String>> pastes = <List<String>>[];
      await tester.pumpWidget(
        _app(CupertinoPasteButton(enabled: false, onPasted: pastes.add)),
      );
      await tester.tap(find.byType(CupertinoPasteButton), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(pastes, isEmpty);
    });

    testWidgets('iconOnly drops the label and keeps the box', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CupertinoPasteButton(
            displayMode: CupertinoPasteButtonDisplayMode.iconOnly,
            onPasted: (List<String> _) {},
          ),
        ),
      );
      expect(find.byType(Text), findsNothing);
      expect(tester.getSize(find.byType(CupertinoPasteButton)), isNot(Size.zero));
    });
  });

  group('CupertinoContentUnavailableView', () {
    testWidgets('shows the text it was given and reports its action', (
      WidgetTester tester,
    ) async {
      int actions = 0;
      await tester.pumpWidget(
        _app(
          SizedBox(
            height: 300,
            child: CupertinoContentUnavailableView(
              icon: CupertinoIcons.tray,
              text: 'No Drafts',
              secondaryText: 'Drafts you save appear here.',
              actionLabel: 'New Draft',
              onAction: () => actions++,
            ),
          ),
        ),
      );

      expect(find.text('No Drafts'), findsOneWidget);
      expect(find.text('Drafts you save appear here.'), findsOneWidget);

      await tester.tap(find.text('New Draft'));
      await tester.pump();
      expect(actions, 1);
    });

    testWidgets('loading shows a spinner rather than a symbol', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const SizedBox(
            height: 300,
            child: CupertinoContentUnavailableView.loading(text: 'Loading'),
          ),
        ),
      );
      // `.loading()` takes no icon at all, which is UIKit's own shape: its
      // configuration carries a spinner where the others carry an image.
      expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
      expect(find.text('Loading'), findsOneWidget);
    });

    testWidgets('no action label means no button', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          const SizedBox(
            height: 300,
            child: CupertinoContentUnavailableView(text: 'Nothing here'),
          ),
        ),
      );
      expect(find.byType(CupertinoButton), findsNothing);
    });

    testWidgets('search with no text of its own carries none', (
      WidgetTester tester,
    ) async {
      // The wording `.search()` shows natively lives inside UIKit and Flutter
      // cannot read it, so the composed form has nothing to draw unless the
      // caller passes text. Pinned here because the alternative — this package
      // shipping its own "No Results" and a translation table for it — is the
      // thing the widget's doc promises not to do.
      await tester.pumpWidget(
        _app(
          const SizedBox(height: 300, child: CupertinoContentUnavailableView.search()),
        ),
      );
      expect(find.byType(Text), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
