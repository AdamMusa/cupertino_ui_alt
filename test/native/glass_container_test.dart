// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// CupertinoGlassContainer, which groups widgets onto one sheet of system glass
// -- UIGlassContainerEffect on iOS 26 and NSGlassEffectContainerView on
// macOS 26. #89.
//
// The native path is invisible here, as everywhere in `native/`: the backend is
// off under `flutter test`, so every widget below is the painted fallback and
// no glass exists in this process. What is still testable is everything that
// would break quietly.
//
// The first is that the two paths lay out identically. This widget is unusual
// in that the native panels are placed from *measured Flutter rects*, so the
// painted path and the glass path have to agree about where the children are
// down to the pixel -- not because it looks better, but because the measured
// rects are the only thing telling the system where to put the glass. If a
// painted panel were a different size than its glass counterpart, the glass
// would land in the wrong place on the platform that has it, and nothing on
// that platform would say so. So the tests below compare the widget against a
// bare Flex built the same way: the decoration must add nothing.
//
// The second is the wire mapping. `geometries` is what crosses the bridge, and
// a rect that arrived transposed or an enum that shifted by one would compile.
//
// The third is the version gate. The control claims iOS 26 and macOS 26, and
// those two numbers are what keep a glass view of a class the running system
// has never heard of from being embedded as a blank box.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_glass_container.dart';
import 'package:cupertino_ui_alt/src/native/generated/cupertino_native.g.dart';
import 'package:flutter_test/flutter_test.dart';

/// Three children of known, different sizes, so that a transposed or shared
/// rect shows up as a wrong number rather than a coincidence.
const List<Widget> _children = <Widget>[
  SizedBox(width: 40.0, height: 30.0),
  SizedBox(width: 60.0, height: 20.0),
  SizedBox(width: 10.0, height: 50.0),
];

Future<Size> _sizeOf(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(CupertinoApp(home: Center(child: widget)));
  await tester.pump();
  return tester.getSize(find.byWidget(widget));
}

void main() {
  group('the painted path lays out exactly like the glass path would', () {
    testWidgets('a cluster is the size of the plain flex behind it', (WidgetTester tester) async {
      const CupertinoGlassContainer glass = CupertinoGlassContainer(
        childSpacing: 12.0,
        panelPadding: EdgeInsets.all(6.0),
        children: _children,
      );
      final Size glassSize = await _sizeOf(tester, glass);

      // The same layout with no panel at all. 40 + 60 + 10 of child across,
      // plus 6 either side of each of the three, plus two 12-point gaps:
      // 110 + 36 + 24. Down, the tallest child plus its own 6 either side.
      const Widget plain = Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 12.0,
        children: <Widget>[
          Padding(padding: EdgeInsets.all(6.0), child: SizedBox(width: 40.0, height: 30.0)),
          Padding(padding: EdgeInsets.all(6.0), child: SizedBox(width: 60.0, height: 20.0)),
          Padding(padding: EdgeInsets.all(6.0), child: SizedBox(width: 10.0, height: 50.0)),
        ],
      );
      final Size plainSize = await _sizeOf(tester, plain);

      expect(glassSize, plainSize);
      expect(glassSize, const Size(170.0, 62.0));
    });

    testWidgets('the decoration adds nothing to a child', (WidgetTester tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: CupertinoGlassContainer(
              children: <Widget>[SizedBox(width: 40.0, height: 30.0)],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.getSize(find.byType(CupertinoGlassContainer)), const Size(40.0, 30.0));
    });

    testWidgets('panelPadding grows the panel, not the child', (WidgetTester tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: CupertinoGlassContainer(
              panelPadding: EdgeInsets.symmetric(horizontal: 14.0, vertical: 7.0),
              children: <Widget>[SizedBox(width: 40.0, height: 30.0, child: Placeholder())],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.getSize(find.byType(CupertinoGlassContainer)), const Size(68.0, 44.0));
      expect(tester.getSize(find.byType(Placeholder)), const Size(40.0, 30.0));
    });

    testWidgets('a vertical cluster stacks', (WidgetTester tester) async {
      const CupertinoGlassContainer glass = CupertinoGlassContainer(
        direction: Axis.vertical,
        childSpacing: 4.0,
        children: _children,
      );
      // Widest child across, the three heights plus two gaps down.
      expect(await _sizeOf(tester, glass), const Size(60.0, 108.0));
    });

    testWidgets('childSpacing is the gap and spacing is not', (WidgetTester tester) async {
      // spacing is a merge threshold on the native side and must not show up
      // in the layout at all -- a cluster whose spacing changed but whose
      // childSpacing did not is the same size.
      const CupertinoGlassContainer tight = CupertinoGlassContainer(children: _children);
      const CupertinoGlassContainer merging = CupertinoGlassContainer(
        spacing: 90.0,
        children: _children,
      );
      expect(await _sizeOf(tester, tight), await _sizeOf(tester, merging));
    });
  });

  group('the painted panel', () {
    testWidgets('is one rounded fill per child, at the asked-for radius',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: CupertinoGlassContainer(cornerRadius: 22.0, children: _children),
          ),
        ),
      );
      await tester.pump();
      final Iterable<DecoratedBox> panels = tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(CupertinoGlassContainer),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(panels.length, _children.length);
      for (final DecoratedBox panel in panels) {
        final BoxDecoration decoration = panel.decoration as BoxDecoration;
        expect(decoration.borderRadius, BorderRadius.circular(22.0));
        expect(decoration.color, CupertinoColors.tertiarySystemFill);
      }
    });

    testWidgets('an empty cluster paints no panel', (WidgetTester tester) async {
      await tester.pumpWidget(
        const CupertinoApp(home: Center(child: CupertinoGlassContainer(children: <Widget>[]))),
      );
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(CupertinoGlassContainer),
          matching: find.byType(DecoratedBox),
        ),
        findsNothing,
      );
      expect(tester.getSize(find.byType(CupertinoGlassContainer)), Size.zero);
    });

    testWidgets('the children are still the children', (WidgetTester tester) async {
      // A panel is decoration. It must not take the child's place in the
      // semantics tree or swallow its taps.
      int taps = 0;
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: CupertinoGlassContainer(
              panelPadding: const EdgeInsets.all(8.0),
              children: <Widget>[
                CupertinoButton(onPressed: () => taps += 1, child: const Text('Shutter')),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Shutter'));
      expect(taps, 1);
    });
  });

  group('what crosses the bridge', () {
    test('a rect becomes a panel without transposing', () {
      final List<GlassPanelGeometry> panels = NativeCupertinoGlassContainer.geometries(
        <Rect>[const Rect.fromLTWH(3.0, 5.0, 7.0, 11.0)],
        22.0,
      );
      expect(panels.length, 1);
      expect(panels.single.x, 3.0);
      expect(panels.single.y, 5.0);
      expect(panels.single.width, 7.0);
      expect(panels.single.height, 11.0);
      expect(panels.single.cornerRadius, 22.0);
    });

    test('the panels keep the order of the rects', () {
      final List<GlassPanelGeometry> panels = NativeCupertinoGlassContainer.geometries(
        <Rect>[
          const Rect.fromLTWH(0.0, 0.0, 1.0, 1.0),
          const Rect.fromLTWH(10.0, 0.0, 1.0, 1.0),
          const Rect.fromLTWH(20.0, 0.0, 1.0, 1.0),
        ],
        8.0,
      );
      expect(panels.map((GlassPanelGeometry p) => p.x).toList(), <double>[0.0, 10.0, 20.0]);
    });

    test('no rects means no panels, which is the first frame', () {
      expect(NativeCupertinoGlassContainer.geometries(const <Rect>[], 8.0), isEmpty);
    });

    test('the two style enums name the same two cases in the same order', () {
      expect(
        NativeCupertinoGlassContainer.wireStyle(CupertinoGlassStyle.regular),
        NativeGlassStyle.regular,
      );
      expect(
        NativeCupertinoGlassContainer.wireStyle(CupertinoGlassStyle.clear),
        NativeGlassStyle.clear,
      );
      expect(CupertinoGlassStyle.values.length, NativeGlassStyle.values.length);
      expect(
        CupertinoGlassStyle.values.map((CupertinoGlassStyle s) => s.name).toList(),
        NativeGlassStyle.values.map((NativeGlassStyle s) => s.name).toList(),
      );
    });
  });

  group('the version gate', () {
    test('the control needs iOS 26 and macOS 26', () {
      // The two classes are new in those releases and there is no older one to
      // degrade to, so these numbers are what stop an empty platform view
      // being embedded. The native factories are registered inside matching
      // `#available` blocks.
      expect(CupertinoNativeControl.glassContainer.minimumIOS, const CupertinoOSVersion(26));
      expect(CupertinoNativeControl.glassContainer.minimumMacOS, const CupertinoOSVersion(26));
    });

    test('the view type matches the one both plugins register', () {
      expect(
        CupertinoNativeControl.glassContainer.viewType,
        'cupertino_ui_alt/glass_container',
      );
    });

    testWidgets('the backend is off in this suite, so these are painted panels',
        (WidgetTester tester) async {
      expect(CupertinoNativeBackend.isAvailable, isFalse);
      await tester.pumpWidget(
        const CupertinoApp(home: Center(child: CupertinoGlassContainer(children: _children))),
      );
      await tester.pump();
      expect(find.byType(CupertinoGlassContainer), findsOneWidget);
      // No stack and no notifier on the painted path: there is nothing to
      // measure, so the machinery that measures is not built either.
      expect(
        find.descendant(
          of: find.byType(CupertinoGlassContainer),
          matching: find.byType(SizeChangedLayoutNotifier),
        ),
        findsNothing,
      );
    });
  });

  group('the default radius', () {
    test('is the one NSGlassEffectView itself defaults to', () {
      // Measured from a freshly constructed NSGlassEffectView on macOS 27.0.1;
      // Apple documents it nowhere. A panel that left it alone would be
      // rounded by 8 whatever the caller asked for, which is why the native
      // side always writes it.
      expect(kCupertinoGlassPanelCornerRadius, 8.0);
    });

    testWidgets('is what a cluster uses when nothing is asked',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: CupertinoGlassContainer(
              children: <Widget>[SizedBox(width: 10.0, height: 10.0)],
            ),
          ),
        ),
      );
      await tester.pump();
      final DecoratedBox panel = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(CupertinoGlassContainer),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(
        (panel.decoration as BoxDecoration).borderRadius,
        BorderRadius.circular(kCupertinoGlassPanelCornerRadius),
      );
    });
  });

  group('distances cannot be negative', () {
    // Through variables, so the constructor is not const at the call site: a
    // const one evaluates its asserts at compile time and the test would be an
    // analyzer error instead of a thrown assertion.
    const double negative = -1.0;

    test('spacing', () {
      expect(
        () => CupertinoGlassContainer(spacing: negative, children: const <Widget>[]),
        throwsAssertionError,
      );
    });

    test('childSpacing', () {
      expect(
        () => CupertinoGlassContainer(childSpacing: negative, children: const <Widget>[]),
        throwsAssertionError,
      );
    });

    test('cornerRadius', () {
      expect(
        () => CupertinoGlassContainer(cornerRadius: negative, children: const <Widget>[]),
        throwsAssertionError,
      );
    });
  });
}
