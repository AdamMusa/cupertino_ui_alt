// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// The three framework views of #52: CupertinoWebView, CupertinoMapView and
// CupertinoPhotoPicker.
//
// Two things here are not tested anywhere else in this package, and both come
// from these widgets having no composed form.
//
// The first is the box. Every other native control in this package is laid out
// by the Flutter widget it falls back to -- NativeMeasuredView puts that widget
// under the platform view at zero opacity precisely so the fallback fixes the
// size. These two have no fallback to measure, so the box is whatever the
// parent gives them, and an unbounded parent is a caller error rather than a
// layout to be salvaged. The widgets assert, and the assert is the API: it is
// the only thing standing between a caller and a web view that lays out at
// zero height and looks broken for a reason nothing on screen explains.
//
// The second is that the value types carry the range checks. A latitude of 91
// or a NaN span makes MKMapView raise NSInvalidArgumentException, which cannot
// be caught from Swift -- the process is gone. So the assert in the Dart
// constructor is not a convenience, it is the only place that failure can be
// turned into something a developer can read.
//
// Under `flutter test` the native backend is off (see native_backend.dart), so
// what these tests see is the no-platform-view path throughout: the two
// placeholders, and a photo picker that answers null.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps [widget] and answers the first exception it threw.
///
/// Collecting through [FlutterError.onError] rather than through
/// `tester.takeException`, because these pumps throw **twice** and
/// `takeException` cannot reach past the first. The box asserts fire *during
/// layout*, from inside a [LayoutBuilder] builder, so the failing builder is
/// replaced by an `ErrorWidget` -- which is then asked to lay itself out in
/// the same unbounded box, and throws in turn. The binding keeps one pending
/// exception and folds the rest into a summary, so `takeException` answers
/// "Multiple exceptions (2) were detected" and the assert being tested is no
/// longer in it. Taking the handler over for the duration of the pump keeps
/// both, in order, as the objects they are.
Future<Object?> pumpExpectingThrow(WidgetTester tester, Widget widget) async {
  final List<Object> thrown = <Object>[];
  final void Function(FlutterErrorDetails)? previous = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) => thrown.add(details.exception);
  try {
    await tester.pumpWidget(widget);
  } finally {
    FlutterError.onError = previous;
  }
  // The tree is left holding an ErrorWidget, which throws again when the test
  // tears down and pumps an empty tree over it. Replacing the tree here, with
  // the handler still ours, keeps that out of the next test's results.
  FlutterError.onError = (FlutterErrorDetails details) {};
  try {
    await tester.pumpWidget(const SizedBox.shrink());
  } finally {
    FlutterError.onError = previous;
  }
  return thrown.isEmpty ? null : thrown.first;
}

/// A region somewhere harmless, for the tests that are not about the region.
const CupertinoMapRegion _somewhere = CupertinoMapRegion(
  center: CupertinoMapCoordinate(latitude: 37.3349, longitude: -122.0090),
  latitudeSpan: 0.02,
  longitudeSpan: 0.02,
);

void main() {
  group('CupertinoWebView', () {
    testWidgets('shows the placeholder where there is no WKWebView', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: SizedBox(
            width: 300,
            height: 400,
            child: CupertinoWebView(url: Uri.parse('https://flutter.dev/')),
          ),
        ),
      );

      // The native backend is off under `flutter test`, so this is the
      // fallback path -- and unlike every other control here, the fallback is
      // an explanation rather than an imitation. A painted web view is not a
      // thing that can exist.
      expect(find.text('No Web View'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the placeholder fits a small box without overflowing', (
      WidgetTester tester,
    ) async {
      // 300x200 is smaller than the placeholder's natural height, which is why
      // it is the case worth pinning: a web view in a list row is a real
      // layout, and an overflow stripe there would be this package's bug and
      // not the caller's.
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 300,
              height: 200,
              child: CupertinoWebView(url: Uri.parse('https://flutter.dev/')),
            ),
          ),
        ),
      );

      expect(find.text('No Web View'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('asserts rather than collapsing in an unbounded box', (
      WidgetTester tester,
    ) async {
      final Object? thrown = await pumpExpectingThrow(
        tester,
        CupertinoApp(
          home: Column(
            children: <Widget>[CupertinoWebView(url: Uri.parse('https://flutter.dev/'))],
          ),
        ),
      );

      expect(
        thrown,
        isAssertionError.having(
          (AssertionError error) => error.message.toString(),
          'message',
          contains('CupertinoWebView was given BoxConstraints'),
        ),
      );
    });

    testWidgets('asserts on a relative URL', (WidgetTester tester) async {
      // The URL crosses as a string and is resolved by `URL(string:)`, which
      // has nothing to resolve a relative reference against. Caught here
      // because the alternative is a load that fails at runtime with a message
      // about the URL being malformed rather than relative.
      final Object? thrown = await pumpExpectingThrow(
        tester,
        CupertinoApp(
          home: SizedBox(
            width: 300,
            height: 400,
            child: CupertinoWebView(url: Uri.parse('/docs/get-started')),
          ),
        ),
      );

      expect(
        thrown,
        isAssertionError.having(
          (AssertionError error) => error.message.toString(),
          'message',
          contains('relative URL'),
        ),
      );
    });

    testWidgets('the html constructor carries html and no url', (WidgetTester tester) async {
      const CupertinoWebView view = CupertinoWebView.html(html: '<p>Hello</p>');
      expect(view.html, '<p>Hello</p>');
      expect(view.url, isNull);

      await tester.pumpWidget(
        const CupertinoApp(
          home: SizedBox(width: 300, height: 400, child: view),
        ),
      );
      // No relative-URL assert for this form: there is no URL to be relative.
      expect(tester.takeException(), isNull);
      expect(find.text('No Web View'), findsOneWidget);
    });

    test('a detached controller reports so, and moves nowhere', () async {
      final CupertinoWebViewController controller = CupertinoWebViewController();
      expect(controller.isAttached, isFalse);

      // goBack and goForward answer false rather than throwing: "could not go
      // back" is a true answer for a controller with no page, and a caller
      // driving a back button wants a bool, not a try/catch.
      expect(await controller.goBack(), isFalse);
      expect(await controller.goForward(), isFalse);

      // reload and stopLoading do nothing, for the same reason: there is
      // nothing to reload and nothing to stop.
      await expectLater(controller.reload(), completes);
      await expectLater(controller.stopLoading(), completes);
    });

    test('evaluateJavaScript throws when detached, rather than answering null', () async {
      // The one method that cannot answer harmlessly. Null is already a
      // meaningful result -- JavaScript `null`, `undefined` and a statement
      // with no value all arrive as null -- so answering null for "there was
      // no page" would collapse a programming error into a legitimate value.
      final CupertinoWebViewController controller = CupertinoWebViewController();
      expect(
        () => controller.evaluateJavaScript('1 + 1'),
        throwsA(
          isStateError.having(
            (StateError error) => error.message,
            'message',
            contains('no web view attached'),
          ),
        ),
      );
    });
  });

  group('CupertinoMapView', () {
    testWidgets('shows the placeholder where there is no MKMapView', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: SizedBox(
            width: 300,
            height: 300,
            child: CupertinoMapView(region: _somewhere),
          ),
        ),
      );

      expect(find.textContaining('No map here.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('asserts rather than collapsing in an unbounded box', (
      WidgetTester tester,
    ) async {
      final Object? thrown = await pumpExpectingThrow(
        tester,
        const CupertinoApp(
          home: Column(
            children: <Widget>[CupertinoMapView(region: _somewhere)],
          ),
        ),
      );

      expect(
        thrown,
        isAssertionError.having(
          (AssertionError error) => error.message.toString(),
          'message',
          contains('CupertinoMapView'),
        ),
      );
    });

    test('a coordinate has to be on the globe', () {
      expect(
        () => CupertinoMapCoordinate(latitude: 91, longitude: 0),
        throwsAssertionError,
      );
      expect(
        () => CupertinoMapCoordinate(latitude: -91, longitude: 0),
        throwsAssertionError,
      );
      expect(
        () => CupertinoMapCoordinate(latitude: 0, longitude: 181),
        throwsAssertionError,
      );
      expect(
        () => CupertinoMapCoordinate(latitude: 0, longitude: -181),
        throwsAssertionError,
      );

      // NaN is the case the range check exists for as much as 91 is. It fails
      // every comparison, so `>= -90 && <= 90` rejects it without a special
      // branch -- and an uncaught NaN is the one that reaches MapKit and takes
      // the process down.
      expect(
        () => CupertinoMapCoordinate(latitude: double.nan, longitude: 0),
        throwsAssertionError,
      );
      expect(
        () => CupertinoMapCoordinate(latitude: 0, longitude: double.nan),
        throwsAssertionError,
      );

      // The poles and the antimeridian are in range, not out of it.
      expect(const CupertinoMapCoordinate(latitude: 90, longitude: 180).latitude, 90);
      expect(const CupertinoMapCoordinate(latitude: -90, longitude: -180).longitude, -180);
    });

    test('a span has to fit the globe', () {
      expect(
        () => CupertinoMapRegion(
          center: const CupertinoMapCoordinate(latitude: 0, longitude: 0),
          latitudeSpan: 181,
          longitudeSpan: 1,
        ),
        throwsAssertionError,
      );
      expect(
        () => CupertinoMapRegion(
          center: const CupertinoMapCoordinate(latitude: 0, longitude: 0),
          latitudeSpan: 1,
          longitudeSpan: 361,
        ),
        throwsAssertionError,
      );
      expect(
        () => CupertinoMapRegion(
          center: const CupertinoMapCoordinate(latitude: 0, longitude: 0),
          latitudeSpan: -1,
          longitudeSpan: 1,
        ),
        throwsAssertionError,
      );
      expect(
        () => CupertinoMapRegion(
          center: const CupertinoMapCoordinate(latitude: 0, longitude: 0),
          latitudeSpan: double.nan,
          longitudeSpan: 1,
        ),
        throwsAssertionError,
      );

      // Zero is allowed and is not degenerate: MapKit reads it as "as close in
      // as this view can go", which is a region a caller may legitimately
      // ask for.
      expect(
        const CupertinoMapRegion(
          center: CupertinoMapCoordinate(latitude: 0, longitude: 0),
          latitudeSpan: 0,
          longitudeSpan: 0,
        ).latitudeSpan,
        0,
      );
      // So is the whole globe.
      expect(
        const CupertinoMapRegion(
          center: CupertinoMapCoordinate(latitude: 0, longitude: 0),
          latitudeSpan: 180,
          longitudeSpan: 360,
        ).longitudeSpan,
        360,
      );
    });

    test('a coordinate and a region compare by value', () {
      // They are pushed on every rebuild and the push is skipped when nothing
      // changed, so value equality is what stops a rebuild that touched some
      // other property from throwing the user's scroll position away.
      const CupertinoMapCoordinate a = CupertinoMapCoordinate(
        latitude: 37.3349,
        longitude: -122.0090,
      );
      const CupertinoMapCoordinate b = CupertinoMapCoordinate(
        latitude: 37.3349,
        longitude: -122.0090,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(
        a,
        isNot(const CupertinoMapCoordinate(latitude: 37.3349, longitude: -122.0091)),
      );
      expect(_somewhere, equals(_somewhere));
    });

    testWidgets('annotations ride along without a map to put them on', (
      WidgetTester tester,
    ) async {
      // The placeholder path has nowhere to draw a pin, and that is the point:
      // passing annotations where there is no MKMapView is not an error, it is
      // an app running on Android.
      await tester.pumpWidget(
        const CupertinoApp(
          home: SizedBox(
            width: 300,
            height: 300,
            child: CupertinoMapView(
              region: _somewhere,
              mapType: CupertinoMapType.hybrid,
              annotations: <CupertinoMapAnnotation>[
                CupertinoMapAnnotation(
                  id: 'one',
                  coordinate: CupertinoMapCoordinate(latitude: 37.3349, longitude: -122.0090),
                  title: 'Apple Park',
                  subtitle: 'Cupertino',
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.textContaining('No map here.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('CupertinoPhotoPicker', () {
    testWidgets('is unavailable, and picks nothing, under flutter test', (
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

      expect(CupertinoPhotoPicker.isAvailable(captured), isFalse);

      // Null is "there was no picker here", which is a different answer from
      // the empty list the user cancelling gives. A caller that cannot tell
      // them apart shows "no photos selected" on a platform where it never
      // offered to select any.
      expect(await CupertinoPhotoPicker.pick(captured), isNull);
      expect(
        await CupertinoPhotoPicker.pick(
          captured,
          selectionLimit: 5,
          filters: <CupertinoPhotoFilter>[CupertinoPhotoFilter.images],
        ),
        isNull,
      );
      expect(await CupertinoPhotoPicker.pick(null), isNull);
    });

    test('a negative selection limit asserts', () async {
      // Zero is meaningful -- it is "no limit" -- so it cannot double as the
      // rejected value, and a negative limit has no reading at all.
      expect(() => CupertinoPhotoPicker.pick(null, selectionLimit: -1), throwsAssertionError);
    });

    test('dismiss is safe when no picker is up', () async {
      // Including before any picker has ever been presented, which is the
      // state a dispose() in a widget that never opened one runs in.
      await expectLater(CupertinoPhotoPicker.dismiss(), completes);
      await expectLater(CupertinoPhotoPicker.dismiss(), completes);
    });
  });
}
