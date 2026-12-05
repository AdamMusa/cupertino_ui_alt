// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// Holds this fork to upstream's public API, parameter defaults included.
///
/// This package's entire claim is that it is `package:cupertino_ui` with a
/// different renderer behind it. Upstream's own 1964 tests, which this package
/// runs unmodified, prove that the behaviour an app exercises still works.
/// They do not prove that the API is the same shape, and in particular they
/// say almost nothing about defaults: a default is only visible when a caller
/// omits the argument, and upstream's tests mostly pass arguments.
///
/// So there are two checks here, and they are deliberately different in kind.
///
/// The first is syntactic: every public declaration in `lib/src` is compared
/// against a baseline extracted from a pristine upstream 1.1.7, and any
/// difference fails unless `tool/api_parity.dart` records a reason for it.
///
/// The second is behavioural, and exists because the first one can be
/// satisfied by writing a reason. Where a divergence is allowed on the grounds
/// that it is *textually* different but *identically valued* — a default
/// hoisted into a named constant, say — this asserts the value, against
/// upstream's literal, at runtime. Without that, "the same Border, hoisted"
/// would be a claim nobody checks.
library;

import 'dart:io';

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/api_parity.dart' as parity;

void main() {
  group('API surface', () {
    test('matches upstream 1.1.7 except where a reason is recorded', () {
      final Directory baselineDir = Directory(parity.kBaselineDir);
      expect(
        baselineDir.existsSync(),
        isTrue,
        reason:
            '${parity.kBaselineDir} is missing. Regenerate it with '
            'tool/sync_upstream.sh 1.1.7 && dart tool/api_parity.dart '
            '--write-baseline 1.1.7',
      );

      final File baseline = baselineDir
          .listSync()
          .whereType<File>()
          .where((File f) => f.path.endsWith('.txt'))
          .reduce((File a, File b) => a.path.compareTo(b.path) >= 0 ? a : b);

      final Set<String> expected = baseline
          .readAsLinesSync()
          .where((String l) => l.isNotEmpty && !l.startsWith('#'))
          .toSet();
      final Set<String> actual = parity.extractSurface(Directory('lib/src')).toSet();

      expect(expected, isNotEmpty, reason: 'the baseline parsed to nothing');

      final List<String> unexplained =
          <String>[
            ...expected.difference(actual).map((String l) => '- $l'),
            ...actual.difference(expected).map((String l) => '+ $l'),
          ].where((String l) => !parity.kAllowedDivergences.containsKey(l.substring(2))).toList()
            ..sort();

      expect(
        unexplained,
        isEmpty,
        reason:
            'The public API diverged from upstream 1.1.7 without a recorded '
            'reason.\n"-" is upstream API this fork lost or changed; "+" is '
            'API this fork added.\nIf it is deliberate, add it to '
            'kAllowedDivergences in tool/api_parity.dart with the reason.',
      );
    });

    test('every recorded divergence still exists', () {
      // An allowance that no longer matches anything is worse than no
      // allowance: it reads as a live exemption while silently covering
      // nothing, so the next real divergence in that declaration would be
      // reported as new and someone would add a second entry beside the dead
      // one.
      final Set<String> actual = parity.extractSurface(Directory('lib/src')).toSet();
      final File baseline = Directory(parity.kBaselineDir)
          .listSync()
          .whereType<File>()
          .where((File f) => f.path.endsWith('.txt'))
          .reduce((File a, File b) => a.path.compareTo(b.path) >= 0 ? a : b);
      final Set<String> expected = baseline
          .readAsLinesSync()
          .where((String l) => l.isNotEmpty && !l.startsWith('#'))
          .toSet();

      final Set<String> divergent = <String>{
        ...expected.difference(actual),
        ...actual.difference(expected),
      };
      final List<String> stale = parity.kAllowedDivergences.keys
          .where((String k) => !divergent.contains(k))
          .toList();

      expect(stale, isEmpty, reason: 'These allowances no longer cover anything; delete them.');
    });
  });

  group('defaults that are textually different but must be identically valued', () {
    test('CupertinoTabBar.border is upstream\'s Border, hoisted', () {
      final CupertinoTabBar bar = _tabBar();
      // Upstream's literal, written out rather than referenced, so that this
      // compares against what upstream says and not against the constant this
      // fork hoisted.
      expect(
        bar.border,
        const Border(
          top: BorderSide(
            color: CupertinoDynamicColor.withBrightness(
              color: Color(0x4D000000),
              darkColor: Color(0x29000000),
            ),
            width: 0.0,
          ),
        ),
      );
    });

    test('CupertinoTabBar.height is upstream\'s 50, moved', () {
      // #82 moved this one out of bottom_tab_bar.dart as well, so that
      // CupertinoTabScaffold could compare a caller's height against it. Same
      // reasoning as the border above: upstream's literal, written out.
      expect(_tabBar().height, 50.0);
    });

    test('CupertinoModalPopupRoute.barrierColor still defaults to the modal barrier', () {
      final CupertinoModalPopupRoute<void> route = CupertinoModalPopupRoute<void>(
        builder: (BuildContext context) => const SizedBox.shrink(),
      );
      // The field became a getter so the route can go transparent while the
      // system dims behind its own modal. An ordinary route has not done that,
      // so it must still report exactly what upstream reported.
      expect(route.barrierColor, kCupertinoModalBarrierColor);
    });

    testWidgets('CupertinoDialogRoute.barrierColor still defaults to the modal barrier', (
      WidgetTester tester,
    ) async {
      // A real context, because the constructor reads CupertinoLocalizations
      // from it for the barrier's semantic label.
      late BuildContext hostContext;
      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (BuildContext context) {
              hostContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      final CupertinoDialogRoute<void> route = CupertinoDialogRoute<void>(
        context: hostContext,
        builder: (BuildContext context) => const SizedBox.shrink(),
      );
      expect(route.barrierColor, kCupertinoModalBarrierColor);
    });
  });
}

/// A tab bar left entirely at its defaults, which is the only way the default
/// border is observable.
CupertinoTabBar _tabBar() {
  // Not const: the constructor's own assert reads items.length, which this
  // SDK will not evaluate at compile time.
  return CupertinoTabBar(
    items: const <BottomNavigationBarItem>[
      BottomNavigationBarItem(icon: Icon(CupertinoIcons.circle)),
      BottomNavigationBarItem(icon: Icon(CupertinoIcons.square)),
    ],
  );
}

