// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// The four AppKit classes this package adds that `cupertino_ui` has no widget
// for, and that UIKit has no counterpart to: NSComboBox, NSTokenField,
// NSPathControl and NSLevelIndicator.
//
// What these exercise is the composed implementation, and here that is not
// merely the `flutter test` path — it is what every machine but a Mac shows,
// always, because the system class does not exist anywhere else. So these are
// not fallback tests in the usual sense: they are the iOS, Android, web and
// Linux behaviour of four public widgets, and the only automated cover any of
// them has.
//
// The real controls' own behaviour is checked by running the example on a Mac.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) {
  return CupertinoApp(home: Center(child: child));
}

void main() {
  group('CupertinoComboBox', () {
    testWidgets('typing reports the text and leaves the list alone', (
      WidgetTester tester,
    ) async {
      final List<String> changes = <String>[];
      final List<int> picks = <int>[];
      await tester.pumpWidget(
        _app(
          CupertinoComboBox(
            items: const <String>['Courier', 'Helvetica'],
            onChanged: changes.add,
            onSelected: picks.add,
          ),
        ),
      );

      await tester.enterText(find.byType(CupertinoTextField), 'Geneva');
      await tester.pump();
      // A combo box is a field that is *also* a list, and these are different
      // acts: typing a value the list has never held must not look like
      // choosing a row.
      expect(changes, <String>['Geneva']);
      expect(picks, isEmpty);
    });

    testWidgets('a value may be typed that the list does not hold', (
      WidgetTester tester,
    ) async {
      final TextEditingController controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          CupertinoComboBox(
            controller: controller,
            items: const <String>['Courier', 'Helvetica'],
          ),
        ),
      );

      await tester.enterText(find.byType(CupertinoTextField), 'Geneva');
      await tester.pump();
      // The whole point of the control over a pop-up button. Pinned because a
      // composed box that quietly rejected an unlisted value would be a
      // different control wearing this one's name.
      expect(controller.text, 'Geneva');
    });

    testWidgets('a field with no selection is not an error', (
      WidgetTester tester,
    ) async {
      // -1 is `indexOfSelectedItem`'s own value for nothing chosen, and it is
      // what a typed value leaves behind, so it has to lay out.
      await tester.pumpWidget(
        _app(
          const CupertinoComboBox(
            items: <String>['Courier', 'Helvetica'],
            selectedIndex: -1,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(CupertinoComboBox)).height, greaterThan(0.0));
    });
  });

  group('CupertinoTokenField', () {
    testWidgets('a delimiter commits a token', (WidgetTester tester) async {
      List<String> tokens = <String>[];
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return CupertinoTokenField(
                tokens: tokens,
                onChanged: (List<String> next) => setState(() => tokens = next),
              );
            },
          ),
        ),
      );

      await tester.enterText(find.byType(CupertinoTextField), 'ada@example.com,');
      await tester.pumpAndSettle();
      expect(tokens, <String>['ada@example.com']);
    });

    testWidgets('an empty tokenizing set commits nothing as you type', (
      WidgetTester tester,
    ) async {
      // Empty is a real set, not the absent one: `NSTokenField` tokenizes on
      // the characters it is given, and given none it waits for Return. Both
      // paths have to agree, because a caller who asked for that asked for it
      // on every platform.
      List<String> tokens = <String>[];
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return CupertinoTokenField(
                tokens: tokens,
                tokenizingCharacters: '',
                onChanged: (List<String> next) => setState(() => tokens = next),
              );
            },
          ),
        ),
      );

      await tester.enterText(find.byType(CupertinoTextField), 'ada@example.com,');
      await tester.pumpAndSettle();
      expect(tokens, isEmpty);
    });

    testWidgets('the tokens it was given are drawn', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          CupertinoTokenField(
            tokens: const <String>['ada@example.com', 'grace@example.com'],
            onChanged: (List<String> _) {},
          ),
        ),
      );
      expect(find.text('ada@example.com'), findsOneWidget);
      expect(find.text('grace@example.com'), findsOneWidget);
    });
  });

  group('CupertinoPathControl', () {
    testWidgets('the components are drawn and report their own path', (
      WidgetTester tester,
    ) async {
      final List<String> clicked = <String>[];
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 600,
            child: CupertinoPathControl(
              path: '/System/Library/CoreServices',
              onClicked: (int index, String path) => clicked.add(path),
            ),
          ),
        ),
      );

      expect(find.text('Library'), findsOneWidget);
      await tester.tap(find.text('Library'));
      await tester.pump();
      // Each component stands for the path from the root down to itself, which
      // is what `NSPathControlItem.url` carries — not the component's own name.
      expect(clicked, <String>['/System/Library']);
    });

    testWidgets('no path shows the placeholder', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 600,
            child: CupertinoPathControl(placeholder: 'No folder chosen'),
          ),
        ),
      );
      expect(find.text('No folder chosen'), findsOneWidget);
    });

    testWidgets('a path that does not exist is still drawn', (
      WidgetTester tester,
    ) async {
      // AppKit asks the file system only for icons, so it draws a path that is
      // not there. The composed row must not be stricter than the control it
      // stands in for.
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 600,
            child: CupertinoPathControl(path: '/nowhere/at/all'),
          ),
        ),
      );
      expect(find.text('nowhere'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('CupertinoLevelIndicator', () {
    testWidgets('every style lays out', (WidgetTester tester) async {
      for (final CupertinoLevelIndicatorStyle style
          in CupertinoLevelIndicatorStyle.values) {
        await tester.pumpWidget(
          _app(SizedBox(width: 200, child: CupertinoLevelIndicator(style: style, value: 3))),
        );
        await tester.pump();
        expect(
          tester.getSize(find.byType(CupertinoLevelIndicator)).height,
          greaterThan(0.0),
          reason: '$style drew nothing',
        );
        expect(tester.takeException(), isNull, reason: '$style threw');
      }
    });

    testWidgets('a null onChanged is not draggable', (WidgetTester tester) async {
      // `NSLevelIndicator.isEditable` is false by default — an indicator shows
      // rather than asks — and this widget spells that as a null callback.
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 200,
            child: CupertinoLevelIndicator(
              style: CupertinoLevelIndicatorStyle.continuousCapacity,
              value: 50,
            ),
          ),
        ),
      );
      await tester.drag(find.byType(CupertinoLevelIndicator), const Offset(60, 0));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('an editable indicator reports a drag', (WidgetTester tester) async {
      final List<double> values = <double>[];
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 200,
            child: CupertinoLevelIndicator(
              style: CupertinoLevelIndicatorStyle.continuousCapacity,
              value: 50,
              onChanged: values.add,
            ),
          ),
        ),
      );

      await tester.drag(find.byType(CupertinoLevelIndicator), const Offset(40, 0));
      await tester.pumpAndSettle();
      expect(values, isNotEmpty);
    });

    testWidgets('the scale is the control, not the value', (
      WidgetTester tester,
    ) async {
      // `minValue` and `maxValue` are 0 and 5 on the real class, not 0 and 1,
      // and a rating out of five is the scale saying so rather than the value
      // being normalised by the caller. Five is also the default here, so this
      // widget says `max: 5` only to pin what the default is.
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 200,
            child: CupertinoLevelIndicator(
              style: CupertinoLevelIndicatorStyle.rating,
              value: 3,
              max: 5,
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
