// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Tranche 8: the describers — every function in the native layer that turns a
// widget tree into a native description, or refuses to.
//
// A system control holds a string and maybe an image. A Flutter widget holds
// an arbitrary tree. Each describer is the seam between the two, and it has
// two halves that both need pinning:
//
//  * the accept set, where a wrong description is how a control silently
//    loses a property — a segment that drops its icon, a cancel button that
//    stops being the cancel button, a tab whose selected icon is the wrong
//    one;
//  * the refuse set, where returning null is the only thing that keeps the
//    Flutter path, so the control goes on looking exactly as it does in
//    `package:cupertino_ui`.
//
// None of this is reachable from upstream's forked suite: under `flutter
// test` the backend is off, so every one of those tests renders the composed
// fallback and never calls these functions. They are pure and static, which
// is why they can be called directly here.
//
// Three tests are worth more than the rest, because they prove the refusals
// are *decisions* rather than inabilities, and so that the rest of the suite
// cannot quietly become a tautology if a Flutter default changes underneath
// it:
//
//  * 'a Text.rich is refused even though its words are right there';
//  * 'a looping delegate is refused even though its rows can be listed';
//  * 'the usual way to write the icon-and-label row is the refused way'.
//
// Three tests pinned accept-set holes this file found, and tranche 9 closed
// all three; each now asserts the refusal and says what it used to assert.
// 'a destructive cancel button refuses the whole sheet' (#65) was the one
// place a describer dropped a property instead of refusing the control: the
// caller asked for two of UIAlertAction's three styles at once and the red
// was lost. 'a box outside the icon and the label is an inset, and refuses
// the row' (#67) was a leading SizedBox arriving as the icon-to-title gap.
// 'an empty wheel is refused rather than described as no rows' (#68) was the
// one reachable empty child list.
//
// The last group, 'where the describers disagree', is not a test of any one
// function. It pins the differences *between* the backends — which wrappers
// each reads through, and what each does with an empty child list — because
// that is where this layer is likeliest to drift. After #68 the empty-list
// split is by reachability: the two describers a caller can reach refuse, and
// the two whose widgets assert a non-empty list keep their empty answers and
// say in the test why they are unreachable.
//
// After #66 the wrapper half of that group is mostly agreement rather than
// disagreement: all five label describers read through the same four wrappers
// and refuse the same three, so what is left to pin is the two places a
// describer is narrower on purpose — the tab bar, which reads through nothing
// because its icon size comes from the theme, and the inside of a button row,
// where a wrapper is geometry rather than decoration. Both now say so where
// they do it, which is what #66 asked of a narrower set.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_alert_dialog.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_button.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_menu_anchor.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_picker.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_segmented_control.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_tab_bar.dart';
import 'package:cupertino_ui_alt/src/native/native_alert.dart';
import 'package:flutter_test/flutter_test.dart';

/// `CupertinoIcons.home`'s SF Symbol. Spelled out rather than looked up, so a
/// test that expects it is checking the translation and not restating it.
const String kHouse = 'house';

/// `CupertinoIcons.share`'s SF Symbol, which is nothing like its Flutter name.
const String kShare = 'square.and.arrow.up';

/// A widget no describer has any business accepting.
const Widget kNotNative = Placeholder();

/// A plain const class, used as the control in the one test that turns on
/// object identity: const instances of this canonicalise in every build mode,
/// where two `const Icon(...)` expressions do not under
/// `--track-widget-creation`. It is there so that test is about the widget
/// transformer rather than about `const`.
class _Canonical {
  const _Canonical(this.value);

  final int value;
}

/// The titles of [alert]'s buttons, in the order the system is given them.
List<String> titlesOf(CupertinoNativeAlert? alert) {
  return (alert?.actions ?? const <CupertinoNativeAlertAction>[])
      .map((CupertinoNativeAlertAction action) => action.title)
      .toList();
}

/// A dialog with one ordinary button, so a test about a title or a message
/// names only the part it is about.
CupertinoAlertDialog dialogWith({Widget? title, Widget? content}) {
  return CupertinoAlertDialog(
    title: title,
    content: content,
    actions: <Widget>[CupertinoDialogAction(onPressed: () {}, child: const Text('OK'))],
  );
}

/// One menu row with [child] as its label and nothing else set.
CupertinoMenuItem menuItem(Widget child) {
  return CupertinoMenuItem(onPressed: () {}, child: child);
}

/// The one row [children] describe to, or null if the menu was refused.
CupertinoNativeMenuItem? oneRow(List<Widget> children) {
  final List<CupertinoNativeMenuItem>? items = NativeMenuDescriber.describe(children);
  if (items == null) {
    return null;
  }
  expect(items, hasLength(1), reason: 'the helper is only for one-row menus');
  return items.single;
}

/// A delegate written here rather than by Flutter: its rows can be listed,
/// and the picker refuses it anyway.
class _ThreeRowDelegate extends ListWheelChildDelegate {
  @override
  Widget? build(BuildContext context, int index) {
    return index < 0 || index > 2 ? null : Text('row $index');
  }

  @override
  int? get estimatedChildCount => 3;

  @override
  bool shouldRebuild(ListWheelChildDelegate oldDelegate) => false;
}

void main() {
  // A segment is the thinnest describer in the package — a title or a symbol,
  // nothing else — so it is also the clearest place to pin the two string
  // conversions every other describer is built on.
  group('a segment, which is a title or a symbol and nothing else', () {
    test('a Text is a title and an icon is a symbol', () {
      expect(
        NativeSegment.describe(const Text('Day'), enabled: true),
        const NativeSegment(title: 'Day', enabled: true),
      );
      expect(
        NativeSegment.describe(const Icon(CupertinoIcons.home), enabled: true),
        const NativeSegment(symbol: kHouse, enabled: true),
      );
      expect(
        NativeSegment.describe(const CupertinoIcon(CupertinoIcons.share), enabled: true),
        const NativeSegment(symbol: kShare, enabled: true),
      );
    });

    test('a symbol named directly goes down untranslated', () {
      // CupertinoIcon.symbol exists for the symbols the 2019 icon font never
      // had, so the name is not looked up in the table at all — a name this
      // package has never heard of still describes, and the system resolves
      // it or draws the fallback.
      expect(
        NativeSegment.describe(const CupertinoIcon.symbol('fish.fill'), enabled: true),
        const NativeSegment(symbol: 'fish.fill', enabled: true),
      );
    });

    test('a Text.rich is refused even though its words are right there', () {
      // The most important refusal in the package, and the one most likely to
      // be "fixed" by someone flattening the spans. Flattening would lose the
      // per-span styling the caller asked for, so the whole control keeps the
      // painter instead.
      const Text rich = Text.rich(TextSpan(text: 'Day'));
      expect(NativeSegment.describe(rich, enabled: true), isNull);

      // Not a ritual: the plain string really is reachable from the span, so
      // the null above is a decision and not an inability. If Text.rich ever
      // stopped carrying the text, this test would fail and say so.
      expect(rich.textSpan!.toPlainText(), 'Day');
    });

    test('an icon with no SF Symbol is refused, and the code point alone is not enough', () {
      // 15 of the 1234 CupertinoIcons glyphs have no symbol that draws the
      // same thing; bluetooth is a logo Apple never drew as one.
      expect(NativeSegment.describe(const Icon(CupertinoIcons.bluetooth), enabled: true), isNull);

      // And the lookup is by code point *within the cupertino_icons font*. The
      // same code point from another font is another glyph entirely, so it
      // must not resolve to house — which is what makes the two refusals below
      // meaningful rather than accidental.
      expect(
        NativeSegment.describe(const Icon(IconData(0xf447)), enabled: true),
        isNull,
        reason: 'a code point with no font is not a CupertinoIcons glyph',
      );
      expect(
        NativeSegment.describe(
          const Icon(IconData(0xf447, fontFamily: 'SomeAppsOwnFont')),
          enabled: true,
        ),
        isNull,
      );
      expect(
        NativeSegment.describe(const Icon(CupertinoIcons.home), enabled: true),
        const NativeSegment(symbol: kHouse, enabled: true),
        reason: '0xf447 in the right font is house, so it is the font that was refused',
      );
    });

    test('a segment cannot hold an icon beside a label', () {
      // A UISegmentedControl segment holds a string or an image, never both —
      // which is why this describer has no Row case and the button's does.
      expect(
        NativeSegment.describe(
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[Icon(CupertinoIcons.home), Text('Home')],
          ),
          enabled: true,
        ),
        isNull,
      );
    });

    test('a segment is read out of a Padding or a Center', () {
      // #66, and the reverse of what this test used to assert: this describer
      // read through nothing, while the alert and the picker unwrapped the
      // one-child layout widgets a caller writes around a label. A system
      // segment centres and insets its own label, which is the alert's own
      // argument applied to a segment. See the last group.
      const NativeSegment day = NativeSegment(title: 'Day', enabled: true);
      expect(
        NativeSegment.describe(const Padding(padding: EdgeInsets.all(4), child: Text('Day')),
            enabled: true),
        day,
      );
      expect(NativeSegment.describe(const Center(child: Text('Day')), enabled: true), day);
      expect(NativeSegment.describe(const SizedBox(child: Text('Day')), enabled: true), day);
      // The icon half of a segment too, since a segment is a title *or* a
      // symbol and both go through the same set.
      expect(
        NativeSegment.describe(const Center(child: Icon(CupertinoIcons.home)), enabled: true),
        const NativeSegment(symbol: kHouse, enabled: true),
      );
      // Not a DefaultTextStyle: the control is sent a font read above its
      // children, so that style would be dropped rather than carried.
      expect(
        NativeSegment.describe(
          const DefaultTextStyle(style: TextStyle(), child: Text('Day')),
          enabled: true,
        ),
        isNull,
      );
    });

    test('an empty label is a label, and an absent one is not', () {
      // `Text('')` is a string the control can hold, so it describes — a
      // segment with no visible text is what the caller asked for. A widget
      // with no string at all is the refusal.
      expect(
        NativeSegment.describe(const Text(''), enabled: true),
        const NativeSegment(title: '', enabled: true),
      );
      expect(NativeSegment.describe(kNotNative, enabled: true), isNull);
      expect(NativeSegment.describe(const SizedBox(), enabled: true), isNull);
    });

    test('whether the segment is selectable is told to it, not read off it', () {
      // The widget that owns the segments knows which keys are disabled; the
      // child widget cannot say so itself, so `enabled` is a parameter.
      expect(NativeSegment.describe(const Text('Day'), enabled: false)!.enabled, isFalse);
      expect(NativeSegment.describe(const Text('Day'), enabled: true)!.enabled, isTrue);
    });
  });

  group('a whole segmented control', () {
    test('the segments come out in the map order, not in key order', () {
      // CupertinoSegmentedControl lays its children out in the order the map
      // was written, so the description has to carry that order and not sort
      // the keys — otherwise the indices the native control reports back name
      // the wrong segments.
      final List<NativeSegment>? segments = NativeCupertinoSegmentedControl.describeAll<int>(
        <int, Widget>{2: const Text('c'), 0: const Text('a'), 1: const Text('b')},
        <int>{},
      );
      expect(
        segments?.map((NativeSegment s) => s.title).toList(),
        <String>['c', 'a', 'b'],
      );
    });

    test('only the keys in disabledChildren are disabled', () {
      expect(
        NativeCupertinoSegmentedControl.describeAll<String>(
          <String, Widget>{'d': const Text('Day'), 'w': const Text('Week')},
          <String>{'w'},
        ),
        <NativeSegment>[
          const NativeSegment(title: 'Day', enabled: true),
          const NativeSegment(title: 'Week', enabled: false),
        ],
      );
    });

    test('a disabled key that is not a segment is ignored', () {
      expect(
        NativeCupertinoSegmentedControl.describeAll<int>(
          <int, Widget>{0: const Text('Day')},
          <int>{7},
        ),
        <NativeSegment>[const NativeSegment(title: 'Day', enabled: true)],
      );
    });

    test('one segment with no native form refuses all of them', () {
      // The whole control keeps upstream's render object. Describing the
      // readable segments and dropping the odd one out would be showing
      // something the caller did not write.
      expect(
        NativeCupertinoSegmentedControl.describeAll<int>(
          <int, Widget>{0: const Text('Day'), 1: const Row(children: <Widget>[Text('Week')])},
          <int>{},
        ),
        isNull,
      );
    });

    test('an empty map describes as no segments rather than refusing', () {
      // Surprising but harmless: CupertinoSegmentedControl asserts it has at
      // least two children, so a native control with no segments cannot be
      // reached through the widget. It is pinned because the menu describer
      // answers the same question the other way — see the last group.
      final List<NativeSegment>? segments = NativeCupertinoSegmentedControl.describeAll<int>(
        <int, Widget>{},
        <int>{},
      );
      expect(segments, isNotNull);
      expect(segments, isEmpty);
    });
  });

  group("a native button's label", () {
    test('a title, a symbol, or a symbol beside a title', () {
      expect(
        NativeCupertinoButton.describe(const Text('Save')),
        const NativeButtonLabel.title('Save'),
      );
      expect(
        NativeCupertinoButton.describe(const CupertinoIcon(CupertinoIcons.share)),
        const NativeButtonLabel.symbol(kShare),
      );
      expect(
        NativeCupertinoButton.describe(
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(CupertinoIcons.home),
              SizedBox(width: 8),
              Text('Home'),
            ],
          ),
        ),
        const NativeButtonLabel.symbolAndTitle(
          symbol: kHouse,
          title: 'Home',
          symbolLeading: true,
          spacing: 8,
        ),
      );
    });

    test('the title may lead the symbol', () {
      // UIButton can put its image on either side, so the reading order the
      // caller wrote is carried rather than normalised to icon-first.
      expect(
        NativeCupertinoButton.describe(
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[Text('Home'), SizedBox(width: 6), Icon(CupertinoIcons.home)],
          ),
        ),
        const NativeButtonLabel.symbolAndTitle(
          symbol: kHouse,
          title: 'Home',
          symbolLeading: false,
          spacing: 6,
        ),
      );
    });

    test('the usual way to write the icon-and-label row is the refused way', () {
      // The doc comment calls a Row of an icon and a label "the usual way to
      // write an icon button that also has a label", but only a row that hugs
      // its children has a native form: a row stretched to its constraints
      // puts the label somewhere a self-sizing UIButton would not.
      //
      // The catch is that MainAxisSize.max is Row's *default*, so the shortest
      // way to write that row is refused and the identical row with one extra
      // argument is accepted. That is a real cost — it is the difference
      // between a native button and a painted one for a shape the doc says is
      // usual — and it is pinned here rather than softened.
      const List<Widget> parts = <Widget>[
        Icon(CupertinoIcons.home),
        SizedBox(width: 8),
        Text('Home'),
      ];
      expect(NativeCupertinoButton.describe(const Row(children: parts)), isNull);
      expect(
        NativeCupertinoButton.describe(const Row(mainAxisSize: MainAxisSize.min, children: parts)),
        isNotNull,
      );

      // Not a ritual: the refusal above is about the default and not about the
      // children, so it only means anything while max is the default.
      expect(const Row(children: parts).mainAxisSize, MainAxisSize.max);
    });

    test('a row needs exactly one symbol and exactly one title', () {
      Widget row(List<Widget> children) {
        return Row(mainAxisSize: MainAxisSize.min, children: children);
      }

      expect(
        NativeCupertinoButton.describe(
          row(const <Widget>[Icon(CupertinoIcons.home), Text('a'), Text('b')]),
        ),
        isNull,
        reason: 'a second label has nowhere to go on a UIButton',
      );
      expect(
        NativeCupertinoButton.describe(
          row(const <Widget>[Icon(CupertinoIcons.home), Icon(CupertinoIcons.share), Text('a')]),
        ),
        isNull,
        reason: 'a UIButton has one image',
      );
      expect(
        NativeCupertinoButton.describe(row(const <Widget>[Text('Home')])),
        isNull,
        reason: 'a row of one label is a label, but this path only describes both',
      );
      expect(
        NativeCupertinoButton.describe(row(const <Widget>[Icon(CupertinoIcons.home)])),
        isNull,
      );
      expect(
        NativeCupertinoButton.describe(
          row(const <Widget>[Icon(CupertinoIcons.home), Text('Home')]),
        ),
        const NativeButtonLabel.symbolAndTitle(
          symbol: kHouse,
          title: 'Home',
          symbolLeading: true,
          spacing: 0,
        ),
        reason: 'no SizedBox means no gap, not no description',
      );
    });

    test('a gap is the only other thing a row may hold', () {
      Widget row(List<Widget> children) {
        return Row(mainAxisSize: MainAxisSize.min, children: children);
      }

      // Two boxes add up: the native control draws one gap from its own image
      // padding, so what matters is the total the row asked for.
      expect(
        NativeCupertinoButton.describe(
          row(const <Widget>[
            Icon(CupertinoIcons.home),
            SizedBox(width: 4),
            SizedBox(width: 4),
            Text('Home'),
          ]),
        )!.spacing,
        8,
      );
      // A box with a height and no width asks for no horizontal gap.
      expect(
        NativeCupertinoButton.describe(
          row(const <Widget>[
            Icon(CupertinoIcons.home),
            SizedBox(height: 8),
            Text('Home'),
          ]),
        )!.spacing,
        0,
      );
      // A box with a child is not a gap: it is a layout the system control
      // cannot reproduce, so the whole button keeps the painter.
      expect(
        NativeCupertinoButton.describe(
          row(const <Widget>[
            Icon(CupertinoIcons.home),
            SizedBox(width: 8, child: Text('Home')),
          ]),
        ),
        isNull,
      );
      expect(
        NativeCupertinoButton.describe(
          row(const <Widget>[
            Icon(CupertinoIcons.home),
            Expanded(child: SizedBox()),
            Text('Home'),
          ]),
        ),
        isNull,
        reason: 'an Expanded gap is a layout, not a gap',
      );
    });

    test('a box outside the icon and the label is an inset, and refuses the row', () {
      // #67, and the reverse of what this test used to assert. The describer
      // used to sum every childless SizedBox in the row wherever it sat, so a
      // 12-point leading inset arrived as the icon-to-title spacing: the
      // native button drew a gap the caller never wrote and no inset at all.
      // An inset is content the system control lays out itself and has nowhere
      // to put, so the row has no native form and the button keeps the painter.
      Widget row(List<Widget> children) {
        return Row(mainAxisSize: MainAxisSize.min, children: children);
      }

      expect(
        NativeCupertinoButton.describe(
          row(const <Widget>[SizedBox(width: 12), Icon(CupertinoIcons.home), Text('Home')]),
        ),
        isNull,
        reason: 'a leading inset',
      );
      expect(
        NativeCupertinoButton.describe(
          row(const <Widget>[Icon(CupertinoIcons.home), Text('Home'), SizedBox(width: 12)]),
        ),
        isNull,
        reason: 'a trailing inset',
      );
      // The case the issue calls out as the worst of the three: 4 before the
      // icon and 4 between the two used to add up into a single gap of 8, so
      // both numbers were wrong at once.
      expect(
        NativeCupertinoButton.describe(
          row(const <Widget>[
            SizedBox(width: 4),
            Icon(CupertinoIcons.home),
            SizedBox(width: 4),
            Text('Home'),
          ]),
        ),
        isNull,
      );
      // Decided by position and not by width: a box out here would cost
      // nothing if it were zero-width, and is refused anyway, because what has
      // a native form is the shape symbol-gap-title and this is a fourth
      // child. Refusing costs a rare button its native path; the alternative
      // moved pixels.
      expect(
        NativeCupertinoButton.describe(
          row(const <Widget>[SizedBox(height: 8), Icon(CupertinoIcons.home), Text('Home')]),
        ),
        isNull,
      );
      // And the shape the fix is there to protect still describes, with the
      // gap it asked for and nothing added to it.
      expect(
        NativeCupertinoButton.describe(
          row(const <Widget>[Icon(CupertinoIcons.home), SizedBox(width: 12), Text('Home')]),
        ),
        const NativeButtonLabel.symbolAndTitle(
          symbol: kHouse,
          title: 'Home',
          symbolLeading: true,
          spacing: 12,
        ),
      );
      // 'the title may lead the symbol' above covers the other order, where
      // "between" runs the other way.
    });

    test('only a Row describes as both; a Column of the same two does not', () {
      expect(
        NativeCupertinoButton.describe(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[Icon(CupertinoIcons.home), Text('Home')],
          ),
        ),
        isNull,
        reason: 'UIButton stacks its image and title horizontally',
      );
    });

    testWidgets('a padded label is a native button, and a restyled one is not', (
      WidgetTester tester,
    ) async {
      // #66's headline case, and the reverse of what this group used to
      // assert: this describer read through nothing, so
      // `CupertinoButton(child: Padding(child: Text('Save')))` kept the
      // painter while the identical child in a dialog action went native. A
      // UIButton pads and centres its own title, so the wrapper says nothing
      // the control is not doing — and the box does not move either, because
      // `layoutChild` keeps the caller's own subtree, Padding included.
      expect(
        NativeCupertinoButton.describe(
          const Padding(padding: EdgeInsets.all(8), child: Text('Save')),
        ),
        const NativeButtonLabel.title('Save'),
      );
      expect(
        NativeCupertinoButton.describe(const Center(child: CupertinoIcon(CupertinoIcons.share))),
        const NativeButtonLabel.symbol(kShare),
      );
      // A DefaultTextStyle is the one wrapper that is not decoration, and the
      // button is where that is most visible: the native button is sent
      // `textStyle`, resolved from the theme and the size style above the
      // child, while `layoutChild` *does* lay out the caller's own
      // DefaultTextStyle. Reading through it would size the box for one font
      // and draw another.
      const Widget restyled = DefaultTextStyle(
        style: TextStyle(fontSize: 30),
        child: Text('Save'),
      );
      expect(NativeCupertinoButton.describe(restyled), isNull);
      // And the painter honours it, so the refusal is what keeps the two
      // paths agreeing.
      await tester.pumpWidget(
        CupertinoApp(home: Center(child: CupertinoButton(onPressed: () {}, child: restyled))),
      );
      expect(tester.widget<RichText>(find.byType(RichText)).text.style!.fontSize, 30);
    });

    test('a child that is neither text nor an icon has no native form', () {
      expect(NativeCupertinoButton.describe(kNotNative), isNull);
      expect(NativeCupertinoButton.describe(Container(color: CupertinoColors.systemRed)), isNull);
      expect(NativeCupertinoButton.describe(const Text.rich(TextSpan(text: 'Save'))), isNull);
      expect(NativeCupertinoButton.describe(const Icon(CupertinoIcons.bluetooth)), isNull);
    });
  });

  group('an alert dialog', () {
    /// The title the one button of a dialog whose child is [child] describes
    /// to, or null if the dialog was refused.
    String? labelOf(Widget child) {
      final CupertinoNativeAlert? alert = NativeAlertDescriber.describeDialog(
        CupertinoAlertDialog(
          actions: <Widget>[CupertinoDialogAction(onPressed: () {}, child: child)],
        ),
      );
      return alert?.actions.single.title;
    }

    test('a title, a message and buttons become a system alert', () {
      final CupertinoNativeAlert? alert = NativeAlertDescriber.describeDialog(
        CupertinoAlertDialog(
          title: const Text('Delete file?'),
          content: const Text('This cannot be undone.'),
          actions: <Widget>[
            CupertinoDialogAction(onPressed: () {}, child: const Text('Cancel')),
            CupertinoDialogAction(
              onPressed: () {},
              isDestructiveAction: true,
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      expect(alert, isNotNull);
      expect(alert!.style, CupertinoNativeAlertStyle.alert);
      expect(alert.title, 'Delete file?');
      expect(alert.message, 'This cannot be undone.');
      expect(titlesOf(alert), <String>['Cancel', 'Delete']);
      expect(alert.actions[0].style, CupertinoNativeAlertActionStyle.normal);
      expect(alert.actions[1].style, CupertinoNativeAlertActionStyle.destructive);
    });

    test('a label is read out of the wrappers a caller writes around it', () {
      // A native button pads and centres itself, so a Padding or a Center
      // around the label says nothing the system control is not doing anyway.
      // Since #66 this is `NativeLabel`'s set rather than this describer's
      // own, and all five describers read through exactly these four.
      expect(labelOf(const Text('OK')), 'OK');
      expect(labelOf(const Center(child: Text('OK'))), 'OK');
      expect(labelOf(const Align(child: Text('OK'))), 'OK');
      expect(labelOf(const Padding(padding: EdgeInsets.all(8), child: Text('OK'))), 'OK');
      expect(labelOf(const SizedBox(width: 80, child: Text('OK'))), 'OK');
      // All the way down, which is the shape the brief asks about and the one
      // a caller actually writes when they have fought the layout once.
      expect(
        labelOf(const Center(child: Padding(padding: EdgeInsets.all(4), child: Text('OK')))),
        'OK',
      );
    });

    test('a DefaultTextStyle around the label refuses the dialog', () {
      // #66, and the reverse of what this file used to assert: this describer
      // read through a DefaultTextStyle and was the only one of the five that
      // did. It is not decoration — it is a property, and it is the one
      // property a `UIAlertController` cannot be given, because it draws its
      // buttons in the system font and offers nothing to change it. Reading
      // the string out of it would send the label and silently drop the style
      // the caller asked for; keeping the painter is what honours it.
      //
      // Upstream's own action wraps the child in a DefaultTextStyle of its
      // own, *above* the caller's, so the caller's is the one that wins on the
      // painted path — which is exactly why the two paths would have differed.
      expect(labelOf(const DefaultTextStyle(style: TextStyle(), child: Text('OK'))), isNull);
    });

    testWidgets('a Flexible or an Expanded label refuses both, and the painted path '
        'throws on it', (WidgetTester tester) async {
      // #66, measured rather than argued, and the reverse of what this file
      // used to assert. This describer's pattern matched Flexible, and
      // `Expanded extends Flexible`, so both were read through — which meant
      // the native path described a tree the *Flutter* path cannot build at
      // all. Pumping one gives:
      //
      //   Incorrect use of ParentDataWidget.
      //   The ParentDataWidget Flexible(flex: 1) wants to apply ParentData of
      //   type FlexParentData to a RenderObject, which has been set up to
      //   accept ParentData of incompatible type ParentData.
      //   ... RichText ← Text ← Flexible ← DefaultTextStyle ← Semantics ←
      //   ConstrainedBox ← FittedBox ← Center ← Padding ← ConstrainedBox ← ⋯
      //
      // Nothing in that chain is a Flex, and neither is anything above a
      // sheet action, a dialog title, a dialog content or a sheet's cancel
      // button: all seven throw. So there was no configuration in either
      // widget where reading through one would have described something that
      // renders — the two paths disagreed about whether the dialog worked.
      Future<Object?> exceptionFrom(Widget child) async {
        await tester.pumpWidget(CupertinoApp(home: Center(child: child)));
        return tester.takeException();
      }

      for (final Widget label in <Widget>[
        const Flexible(child: Text('OK')),
        const Expanded(child: Text('OK')),
      ]) {
        expect(labelOf(label), isNull, reason: '$label was described');
        expect(
          NativeAlertDescriber.describeActionSheet(
            CupertinoActionSheet(
              actions: <Widget>[CupertinoActionSheetAction(onPressed: () {}, child: label)],
            ),
          ),
          isNull,
          reason: '$label was described as a sheet action',
        );
        expect(
          await exceptionFrom(
            CupertinoAlertDialog(
              actions: <Widget>[CupertinoDialogAction(onPressed: () {}, child: label)],
            ),
          ),
          isFlutterError,
        );
        expect(
          await exceptionFrom(
            CupertinoActionSheet(
              actions: <Widget>[CupertinoActionSheetAction(onPressed: () {}, child: label)],
            ),
          ),
          isFlutterError,
        );
      }
    });

    test('a wrapper with nothing in it is not a label', () {
      expect(labelOf(const Center()), isNull);
      expect(labelOf(const Padding(padding: EdgeInsets.all(8))), isNull);
      expect(labelOf(const SizedBox()), isNull);
    });

    test('an empty label describes as an empty title', () {
      // A button with no visible text is odd, but it is what the caller wrote,
      // and the string is something a UIAlertAction can hold. Refusing it
      // would be the describer second-guessing the caller.
      expect(labelOf(const Text('')), '');
    });

    test('a label that is not plain text refuses the whole dialog', () {
      expect(labelOf(const Text.rich(TextSpan(text: 'OK'))), isNull);
      expect(labelOf(const Icon(CupertinoIcons.home)), isNull);
      expect(labelOf(const Row(children: <Widget>[Text('O'), Text('K')])), isNull);
      expect(labelOf(kNotNative), isNull);
      expect(labelOf(Container(color: CupertinoColors.systemRed)), isNull);
    });

    test('a widget that is not a dialog action is not a button', () {
      // The describer reads CupertinoDialogAction and CupertinoActionSheetAction
      // and nothing else: a bare CupertinoButton in `actions` has a tap target
      // and a style of its own that a UIAlertAction cannot reproduce.
      expect(
        NativeAlertDescriber.describeDialog(
          CupertinoAlertDialog(actions: <Widget>[const Text('OK')]),
        ),
        isNull,
      );
      expect(
        NativeAlertDescriber.describeDialog(
          CupertinoAlertDialog(
            actions: <Widget>[CupertinoButton(onPressed: () {}, child: const Text('OK'))],
          ),
        ),
        isNull,
      );
    });

    test('one unreadable button refuses the whole dialog', () {
      expect(
        NativeAlertDescriber.describeDialog(
          CupertinoAlertDialog(
            actions: <Widget>[
              CupertinoDialogAction(onPressed: () {}, child: const Text('OK')),
              CupertinoDialogAction(onPressed: () {}, child: kNotNative),
            ],
          ),
        ),
        isNull,
      );
    });

    test('a dialog with no buttons keeps the Flutter alert', () {
      // A UIAlertController always needs a way out, and upstream's dialog has
      // one that a system alert does not: its barrier.
      expect(
        NativeAlertDescriber.describeDialog(const CupertinoAlertDialog(title: Text('Saving'))),
        isNull,
      );
      expect(NativeAlertDescriber.describeDialog(const CupertinoAlertDialog()), isNull);
    });

    test('a title that is not plain text refuses the dialog, but an absent one does not', () {
      // The property whose *absence* is not a reason. A dialog with no title
      // describes with a null title; a dialog whose title is a widget the
      // system cannot hold is refused outright, because dropping it would
      // show an alert missing its headline.
      expect(NativeAlertDescriber.describeDialog(dialogWith(title: const Text('Hi')))!.title, 'Hi');
      expect(
        NativeAlertDescriber.describeDialog(dialogWith(title: const Text.rich(TextSpan()))),
        isNull,
      );
      expect(NativeAlertDescriber.describeDialog(dialogWith(content: kNotNative)), isNull);
      expect(
        NativeAlertDescriber.describeDialog(
          dialogWith(content: const Column(children: <Widget>[Text('a'), Text('b')])),
        ),
        isNull,
      );

      final CupertinoNativeAlert? plain = NativeAlertDescriber.describeDialog(dialogWith());
      expect(plain, isNotNull);
      expect(plain!.title, isNull);
      expect(plain.message, isNull);
    });

    test('a disabled button is described, not refused', () {
      // A UIAlertAction can be disabled, so a null onPressed has a native form
      // and does not cost the dialog its native presentation.
      final CupertinoNativeAlert? alert = NativeAlertDescriber.describeDialog(
        const CupertinoAlertDialog(
          actions: <Widget>[CupertinoDialogAction(child: Text('OK'))],
        ),
      );
      expect(alert, isNotNull);
      expect(alert!.actions.single.enabled, isFalse);
      expect(alert.actions.single.onPressed, isNull);
    });

    test("the button's own callback travels, un-wrapped", () {
      // The whole reason the Flutter route stays in the tree: a
      // Navigator.pop(context) inside this closure has to mean upstream's
      // thing, so the describer must carry the identical callback and not a
      // closure of its own.
      void onPressed() {}
      final CupertinoNativeAlert? alert = NativeAlertDescriber.describeDialog(
        CupertinoAlertDialog(
          actions: <Widget>[CupertinoDialogAction(onPressed: onPressed, child: const Text('OK'))],
        ),
      );
      expect(alert!.actions.single.onPressed, same(onPressed));
    });

    test('the default button is preferred, and a destructive default is both', () {
      final CupertinoNativeAlert? alert = NativeAlertDescriber.describeDialog(
        CupertinoAlertDialog(
          actions: <Widget>[
            CupertinoDialogAction(
              onPressed: () {},
              isDefaultAction: true,
              child: const Text('Keep'),
            ),
            CupertinoDialogAction(
              onPressed: () {},
              isDefaultAction: true,
              isDestructiveAction: true,
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      expect(alert!.actions[0].preferred, isTrue);
      expect(alert.actions[0].style, CupertinoNativeAlertActionStyle.normal);
      // Two reasons firing together: destructive decides the colour and
      // default decides the emphasis, and UIAlertController can express both
      // at once, so neither is dropped.
      expect(alert.actions[1].preferred, isTrue);
      expect(alert.actions[1].style, CupertinoNativeAlertActionStyle.destructive);
    });

    test('a dialog never produces a cancel-styled button', () {
      // Cancel is the action sheet's cancelButton slot. A dialog's "Cancel" is
      // an ordinary action, which is what a UIAlertController of style .alert
      // does too: it has no detached bottom button to put one in.
      final CupertinoNativeAlert? alert = NativeAlertDescriber.describeDialog(
        CupertinoAlertDialog(
          actions: <Widget>[
            CupertinoDialogAction(onPressed: () {}, child: const Text('Cancel')),
            CupertinoDialogAction(
              onPressed: () {},
              isDefaultAction: true,
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
      expect(
        alert!.actions.map((CupertinoNativeAlertAction a) => a.style),
        everyElement(isNot(CupertinoNativeAlertActionStyle.cancel)),
      );
    });

    test("a sheet's action inside a dialog is described too", () {
      // The describer keys off the action widget and not off the alert that
      // holds it, so the two action types are interchangeable here. Harmless —
      // both become a UIAlertAction — but it means the native path accepts a
      // mixture the Flutter path styles quite differently, so it is pinned
      // rather than left to be discovered.
      final CupertinoNativeAlert? alert = NativeAlertDescriber.describeDialog(
        CupertinoAlertDialog(
          actions: <Widget>[CupertinoActionSheetAction(onPressed: () {}, child: const Text('OK'))],
        ),
      );
      expect(titlesOf(alert), <String>['OK']);
    });
  });

  group('an action sheet', () {
    test('the cancel button is described last, and the system places it', () {
      // UIAlertController detaches the cancel action and puts it at the
      // bottom itself, which is where upstream draws it, so the order sent
      // down is the logical one.
      final CupertinoNativeAlert? sheet = NativeAlertDescriber.describeActionSheet(
        CupertinoActionSheet(
          title: const Text('Photo'),
          message: const Text('Pick one'),
          cancelButton: CupertinoActionSheetAction(
            onPressed: () {},
            child: const Text('Cancel'),
          ),
          actions: <Widget>[
            CupertinoActionSheetAction(onPressed: () {}, child: const Text('Camera')),
            CupertinoActionSheetAction(onPressed: () {}, child: const Text('Library')),
          ],
        ),
      );
      expect(sheet, isNotNull);
      expect(sheet!.style, CupertinoNativeAlertStyle.actionSheet);
      expect(sheet.title, 'Photo');
      expect(sheet.message, 'Pick one');
      expect(titlesOf(sheet), <String>['Camera', 'Library', 'Cancel']);
      expect(sheet.actions.last.style, CupertinoNativeAlertActionStyle.cancel);
    });

    test('a destructive cancel button refuses the whole sheet', () {
      // #65, and the test is the reverse of what it used to assert. Two styles
      // asked for and one slot to put them in: UIAlertAction.Style is a closed
      // set of three, so the combination genuinely has no native form, while
      // upstream's painted sheet *does* draw this button red
      // (CupertinoActionSheetAction resolves systemRed from isDestructiveAction
      // whether or not it is the cancel button). Sending style `cancel` threw
      // the caller's own isDestructiveAction away, which is the one thing this
      // package promises not to do, so the sheet keeps the painter instead and
      // the button is red.
      expect(
        NativeAlertDescriber.describeActionSheet(
          CupertinoActionSheet(
            cancelButton: CupertinoActionSheetAction(
              onPressed: () {},
              isDestructiveAction: true,
              child: const Text('Discard'),
            ),
          ),
        ),
        isNull,
      );
      // One refused action refuses the sheet it is in, not just itself, so the
      // readable actions beside it do not get presented without it.
      expect(
        NativeAlertDescriber.describeActionSheet(
          CupertinoActionSheet(
            cancelButton: CupertinoActionSheetAction(
              onPressed: () {},
              isDestructiveAction: true,
              child: const Text('Delete everything'),
            ),
            actions: <Widget>[
              CupertinoActionSheetAction(onPressed: () {}, child: const Text('Camera')),
            ],
          ),
        ),
        isNull,
      );
      // Either action widget can be a sheet's cancel button, so both carry the
      // combination and both are read for it.
      expect(
        NativeAlertDescriber.describeActionSheet(
          const CupertinoActionSheet(
            cancelButton: CupertinoDialogAction(isDestructiveAction: true, child: Text('Discard')),
          ),
        ),
        isNull,
      );
    });

    test('only the two together are refused, not either on its own', () {
      // The refusal above is of the combination and nothing more: a plain
      // cancel button is style `cancel`, and a destructive action that is not
      // the cancel button is style `destructive`. Both of those UIAlertAction
      // can express, so neither falls back.
      final CupertinoNativeAlert? sheet = NativeAlertDescriber.describeActionSheet(
        CupertinoActionSheet(
          cancelButton: CupertinoActionSheetAction(
            onPressed: () {},
            child: const Text('Cancel'),
          ),
          actions: <Widget>[
            CupertinoActionSheetAction(
              onPressed: () {},
              isDestructiveAction: true,
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      expect(sheet!.actions.first.style, CupertinoNativeAlertActionStyle.destructive);
      expect(sheet.actions.last.style, CupertinoNativeAlertActionStyle.cancel);
      // And a dialog has no cancel slot at all, so a destructive action in one
      // is never caught by the refusal — the combination is reachable only
      // through CupertinoActionSheet.cancelButton.
      final CupertinoNativeAlert? alert = NativeAlertDescriber.describeDialog(
        CupertinoAlertDialog(
          actions: <Widget>[
            CupertinoDialogAction(
              onPressed: () {},
              isDestructiveAction: true,
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      expect(alert!.actions.single.style, CupertinoNativeAlertActionStyle.destructive);
    });

    test('a cancel button is never the preferred action, even when marked default', () {
      final CupertinoNativeAlert? sheet = NativeAlertDescriber.describeActionSheet(
        CupertinoActionSheet(
          cancelButton: CupertinoActionSheetAction(
            onPressed: () {},
            isDefaultAction: true,
            child: const Text('Cancel'),
          ),
          actions: <Widget>[
            CupertinoActionSheetAction(
              onPressed: () {},
              isDefaultAction: true,
              child: const Text('Camera'),
            ),
          ],
        ),
      );
      expect(sheet!.actions.first.preferred, isTrue, reason: 'the same flag among the actions');
      expect(sheet.actions.last.preferred, isFalse);
    });

    test('a sheet whose only button is the cancel button is presentable', () {
      final CupertinoNativeAlert? sheet = NativeAlertDescriber.describeActionSheet(
        CupertinoActionSheet(
          cancelButton: CupertinoActionSheetAction(
            onPressed: () {},
            child: const Text('Cancel'),
          ),
        ),
      );
      expect(titlesOf(sheet), <String>['Cancel']);
    });

    test('a sheet with nothing to tap is not presentable', () {
      // The empty sheet cannot be reached: CupertinoActionSheet asserts that
      // one of its four slots is set, so the reachable form of "no buttons" is
      // a sheet that is only a title. UIAlertController needs a way out, and a
      // title is not one.
      expect(
        NativeAlertDescriber.describeActionSheet(
          const CupertinoActionSheet(title: Text('Photo'), actions: <Widget>[]),
        ),
        isNull,
      );
    });

    test('a cancel button with no native form refuses the whole sheet', () {
      expect(
        NativeAlertDescriber.describeActionSheet(
          CupertinoActionSheet(
            cancelButton: kNotNative,
            actions: <Widget>[
              CupertinoActionSheetAction(onPressed: () {}, child: const Text('Camera')),
            ],
          ),
        ),
        isNull,
      );
    });

    test("a dialog's action can serve as the sheet's cancel button", () {
      // Same interchangeability as above, and here it carries a real
      // difference: a CupertinoDialogAction's onPressed is nullable, so this
      // is the only way to describe a *disabled* cancel button.
      final CupertinoNativeAlert? sheet = NativeAlertDescriber.describeActionSheet(
        const CupertinoActionSheet(
          cancelButton: CupertinoDialogAction(child: Text('Cancel')),
        ),
      );
      expect(sheet!.actions.single.style, CupertinoNativeAlertActionStyle.cancel);
      expect(sheet.actions.single.enabled, isFalse);
    });

    test("a sheet's own action is always enabled, because its callback cannot be null", () {
      final CupertinoNativeAlert? sheet = NativeAlertDescriber.describeActionSheet(
        CupertinoActionSheet(
          actions: <Widget>[
            CupertinoActionSheetAction(onPressed: () {}, child: const Text('Camera')),
          ],
        ),
      );
      expect(sheet!.actions.single.enabled, isTrue);
    });

    test("the sheet's title and message are read exactly as the dialog's are", () {
      final CupertinoNativeAlert? sheet = NativeAlertDescriber.describeActionSheet(
        CupertinoActionSheet(
          title: const Center(child: Text('Photo')),
          message: const Padding(padding: EdgeInsets.all(4), child: Text('Pick one')),
          actions: <Widget>[
            CupertinoActionSheetAction(onPressed: () {}, child: const Text('Camera')),
          ],
        ),
      );
      expect(sheet!.title, 'Photo');
      expect(sheet.message, 'Pick one');

      expect(
        NativeAlertDescriber.describeActionSheet(
          CupertinoActionSheet(
            title: const Text.rich(TextSpan(text: 'Photo')),
            actions: <Widget>[
              CupertinoActionSheetAction(onPressed: () {}, child: const Text('Camera')),
            ],
          ),
        ),
        isNull,
      );
    });
  });

  group('a native menu', () {
    test('a row is a title, optionally a second line, and one image', () {
      final CupertinoNativeMenuItem? row = oneRow(<Widget>[
        CupertinoMenuItem(
          onPressed: () {},
          leading: const Icon(CupertinoIcons.share),
          subtitle: const Text('to the Files app'),
          child: const Text('Export'),
        ),
      ]);
      expect(row, isNotNull);
      expect(row!.title, 'Export');
      expect(row.subtitle, 'to the Files app');
      expect(row.symbol, kShare);
      expect(row.enabled, isTrue);
      expect(row.destructive, isFalse);
      expect(row.isSeparator, isFalse);
    });

    test('a divider becomes a separator and carries nothing else', () {
      final CupertinoNativeMenuItem? row = oneRow(const <Widget>[CupertinoMenuDivider()]);
      expect(row, isNotNull);
      expect(row!.isSeparator, isTrue);
      expect(row.title, '');
      expect(row.symbol, isNull);
      // A separator is not choosable, so it arrives disabled rather than as a
      // row with nothing to do.
      expect(row.enabled, isFalse);
    });

    test('a menu of nothing but a separator is still described', () {
      // Surprising, and defensible: the describer refuses only the *empty*
      // list, and a divider is a thing NSMenu can hold, so a menu of one
      // divider describes as a menu of one separator. Nothing is lost — the
      // caller wrote a menu with nothing to choose and gets one — but it is
      // worth knowing that "no choosable rows" is not itself a refusal.
      expect(NativeMenuDescriber.describe(const <Widget>[CupertinoMenuDivider()]), hasLength(1));
    });

    test('a menu with no children at all is refused', () {
      expect(NativeMenuDescriber.describe(const <Widget>[]), isNull);
    });

    test('a row cannot carry both a leading and a trailing image', () {
      // One image per NSMenu row. A row with two has no native form, and the
      // whole menu keeps the one upstream paints rather than silently
      // dropping whichever came second.
      expect(
        oneRow(<Widget>[
          CupertinoMenuItem(
            onPressed: () {},
            leading: const Icon(CupertinoIcons.share),
            trailing: const Icon(CupertinoIcons.home),
            child: const Text('Export'),
          ),
        ]),
        isNull,
      );
    });

    test('either side may carry the image, and it lands in the same place', () {
      expect(
        oneRow(<Widget>[
          CupertinoMenuItem(
            onPressed: () {},
            leading: const Icon(CupertinoIcons.share),
            child: const Text('Export'),
          ),
        ])!.symbol,
        kShare,
      );
      expect(
        oneRow(<Widget>[
          CupertinoMenuItem(
            onPressed: () {},
            trailing: const Icon(CupertinoIcons.share),
            child: const Text('Export'),
          ),
        ])!.symbol,
        kShare,
      );
    });

    test('an image that is not an SF Symbol refuses the whole menu', () {
      for (final Widget glyph in <Widget>[
        const Text('>'),
        const Icon(CupertinoIcons.bluetooth),
        kNotNative,
      ]) {
        expect(
          oneRow(<Widget>[
            CupertinoMenuItem(onPressed: () {}, leading: glyph, child: const Text('Export')),
          ]),
          isNull,
          reason: 'a leading $glyph has no native form',
        );
      }
    });

    test('a second line that is not plain text refuses the whole menu', () {
      expect(
        oneRow(<Widget>[
          CupertinoMenuItem(
            onPressed: () {},
            subtitle: const Text.rich(TextSpan(text: 'to the Files app')),
            child: const Text('Export'),
          ),
        ]),
        isNull,
      );
    });

    test('a label that is not plain text refuses the whole menu', () {
      expect(oneRow(<Widget>[menuItem(const Icon(CupertinoIcons.share))]), isNull);
      expect(oneRow(<Widget>[menuItem(const Text.rich(TextSpan(text: 'Export')))]), isNull);
      expect(oneRow(<Widget>[menuItem(kNotNative)]), isNull);
      // A DefaultTextStyle is refused with them, and for the same reason an
      // `NSMenu` row cannot be restyled at all: the string would arrive and
      // the style would not. See the last group.
      expect(
        oneRow(<Widget>[
          menuItem(const DefaultTextStyle(style: TextStyle(), child: Text('Export'))),
        ]),
        isNull,
      );
    });

    test('a row label, its subtitle and its image are each read out of a Padding', () {
      // #66, and the reverse of what the test above used to assert: this
      // describer read through nothing. An `NSMenu` row insets and aligns all
      // three of these itself, so the wrappers say nothing it is not doing.
      final CupertinoNativeMenuItem? row = oneRow(<Widget>[
        CupertinoMenuItem(
          onPressed: () {},
          leading: const Center(child: Icon(CupertinoIcons.share)),
          subtitle: const Padding(padding: EdgeInsets.all(2), child: Text('as PDF')),
          child: const Padding(padding: EdgeInsets.all(4), child: Text('Export')),
        ),
      ]);
      expect(row, isNotNull);
      expect(row!.title, 'Export');
      expect(row.subtitle, 'as PDF');
      expect(row.symbol, kShare);
    });

    test('an empty label is a label here too', () {
      expect(oneRow(<Widget>[menuItem(const Text(''))])!.title, '');
    });

    test('a row with nowhere to send its choice is described, and arrives disabled', () {
      final CupertinoNativeMenuItem? row = oneRow(const <Widget>[
        CupertinoMenuItem(child: Text('Export')),
      ]);
      expect(row, isNotNull);
      expect(row!.enabled, isFalse);
      expect(row.onPressed, isNull);
    });

    test('a destructive row is marked destructive', () {
      expect(
        oneRow(<Widget>[
          CupertinoMenuItem(
            onPressed: () {},
            isDestructiveAction: true,
            child: const Text('Delete'),
          ),
        ])!.destructive,
        isTrue,
      );
    });

    test('a nested menu has no native form, so the outer menu keeps the painter', () {
      // An NSMenu row can own a submenu, but this describer has no case for
      // one: only a CupertinoMenuItem and a CupertinoMenuDivider describe, and
      // a nested anchor is neither. The whole menu falls back, which is the
      // right answer — describing the outer rows and dropping the submenu
      // would hide a branch of the menu entirely.
      expect(
        NativeMenuDescriber.describe(<Widget>[
          menuItem(const Text('Export')),
          const CupertinoMenuAnchor(menuChildren: <Widget>[]),
        ]),
        isNull,
      );
    });

    test('one unreadable row refuses the whole menu, not just that row', () {
      expect(
        NativeMenuDescriber.describe(<Widget>[
          menuItem(const Text('Export')),
          const CupertinoMenuDivider(),
          menuItem(kNotNative),
        ]),
        isNull,
      );
      // A placeholder among the children is not skipped either: there is no
      // "ignore this one" in a describer, by design.
      expect(
        NativeMenuDescriber.describe(<Widget>[menuItem(const Text('Export')), const SizedBox()]),
        isNull,
      );
    });

    test("the row carries the widget's own callback", () {
      void onPressed() {}
      expect(
        oneRow(<Widget>[CupertinoMenuItem(onPressed: onPressed, child: const Text('Export'))])!
            .onPressed,
        same(onPressed),
      );
    });
  });

  group("a picker's rows", () {
    test('a list of Texts becomes a list of titles', () {
      expect(
        NativeCupertinoPicker.describeTitles(
          ListWheelChildListDelegate(
            children: const <Widget>[Text('Apple'), Text('Banana'), Text('Cherry')],
          ),
        ),
        <String>['Apple', 'Banana', 'Cherry'],
      );
    });

    test('the wrappers the documentation itself writes a row in are read through', () {
      // `Center(child: Text('Apple'))` is how CupertinoPicker's own example
      // writes a row, and a UIPickerView centres its rows anyway.
      expect(
        NativeCupertinoPicker.describeTitles(
          ListWheelChildListDelegate(
            children: const <Widget>[
              Center(child: Text('a')),
              Align(child: Text('b')),
              Padding(padding: EdgeInsets.all(4), child: Text('c')),
              SizedBox(height: 32, child: Text('d')),
              Center(child: Padding(padding: EdgeInsets.all(4), child: Text('e'))),
            ],
          ),
        ),
        <String>['a', 'b', 'c', 'd', 'e'],
      );
    });

    testWidgets('a DefaultTextStyle around a row refuses the wheel, and the painter '
        'is why', (WidgetTester tester) async {
      // #66 proposed widening this describer to read through a
      // DefaultTextStyle, on the grounds that wrapping the rows is the
      // ordinary way to set a wheel's font. It is — on the *painted* path, and
      // nowhere else: `CupertinoPicker` sends the native wheel
      // `CupertinoTheme.of(context).textTheme.pickerTextStyle`, resolved above
      // the rows, so a style set inside a row reaches the painter and cannot
      // reach `UIPickerView`. Reading through it would have described the
      // label and dropped the font, which is the failure this whole tranche is
      // about. So it is refused, and the wheel a caller restyled keeps the
      // painter that honours it.
      expect(
        NativeCupertinoPicker.describeTitles(
          ListWheelChildListDelegate(
            children: const <Widget>[
              DefaultTextStyle(style: TextStyle(fontSize: 30), child: Text('Apple')),
            ],
          ),
        ),
        isNull,
      );
      // And the painter really does honour it, which is what makes the refusal
      // the right answer rather than a missed widening: the row's own
      // DefaultTextStyle is below the picker's, so it wins.
      await tester.pumpWidget(
        CupertinoApp(
          home: SizedBox(
            height: 200,
            child: CupertinoPicker(
              itemExtent: 32,
              onSelectedItemChanged: (int _) {},
              children: const <Widget>[
                DefaultTextStyle(style: TextStyle(fontSize: 30), child: Text('Apple')),
              ],
            ),
          ),
        ),
      );
      expect(tester.widget<RichText>(find.byType(RichText)).text.style!.fontSize, 30);
    });

    test('a looping delegate is refused even though its rows can be listed', () {
      // The refusal is a decision, not an inability: UIPickerView does not
      // loop, so a looping wheel keeps upstream's ListWheelScrollView, which
      // does. Describing the rows and dropping the looping would be a picker
      // that stops where the caller said it should not.
      final ListWheelChildLoopingListDelegate delegate = ListWheelChildLoopingListDelegate(
        children: const <Widget>[Text('Apple'), Text('Banana'), Text('Cherry')],
      );
      expect(NativeCupertinoPicker.describeTitles(delegate), isNull);

      // Not a ritual: the rows really are sitting right there in a list.
      expect(delegate.children, hasLength(3));
      expect(delegate.estimatedChildCount, isNull, reason: 'a looping wheel has no end');
    });

    test('a builder delegate cannot be enumerated at all', () {
      // The one refusal that is a genuine inability: a builder needs a
      // BuildContext per row, and a UIPickerView needs every string up front.
      expect(
        NativeCupertinoPicker.describeTitles(
          ListWheelChildBuilderDelegate(
            builder: (BuildContext context, int index) => Text('row $index'),
            childCount: 3,
          ),
        ),
        isNull,
      );
    });

    test('a delegate of some other kind is refused, enumerable or not', () {
      // The test is for the exact class, which is also what the picker's own
      // fallbackReason tests for, so the two cannot disagree about whether a
      // wheel has a native form.
      expect(NativeCupertinoPicker.describeTitles(_ThreeRowDelegate()), isNull);
      expect(_ThreeRowDelegate().estimatedChildCount, 3, reason: 'enumerable, and still refused');
    });

    test('one row that is not plain text refuses the whole wheel', () {
      expect(
        NativeCupertinoPicker.describeTitles(
          ListWheelChildListDelegate(
            children: const <Widget>[Text('Apple'), Icon(CupertinoIcons.home)],
          ),
        ),
        isNull,
        reason: 'a UIPickerView row holds a string, and an icon is not one',
      );
      expect(
        NativeCupertinoPicker.describeTitles(
          ListWheelChildListDelegate(
            children: const <Widget>[Text('Apple'), Text.rich(TextSpan(text: 'Banana'))],
          ),
        ),
        isNull,
      );
      expect(
        NativeCupertinoPicker.describeTitles(
          ListWheelChildListDelegate(children: const <Widget>[Center()]),
        ),
        isNull,
        reason: 'a wrapper with no child is not a row',
      );
    });

    test('an empty wheel is refused rather than described as no rows', () {
      // #68. CupertinoPicker is the only one of the list-taking widgets with
      // no assert on its children, so this is reachable: `children: []` used
      // to describe as a UIPickerView with no rows, nothing to select, and no
      // way for onSelectedItemChanged ever to fire. The menu describer
      // already refused its own empty list and this one now agrees.
      expect(
        NativeCupertinoPicker.describeTitles(
          ListWheelChildListDelegate(children: const <Widget>[]),
        ),
        isNull,
      );
      // One row is not empty, so the refusal is of nothing-at-all and not of
      // a short wheel.
      expect(
        NativeCupertinoPicker.describeTitles(
          ListWheelChildListDelegate(children: const <Widget>[Text('Apple')]),
        ),
        <String>['Apple'],
      );
    });
  });

  group("a tab bar's items", () {
    test('an item is a symbol, and the label and tooltip ride along', () {
      expect(
        NativeCupertinoTabBar.describe(const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.home),
            label: 'Home',
            tooltip: 'Go home',
          ),
          BottomNavigationBarItem(icon: CupertinoIcon(CupertinoIcons.share), label: 'Share'),
        ]),
        <NativeTabBarItem>[
          const NativeTabBarItem(symbol: kHouse, label: 'Home', tooltip: 'Go home'),
          const NativeTabBarItem(symbol: kShare, label: 'Share'),
        ],
      );
    });

    test('an unset activeIcon describes as no selected symbol, not as the same one again', () {
      // activeIcon defaults to icon, so repeating the symbol would make every
      // bar claim a distinct selected image it does not have.
      expect(
        NativeCupertinoTabBar.describe(const <BottomNavigationBarItem>[
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.home), label: 'Home'),
        ])!.single.selectedSymbol,
        isNull,
      );
    });

    test('a different activeIcon becomes the selected symbol', () {
      expect(
        NativeCupertinoTabBar.describe(const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.home),
            activeIcon: Icon(CupertinoIcons.house_fill),
            label: 'Home',
          ),
        ])!.single,
        const NativeTabBarItem(symbol: kHouse, selectedSymbol: 'house.fill', label: 'Home'),
      );
    });

    test('an activeIcon written out again repeats the symbol, because identity decides', () {
      // `identical`, not `==`, decides whether an activeIcon counts as unset,
      // and "the same object" is a narrower thing than it looks. It is what
      // BottomNavigationBarItem's own `activeIcon ?? icon` default produces,
      // and it is what a caller who hoists the icon into a variable gets. A
      // caller who simply writes the icon twice does not: that item describes
      // with the symbol repeated in selectedSymbol.
      //
      // `const` does not rescue it here, and the reason is not what it first
      // looks like. It is **`--track-widget-creation`**, which the Flutter
      // tool turns on for debug builds and for `flutter test`: the kernel
      // transformer gives every widget constructor call its own creation
      // location, that location is part of the constant, and two identical
      // `const Icon(...)` expressions on different lines are therefore two
      // different constants. Measured, by running this file both ways:
      //
      //   flutter test                              -> identical: false
      //   flutter test --no-track-widget-creation   -> identical: true
      //
      // So this is mode-dependent, and a release build answers the other way.
      // An earlier version of this comment said "Flutter widgets are not
      // canonicalised", which is not true of the language and not true in
      // release.
      //
      // Nothing is lost in either mode: house for one state or for both draws
      // the same bar, and the two wire payloads mean the same thing. It is
      // pinned because the payload differs for two spellings of the same bar,
      // and now because that difference is between *build modes* of the same
      // spelling, which is the kind of fact that costs an afternoon when it
      // is not written down.
      expect(
        identical(const Icon(CupertinoIcons.home), const Icon(CupertinoIcons.home)),
        isFalse,
        reason: 'under --track-widget-creation, two const Icon expressions are two '
            'constants; run with --no-track-widget-creation and this is true',
      );
      expect(
        identical(const _Canonical(1), const _Canonical(1)),
        isTrue,
        reason: 'a plain const class canonicalises in both modes, so the line above '
            'is about the widget transformer and not about const',
      );

      // Written twice, const or not: the symbol is repeated under test. (The
      // non-const case is mode-independent -- two constructor calls are two
      // objects whatever the transformer does -- so it is the one of this pair
      // that would still hold in release.)
      for (final List<BottomNavigationBarItem> items in <List<BottomNavigationBarItem>>[
        const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.home),
            activeIcon: Icon(CupertinoIcons.home),
          ),
        ],
        <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.home),
            activeIcon: Icon(CupertinoIcons.home),
          ),
        ],
      ]) {
        expect(NativeCupertinoTabBar.describe(items)!.single.selectedSymbol, kHouse);
      }

      // Hoisted into one object, which is the only form that reads as unset
      // apart from leaving activeIcon out.
      const Widget shared = Icon(CupertinoIcons.home);
      expect(
        NativeCupertinoTabBar.describe(<BottomNavigationBarItem>[
          const BottomNavigationBarItem(icon: shared, activeIcon: shared),
        ])!.single.selectedSymbol,
        isNull,
      );
    });

    test('an icon with no native form refuses the whole bar', () {
      expect(
        NativeCupertinoTabBar.describe(const <BottomNavigationBarItem>[
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.bluetooth), label: 'Devices'),
        ]),
        isNull,
      );
      // The shape the doc comment names: a Stack with a badge over the icon.
      expect(
        NativeCupertinoTabBar.describe(const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Stack(children: <Widget>[Icon(CupertinoIcons.home), SizedBox(width: 6)]),
            label: 'Home',
          ),
        ]),
        isNull,
      );
      expect(
        NativeCupertinoTabBar.describe(const <BottomNavigationBarItem>[
          BottomNavigationBarItem(icon: Text('Home'), label: 'Home'),
        ]),
        isNull,
        reason: 'a UITabBarItem image is an image',
      );
    });

    test('an activeIcon with no native form refuses the bar, though the icon has one', () {
      expect(
        NativeCupertinoTabBar.describe(const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.home),
            activeIcon: Stack(children: <Widget>[Icon(CupertinoIcons.home)]),
            label: 'Home',
          ),
        ]),
        isNull,
      );
    });

    test('an item with no label is described', () {
      // A UITabBarItem's title is optional, and an icon-only bar is a shape
      // iOS draws itself, so an absent label is not a reason to fall back.
      final NativeTabBarItem item = NativeCupertinoTabBar.describe(
        const <BottomNavigationBarItem>[BottomNavigationBarItem(icon: Icon(CupertinoIcons.home))],
      )!.single;
      expect(item.symbol, kHouse);
      expect(item.label, isNull);
      expect(item.tooltip, isNull);
    });

    test('an empty bar describes as no items rather than refusing', () {
      // Unreachable through the widget — CupertinoTabBar asserts
      // `items.length > 0` — so this pins the describer's own answer and not
      // a behaviour a caller can see.
      final List<NativeTabBarItem>? items = NativeCupertinoTabBar.describe(
        const <BottomNavigationBarItem>[],
      );
      expect(items, isNotNull);
      expect(items, isEmpty);
    });
  });

  // Not tests of one function: these pin the places where two describers
  // answer the same question differently. Nothing here is a behaviour a
  // caller asked for, which is exactly why it needs pinning — a difference
  // nobody wrote down is a difference that drifts.
  group('where the describers disagree', () {
    /// Whether each describer finds a label inside [wrapper] around
    /// `Text('OK')`, keyed by the backend.
    Map<String, bool> readsThrough(Widget Function(Widget) wrapper) {
      final Widget wrapped = wrapper(const Text('OK'));
      return <String, bool>{
        'alert': NativeAlertDescriber.describeDialog(
              CupertinoAlertDialog(
                actions: <Widget>[CupertinoDialogAction(onPressed: () {}, child: wrapped)],
              ),
            ) !=
            null,
        'picker': NativeCupertinoPicker.describeTitles(
              ListWheelChildListDelegate(children: <Widget>[wrapped]),
            ) !=
            null,
        'segment': NativeSegment.describe(wrapped, enabled: true) != null,
        'button': NativeCupertinoButton.describe(wrapped) != null,
        'menu': NativeMenuDescriber.describe(<Widget>[menuItem(wrapped)]) != null,
      };
    }

    /// Whether the tab bar finds a symbol inside [wrapper] around an icon.
    ///
    /// Separate from [readsThrough] because the tab bar is the sixth describer
    /// asking the same question and the only one whose answer is an SF Symbol
    /// rather than a string, so it needs a different payload.
    bool tabBarReadsThrough(Widget Function(Widget) wrapper) {
      return NativeCupertinoTabBar.describe(<BottomNavigationBarItem>[
            BottomNavigationBarItem(icon: wrapper(const Icon(CupertinoIcons.home))),
          ]) !=
          null;
    }

    test('all five describers read a label out of the same four wrappers', () {
      // #66. Before it, the alert read through six wrappers, the picker
      // through four, and the segment, the button and the menu through none,
      // so `CupertinoButton(child: Padding(child: Text('Save')))` kept the
      // painter while the identical child in a dialog action went native. The
      // justification was only ever written in the alert — a native button
      // pads and centres its own label — and it applies word for word to the
      // other four. One set now, in `NativeLabel`.
      for (final Widget Function(Widget) wrapper in <Widget Function(Widget)>[
        (Widget child) => Center(child: child),
        (Widget child) => Align(child: child),
        (Widget child) => Padding(padding: const EdgeInsets.all(4), child: child),
        (Widget child) => SizedBox(child: child),
        // Nested, because a caller who has fought the layout once writes two.
        (Widget child) => Center(child: Padding(padding: const EdgeInsets.all(4), child: child)),
      ]) {
        expect(readsThrough(wrapper).values, everyElement(isTrue));
      }
      // And the bare Text is accepted by all five, so the rows above are
      // about the wrappers and not about the describers agreeing on nothing.
      expect(readsThrough((Widget child) => child).values, everyElement(isTrue));
    });

    test('all five refuse the three wrappers that are not decoration', () {
      // The other half of #66, and the half that is a behaviour change rather
      // than a widening: the alert used to read through all three of these.
      //
      // A Flexible or an Expanded is participation in a parent Flex, and the
      // painted path throws on one here — see 'a Flexible or an Expanded label
      // refuses both' above, which pumps it. A DefaultTextStyle is a property
      // rather than a geometry, and no backend in this package takes its font
      // from the child: the button sends the style it resolved from the theme,
      // the picker sends `pickerTextStyle`, the segmented controls send
      // `DefaultTextStyle.of(context).style` read above the child, and an
      // alert and a menu draw in the system font. Reading through it would
      // send the label and drop the style.
      for (final Widget Function(Widget) wrapper in <Widget Function(Widget)>[
        (Widget child) => Flexible(child: child),
        (Widget child) => Expanded(child: child),
        (Widget child) => DefaultTextStyle(style: const TextStyle(), child: child),
      ]) {
        expect(readsThrough(wrapper).values, everyElement(isFalse));
      }
    });

    test('the tab bar reads through none of them, and says why', () {
      // The sixth describer, which #66's table left out. It keeps the narrow
      // answer on purpose: the native bar is given an `iconSize` resolved from
      // the theme and never from the icon's own box, so a SizedBox around a
      // tab icon is a size the painter honours and `UITabBarItem` cannot be
      // told. Widening this one would have *added* a silent drop rather than
      // removed one, which is the opposite of what the tranche is for.
      for (final Widget Function(Widget) wrapper in <Widget Function(Widget)>[
        (Widget child) => Center(child: child),
        (Widget child) => Padding(padding: const EdgeInsets.all(4), child: child),
        (Widget child) => SizedBox(width: 40, height: 40, child: child),
      ]) {
        expect(tabBarReadsThrough(wrapper), isFalse);
      }
      // A bare icon is described, so the three above are about the wrappers.
      expect(tabBarReadsThrough((Widget child) => child), isTrue);
    });

    test('the wrapper set stops at the edge of a button row', () {
      // The other place a describer is deliberately narrower. A Padding
      // *around* the row is decoration and comes off; a Padding around one of
      // the row's two parts is horizontal geometry, and the only horizontal
      // measurement a UIButton can be given is the one gap between its image
      // and its title. So the padded part is refused rather than arriving as
      // a gap the caller did not write — the same answer #67 gave the leading
      // SizedBox.
      const Widget row = Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[Icon(CupertinoIcons.home), SizedBox(width: 8), Text('Home')],
      );
      expect(
        NativeCupertinoButton.describe(
          const Padding(padding: EdgeInsets.all(4), child: row),
        ),
        const NativeButtonLabel.symbolAndTitle(
          symbol: kHouse,
          title: 'Home',
          symbolLeading: true,
          spacing: 8,
        ),
      );
      expect(
        NativeCupertinoButton.describe(
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(CupertinoIcons.home),
              SizedBox(width: 8),
              Padding(padding: EdgeInsets.all(4), child: Text('Home')),
            ],
          ),
        ),
        isNull,
      );
    });

    test('an empty child list is refused by the menu and the picker', () {
      // Two describers answer "nothing to describe" with null and two with an
      // empty description, and the split is now by reachability rather than by
      // accident (#68). A segmented control asserts it has at least two
      // children and a tab bar at least one item, so no caller can reach
      // either empty answer and neither was changed. A CupertinoPicker
      // asserts nothing about `children`, so its empty answer was reachable,
      // and a UIPickerView with no rows has nothing to select — so it now
      // refuses, which is the answer the menu already gave.
      expect(NativeMenuDescriber.describe(const <Widget>[]), isNull);
      expect(
        NativeCupertinoPicker.describeTitles(
          ListWheelChildListDelegate(children: const <Widget>[]),
        ),
        isNull,
      );
      expect(
        NativeCupertinoSegmentedControl.describeAll<int>(<int, Widget>{}, <int>{}),
        isEmpty,
        reason: 'unreachable: CupertinoSegmentedControl asserts children.length >= 2',
      );
      expect(
        NativeCupertinoTabBar.describe(const <BottomNavigationBarItem>[]),
        isEmpty,
        reason: 'unreachable: CupertinoTabBar asserts items.length > 0',
      );
      // The alert's answer is null, but for a reason of its own that happens
      // to coincide: a UIAlertController with no actions cannot be dismissed.
      expect(NativeAlertDescriber.describeDialog(const CupertinoAlertDialog()), isNull);
    });

    test('an icon beside a label is a button and nothing else', () {
      // Only the button describer has a Row case. A segment holds one or the
      // other, a menu row puts its image in its own slot rather than in the
      // label, and a picker row and an alert title are strings — so the same
      // Row is a native button and a Flutter everything-else. All five are
      // right about their own control; the point is that the shape is not
      // portable, and a caller moving a child between controls will see the
      // native path come and go.
      const Widget row = Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[Icon(CupertinoIcons.home), SizedBox(width: 8), Text('Home')],
      );
      expect(NativeCupertinoButton.describe(row), isNotNull);
      expect(NativeSegment.describe(row, enabled: true), isNull);
      expect(NativeMenuDescriber.describe(<Widget>[menuItem(row)]), isNull);
      expect(
        NativeCupertinoPicker.describeTitles(
          ListWheelChildListDelegate(children: const <Widget>[row]),
        ),
        isNull,
      );
      expect(
        NativeAlertDescriber.describeDialog(
          CupertinoAlertDialog(
            actions: <Widget>[CupertinoDialogAction(onPressed: () {}, child: row)],
          ),
        ),
        isNull,
      );
    });
  });
}
