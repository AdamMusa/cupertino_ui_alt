// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Tranche 6: the multiline routing, and CupertinoCalendarView.
//
// Two things here are worth more than the rest.
//
// The first is the day-number codec. A calendar selects a *day*, not an
// instant, so the wire carries days since the epoch and not a timestamp --
// otherwise two devices in different zones disagree about which square is
// lit. The obvious implementation of that conversion, `difference(epoch)
// .inDays`, is **wrong for every date inside daylight saving**, because the
// difference is then an hour short of a whole number of days and integer
// division truncates it down. These tests pin the arithmetic that avoids it.
//
// The second is `fallbackReason`'s new routing argument. `maxLines != 1` used
// to mean "stay on the Flutter path"; it now means "use the text view
// instead", and the only place that distinction is observable from Dart is
// this function -- under `flutter test` the native backend is off, so both
// paths render upstream's EditableText and look identical.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_calendar_view.dart';
import 'package:cupertino_ui_alt/src/native/generated/cupertino_native.g.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_text_field.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// [NativeCupertinoTextField.fallbackReason] with everything a plain field
/// leaves alone, so each test names only what it is about.
String? reasonFor({
  required bool multiline,
  bool searchStyle = false,
  int? maxLines = 1,
  int? minLines,
  bool expands = false,
  Object? inputFormatters,
}) {
  return NativeCupertinoTextField.fallbackReason(
    multiline: multiline,
    searchStyle: searchStyle,
    inputFormatters: inputFormatters,
    maxLines: maxLines,
    minLines: minLines,
    expands: expands,
    prefix: null,
    suffix: null,
    strutStyle: null,
    selectionControls: null,
    contextMenuBuilder: null,
    spellCheckConfiguration: null,
    magnifierConfiguration: null,
    contentInsertionConfiguration: null,
    undoController: null,
    scrollController: null,
    restorationId: null,
    showCursor: null,
    cursorWidth: 2.0,
    cursorHeight: null,
    enableInteractiveSelection: true,
    obscuringCharacter: null,
    textAlignVertical: null,
    decoration: null,
    defaultContextMenu: true,
  );
}

void main() {
  group('the day-number codec', () {
    test('a day is the same number in any zone', () {
      // The three dates the naive implementation gets wrong on this machine,
      // which runs in EST: all three are inside daylight saving, where
      // `difference(DateTime(1970)).inDays` is one short.
      expect(CupertinoCalendarDayCodec.days(DateTime(2026, 3, 15)), 20527);
      expect(CupertinoCalendarDayCodec.days(DateTime(2026, 7, 4)), 20638);
      expect(CupertinoCalendarDayCodec.days(DateTime(1970, 7, 1)), 181);

      // And the ones it happens to get right, so the test is pinning the
      // whole function rather than only its failures.
      expect(CupertinoCalendarDayCodec.days(DateTime(1970, 1, 1)), 0);
      expect(CupertinoCalendarDayCodec.days(DateTime(2026, 1, 1)), 20454);
    });

    test('the naive conversion really is wrong, so this is not a ritual', () {
      // Guarding the guard. If Dart or the host zone ever changed such that
      // `difference` agreed, these tests would still pass while testing
      // nothing, and the comment above them would be a lie.
      final int naive = DateTime(2026, 7, 4).difference(DateTime(1970)).inDays;
      expect(naive, isNot(20638));
      expect(naive, 20637);
    });

    test('the time of day is dropped, and UTC is not converted', () {
      // A calendar square is a civil date. Late-evening local time must not
      // become tomorrow, and an early-morning UTC time must not become
      // yesterday: both are the day their own object says they are.
      expect(CupertinoCalendarDayCodec.days(DateTime(2026, 3, 15, 23, 30)), 20527);
      expect(CupertinoCalendarDayCodec.days(DateTime(2026, 3, 15, 0, 1)), 20527);
      expect(CupertinoCalendarDayCodec.days(DateTime.utc(2026, 3, 15, 23, 30)), 20527);
      expect(CupertinoCalendarDayCodec.days(DateTime.utc(2026, 3, 15, 0, 1)), 20527);
    });

    test('a day number comes back as local midnight', () {
      final DateTime back = CupertinoCalendarDayCodec.date(20527);
      expect(back, DateTime(2026, 3, 15));
      expect(back.isUtc, isFalse);
      expect(back.hour, 0);
      expect(back.minute, 0);
    });

    test('a day survives the round trip, across a daylight-saving boundary', () {
      // March 8 2026 is the US spring-forward. Walking a week over it catches
      // an off-by-one that only shows on one side of the change.
      for (int day = 5; day <= 12; day += 1) {
        final DateTime date = DateTime(2026, 3, day);
        expect(
          CupertinoCalendarDayCodec.date(CupertinoCalendarDayCodec.days(date)),
          date,
          reason: 'March $day did not survive the round trip',
        );
      }
    });

    test('null crosses as null rather than as a day', () {
      expect(CupertinoCalendarDayCodec.encode(null), isNull);
      expect(CupertinoCalendarDayCodec.decode(null), isNull);
      // A wire value that arrived with no day in it is also no selection,
      // rather than the epoch.
      expect(CupertinoCalendarDayCodec.decode(NativeCalendarDate()), isNull);
    });

    test('the wire carries the day number, not a timestamp', () {
      expect(
        CupertinoCalendarDayCodec.encode(DateTime(2026, 3, 15, 13, 45))?.daysSinceEpoch,
        20527,
      );
    });
  });

  group('multiline routing', () {
    test('maxLines is no longer a reason once it routes to the text view', () {
      // The change this tranche is: the same configuration, read two ways.
      expect(reasonFor(multiline: false, maxLines: 5), contains('single-line'));
      expect(reasonFor(multiline: true, maxLines: 5), isNull);
      expect(reasonFor(multiline: true, maxLines: null), isNull);
    });

    test('minLines and expands go with it', () {
      expect(reasonFor(multiline: false, maxLines: null, minLines: 2), isNotNull);
      expect(reasonFor(multiline: true, maxLines: null, minLines: 2), isNull);
      expect(reasonFor(multiline: false, maxLines: null, expands: true), isNotNull);
      expect(reasonFor(multiline: true, maxLines: null, expands: true), isNull);
    });

    test('a single-line field is unaffected by the new argument', () {
      expect(reasonFor(multiline: false), isNull);
    });

    test('a search field cannot be multi-line', () {
      // UISearchTextField and NSSearchField are both text fields, so there is
      // no multi-line control for a search field to route to and it has to
      // keep upstream's own.
      expect(
        reasonFor(multiline: true, searchStyle: true, maxLines: 5),
        contains('search field'),
      );
      expect(reasonFor(multiline: false, searchStyle: true), isNull);
    });

    test('every other reason still applies to a text view', () {
      // Routing to a different control does not make a Dart formatter
      // runnable inside a synchronous UIKit callback.
      expect(
        reasonFor(
          multiline: true,
          maxLines: 5,
          inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
        ),
        contains('inputFormatters'),
      );
    });
  });

  group('CupertinoCalendarView', () {
    testWidgets('paints a month of days where there is no native calendar', (
      WidgetTester tester,
    ) async {
      // Unlike the framework views of the last tranche, this one has a real
      // composed form: a grid of day numbers is a drawing. Under `flutter
      // test` the native backend is off, so this is what renders.
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: CupertinoCalendarView(selected: DateTime(2026, 4, 15)),
          ),
        ),
      );

      expect(find.text('15'), findsOneWidget);
      expect(find.text('1'), findsWidgets);
      // April 2026 has 30 days and starts on a Wednesday, so the grid shows
      // the tail of March before it.
      expect(find.text('30'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('fits a box smaller than its natural size without overflowing', (
      WidgetTester tester,
    ) async {
      for (final Size size in <Size>[
        const Size(120, 400),
        const Size(400, 120),
        const Size(100, 100),
      ]) {
        await tester.pumpWidget(
          CupertinoApp(
            home: Center(
              child: SizedBox(
                width: size.width,
                height: size.height,
                child: CupertinoCalendarView(selected: DateTime(2026, 4, 15)),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: 'overflowed at $size');
      }
    });

    testWidgets('a null onSelected is a calendar that shows rather than asks', (
      WidgetTester tester,
    ) async {
      // There is no `selectable` on the wire, and AppKit cannot express one.
      // So a calendar with nowhere to report a tap does not take one — the
      // alternative is a native view holding a day Dart never heard about,
      // with nothing to push them back together.
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: CupertinoCalendarView(selected: DateTime(2026, 4, 15)),
          ),
        ),
      );

      await tester.tap(find.text('20'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      // Still on the day it was given.
      expect(find.text('15'), findsOneWidget);
    });

    testWidgets('reports the day the user picked', (WidgetTester tester) async {
      DateTime? picked;
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: CupertinoCalendarView(
              selected: DateTime(2026, 4, 15),
              onSelected: (DateTime? value) => picked = value,
            ),
          ),
        ),
      );

      await tester.tap(find.text('20'));
      await tester.pump();
      expect(picked, DateTime(2026, 4, 20));
    });

    testWidgets('a day outside minimum and maximum cannot be picked', (
      WidgetTester tester,
    ) async {
      DateTime? picked;
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: CupertinoCalendarView(
              selected: DateTime(2026, 4, 15),
              minimum: DateTime(2026, 4, 10),
              maximum: DateTime(2026, 4, 20),
              onSelected: (DateTime? value) => picked = value,
            ),
          ),
        ),
      );

      await tester.tap(find.text('25'));
      await tester.pump();
      expect(picked, isNull);

      await tester.tap(find.text('12'));
      await tester.pump();
      expect(picked, DateTime(2026, 4, 12));
    });
  });
}
