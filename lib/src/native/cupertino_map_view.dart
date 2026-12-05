// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../colors.dart';
import 'backends/native_map_view.dart';
import 'native_backend.dart';
import 'native_control.dart';

/// The ends of the two coordinate axes, in degrees.
///
/// Not a style choice and not a clamp for tidiness: `-[MKMapView
/// setRegion:animated:]` raises `NSInvalidArgumentException` for a region
/// outside these, and an Objective-C exception cannot be caught from Swift, so
/// the whole process dies. Measured on both platforms — `setRegion` with a
/// centre of 91, 0 terminates with `Invalid Region <center:+91.00000000,
/// +0.00000000 span:+1.00000000, +1.00000000>` on macOS 26 and on iOS 27, and
/// so does a NaN in any of the four numbers. These asserts are what turns that
/// crash into a Flutter error naming the field.
const double _kMinLatitude = -90.0;
const double _kMaxLatitude = 90.0;
const double _kMinLongitude = -180.0;
const double _kMaxLongitude = 180.0;

/// The widest span `setRegion` accepts, measured the same way.
///
/// 180 by 360 is the whole world and is accepted; 181 by 360 and 180 by 361
/// both raise `Invalid Region`. A negative span raises it too. Zero does not —
/// see [CupertinoMapRegion.latitudeSpan].
const double _kMaxLatitudeSpan = 180.0;
const double _kMaxLongitudeSpan = 360.0;

/// The placeholder's metrics, where there is no `MKMapView` to embed.
///
/// This package's own numbers, not MapKit's: there is nothing to measure them
/// off, because the thing being stood in for is Apple's tile renderer. They
/// only have to make [_MapUnavailable] legible at the sizes a map is given.
const double _kPlaceholderPadding = 16.0;
const double _kPlaceholderBorderWidth = 1.0;
const double _kPlaceholderTextSize = 13.0;

/// Which of MapKit's map types a [CupertinoMapView] draws.
///
/// `MKMapType`, less the four cases that are not in this widget's scope. The
/// two flyover types are a camera mode rather than a map type and this widget
/// has no camera; `mutedStandard` exists to put a developer's own overlays on
/// a quietened map, and overlays are not in scope either. See
/// [CupertinoMapView] for what to use when they are.
enum CupertinoMapType {
  /// Streets, labels and the rendering Maps itself uses. `MKMapType.standard`,
  /// which is also `MKMapView.mapType`'s own default: a fresh instance reports
  /// `rawValue` 0 on both iOS 27 and macOS 26.
  standard,

  /// Satellite imagery, with no labels or roads over it.
  /// `MKMapType.satellite`.
  satellite,

  /// Satellite imagery with the standard map's labels and roads drawn over it.
  /// `MKMapType.hybrid`.
  hybrid,
}

/// A point on the map, in degrees. `CLLocationCoordinate2D`.
@immutable
class CupertinoMapCoordinate {
  /// Creates a coordinate at [latitude] and [longitude].
  ///
  /// Both are asserted to be in range, and the range check also catches a
  /// `NaN` — every comparison against a `NaN` is false, so a `NaN` fails the
  /// assert rather than slipping through it. See [_kMinLatitude] for why that
  /// matters more here than it would for most values: an out-of-range
  /// coordinate does not make MapKit draw the wrong thing, it terminates the
  /// app.
  const CupertinoMapCoordinate({required this.latitude, required this.longitude})
    : assert(
        latitude >= _kMinLatitude && latitude <= _kMaxLatitude,
        'A latitude has to be a number from -90 to 90. MKMapView raises '
        'NSInvalidArgumentException for anything else, including NaN, and that '
        'exception cannot be caught from Swift.',
      ),
      assert(
        longitude >= _kMinLongitude && longitude <= _kMaxLongitude,
        'A longitude has to be a number from -180 to 180. MKMapView raises '
        'NSInvalidArgumentException for anything else, including NaN, and that '
        'exception cannot be caught from Swift.',
      );

  /// Degrees north of the equator, from -90 to 90.
  final double latitude;

  /// Degrees east of the prime meridian, from -180 to 180.
  final double longitude;

  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is CupertinoMapCoordinate &&
        other.latitude == latitude &&
        other.longitude == longitude;
  }

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'CupertinoMapCoordinate($latitude, $longitude)';
}

/// What the map is looking at: a centre, and how much of the world is in view.
///
/// `MKCoordinateRegion`. A span in degrees rather than a zoom level, because
/// that is what MapKit has — a zoom level is a tile-server idea, MapKit has
/// never had one, and a conversion invented here would be this package's
/// arithmetic wearing a system metric's name.
///
/// ## The span you ask for is not the span you get
///
/// MapKit widens one of the two deltas so the region matches the view's aspect
/// ratio, and it does that silently. Measured: a 0.05 by 0.05 region on a
/// 400 by 400 `MKMapView` comes back as 0.05 by 0.0629 on macOS 26, and as
/// 0.02 by 0.0321 for a 0.02 by 0.02 region on iOS 27. So the region
/// [CupertinoMapView.onRegionChanged] reports will not equal the one you
/// pushed, even when nothing has moved, and a caller that stores what it is
/// given and passes it back down is storing MapKit's adjusted region rather
/// than its own. That is not a bug in either direction; it is what
/// `MKCoordinateRegion` means for a box that is not square.
@immutable
class CupertinoMapRegion {
  /// Creates a region centred on [center], [latitudeSpan] degrees tall and
  /// [longitudeSpan] degrees wide.
  const CupertinoMapRegion({
    required this.center,
    required this.latitudeSpan,
    required this.longitudeSpan,
  }) : assert(
         latitudeSpan >= 0.0 && latitudeSpan <= _kMaxLatitudeSpan,
         'A latitude span has to be a number from 0 to 180. MKMapView raises '
         'NSInvalidArgumentException for a wider or a negative span, and for '
         'NaN.',
       ),
       assert(
         longitudeSpan >= 0.0 && longitudeSpan <= _kMaxLongitudeSpan,
         'A longitude span has to be a number from 0 to 360. MKMapView raises '
         'NSInvalidArgumentException for a wider or a negative span, and for '
         'NaN.',
       );

  /// The point in the middle of the view. `MKCoordinateRegion.center`.
  final CupertinoMapCoordinate center;

  /// How many degrees of latitude are in view.
  /// `MKCoordinateSpan.latitudeDelta`.
  ///
  /// Zero is allowed and is not a degenerate region: MapKit treats it as "as
  /// close as you can get" and clamps it to the closest zoom the view can
  /// show. Measured at 0.000213 degrees of latitude by 0.000268 of longitude
  /// on a 400 by 400 view, identically on iOS 27 and macOS 26 — so the clamp
  /// depends on the box, not on the number you sent.
  final double latitudeSpan;

  /// How many degrees of longitude are in view.
  /// `MKCoordinateSpan.longitudeDelta`.
  final double longitudeSpan;

  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is CupertinoMapRegion &&
        other.center == center &&
        other.latitudeSpan == latitudeSpan &&
        other.longitudeSpan == longitudeSpan;
  }

  @override
  int get hashCode => Object.hash(center, latitudeSpan, longitudeSpan);

  @override
  String toString() {
    return 'CupertinoMapRegion(center: $center, span: '
        '$latitudeSpan x $longitudeSpan)';
  }
}

/// One pin on a [CupertinoMapView]. `MKPointAnnotation`.
///
/// The pin is MapKit's own — an `MKMarkerAnnotationView` on both current
/// systems, with the system's drop animation, its callout and its clustering
/// behaviour. This widget supplies the point and the words and nothing else;
/// a custom annotation view is out of scope, and
/// [CupertinoMapView] names what to use instead.
@immutable
class CupertinoMapAnnotation {
  /// Creates a pin at [coordinate], identified by [id].
  const CupertinoMapAnnotation({
    required this.id,
    required this.coordinate,
    this.title,
    this.subtitle,
  });

  /// Your own identifier for this pin, which comes back from
  /// [CupertinoMapView.onAnnotationTapped].
  ///
  /// It is also how a rebuild's annotations are matched against the ones
  /// already on the map, so it has to be stable across rebuilds and unique
  /// within one [CupertinoMapView.annotations] list. An id that changes every
  /// frame is a pin removed and added every frame, which is the dropping
  /// animation this widget goes out of its way to avoid.
  final String id;

  /// Where the pin sits. `MKPointAnnotation.coordinate`.
  final CupertinoMapCoordinate coordinate;

  /// The first line of the pin's callout. `MKPointAnnotation.title`.
  ///
  /// Null is a pin with no callout to open, which is MapKit's behaviour for an
  /// annotation with no title rather than anything this package arranges.
  final String? title;

  /// The second line of the callout. `MKPointAnnotation.subtitle`, which
  /// MapKit only shows when there is a [title] above it.
  final String? subtitle;

  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is CupertinoMapAnnotation &&
        other.id == id &&
        other.coordinate == coordinate &&
        other.title == title &&
        other.subtitle == subtitle;
  }

  @override
  int get hashCode => Object.hash(id, coordinate, title, subtitle);

  @override
  String toString() => 'CupertinoMapAnnotation($id at $coordinate)';
}

/// A real `MKMapView`: Apple's map, with Apple's tiles, labels and gestures.
///
/// ```dart
/// CupertinoMapView(
///   region: const CupertinoMapRegion(
///     center: CupertinoMapCoordinate(latitude: 51.5007, longitude: -0.1246),
///     latitudeSpan: 0.02,
///     longitudeSpan: 0.02,
///   ),
///   annotations: const <CupertinoMapAnnotation>[
///     CupertinoMapAnnotation(
///       id: 'big-ben',
///       coordinate: CupertinoMapCoordinate(latitude: 51.5007, longitude: -0.1246),
///       title: 'Big Ben',
///     ),
///   ],
///   onRegionChanged: (CupertinoMapRegion region) => _region = region,
/// )
/// ```
///
/// ## This is a small map on purpose
///
/// A centre and a span, one of three map types, point annotations with a title
/// and a subtitle, show-the-user, the three gesture switches, the compass and
/// the scale. That is the whole surface, and it is the whole surface
/// deliberately: it exists so that an app already using this package can drop
/// a map into a screen without taking another dependency.
///
/// **It is not a substitute for a maps package.** Overlays, polylines and
/// polygons, annotation clustering, custom annotation views, camera and
/// heading animation, directions and route rendering, and anything else in
/// MapKit are not here and are not planned. For those, use
/// [`apple_maps_flutter`](https://pub.dev/packages/apple_maps_flutter), which
/// wraps far more of `MKMapView` than this does — it is third-party and less
/// actively maintained than flutter.dev's own plugins, which is worth knowing
/// before you depend on it, but it is the package that covers this ground.
///
/// ## The box
///
/// Alone among the controls here, this widget has no size of its own and no
/// Flutter-painted form to take one from. `MKMapView.intrinsicContentSize` is
/// `(-1, -1)` — `noIntrinsicMetric` in both directions, measured on iOS 27 and
/// macOS 26 — so a map is whatever box it is given, exactly like an [Image]
/// with no dimensions.
///
/// **It needs a bounded box, and it asserts rather than collapsing in one.** A
/// map in a scrolling [Column] has unbounded height and there is no sensible
/// height for this widget to invent, so it says so instead of laying out at
/// zero and looking like a bug. Give it an [Expanded], a [SizedBox], an
/// [AspectRatio] or a [Positioned.fill].
///
/// ## On macOS, the sandbox will stop the tiles arriving
///
/// **A sandboxed macOS app needs the `com.apple.security.network.client`
/// entitlement.** Map tiles come over the network, so without it the view is
/// there and sized and holds its annotations, but draws no map. A Flutter
/// macOS app is sandboxed by default and the template does not include this
/// entitlement, so this is the common case; add it to
/// `macos/Runner/DebugProfile.entitlements` and
/// `macos/Runner/Release.entitlements`. [CupertinoWebView] needs the same
/// entitlement, and fails more confusingly without it — see its class doc.
///
/// ## Where there is no `MKMapView`
///
/// There is no composed form, and there is not going to be one: a map is
/// Apple's tile data, drawn by Apple's renderer, and a package cannot paint
/// it. Anything this package drew instead would be a picture of a map, which
/// is worse than nothing because it would look like it worked.
///
/// So under `flutter test`, on Android, on the web, on Linux and Windows, and
/// inside a [CupertinoNativeRendering] scope set to
/// [CupertinoNativeRenderingMode.never], this widget fills its box with a
/// bordered placeholder that says in so many words that there is no map here.
/// It does not throw and it does not log: a widget test that pumps a screen
/// containing a map gets a laid-out, measurable box, the same size the map
/// would have had. What it does not get is a map, and the placeholder is there
/// so that nobody mistakes which of those two they are looking at.
///
/// [onRegionChanged] and [onAnnotationTapped] are never called in that state,
/// because nothing has moved and there is nothing to tap.
///
/// ## Showing the user
///
/// [showsUserLocation] defaults to false, and that default is the whole
/// reason the property is worth a paragraph: **setting it true is what makes
/// MapKit ask for location permission.** The prompt comes from Core Location,
/// through MapKit, the first time the map wants a fix.
///
/// An app that sets it therefore needs the usage description in its
/// `Info.plist` — `NSLocationWhenInUseUsageDescription` on iOS, and the same
/// key plus the location entitlement for a sandboxed Mac app. Without it iOS
/// does not show a prompt at all; it logs and refuses, and the blue dot simply
/// never appears.
///
/// **This package neither requests authorisation nor reports it.** There is no
/// `onAuthorisationChanged` here and no permission request to call, because a
/// half-answer would be worse than none: an app that needs to know whether it
/// has location, ask for it, or react to the user revoking it needs
/// `CLLocationManager`, which means a location plugin such as
/// [`geolocator`](https://pub.dev/packages/geolocator) or
/// [`permission_handler`](https://pub.dev/packages/permission_handler). All
/// this widget does is set `MKMapView.showsUserLocation` and let MapKit do
/// whatever it does with the authorisation the app already has.
///
/// See also:
///
///  * [CupertinoNativeControl.mapView], the backend this widget renders
///    through.
///  * <https://developer.apple.com/documentation/mapkit/mkmapview>
class CupertinoMapView extends StatelessWidget {
  /// Creates a map looking at [region].
  ///
  /// [region] is required: a map has to be looking at something, and MapKit's
  /// own starting region is not a default any caller would have chosen — a
  /// fresh `MKMapView` is centred on 34.597, -100.562 with a 50 by 61.86
  /// degree span on macOS 26 and on 37.133, -95.786 with a 48.16 by 61.28
  /// degree span on iOS 27, both measured, both an unlabelled view of the
  /// continental United States, and neither documented or stable.
  const CupertinoMapView({
    super.key,
    required this.region,
    this.mapType = CupertinoMapType.standard,
    this.annotations = const <CupertinoMapAnnotation>[],
    this.showsUserLocation = false,
    this.scrollEnabled = true,
    this.zoomEnabled = true,
    this.rotateEnabled = true,
    this.showsCompass,
    this.showsScale,
    this.onRegionChanged,
    this.onAnnotationTapped,
  });

  /// Where the map looks. `MKMapView.setRegion(_:animated:)`.
  ///
  /// Pushing a region the map was already asked for does nothing at all — not
  /// a re-set, not a settle, no [onRegionChanged]. A rebuild that changed
  /// [mapType] or added a pin must not also yank the map back to where the
  /// caller last put it, which is what re-applying an unchanged region would
  /// do to a user who had panned since.
  ///
  /// The corollary is that this is not a camera you can drive by assignment
  /// and then read back: see [CupertinoMapRegion] for why the region MapKit
  /// reports is never quite the region you sent.
  final CupertinoMapRegion region;

  /// Streets, satellite imagery or both. `MKMapView.mapType`.
  final CupertinoMapType mapType;

  /// The pins. `MKMapView.addAnnotation(_:)`.
  ///
  /// Matched against what the map already holds by
  /// [CupertinoMapAnnotation.id] on every rebuild: a pin whose id is still
  /// here is moved and retitled in place, one whose id has gone is removed,
  /// and only a genuinely new id is added. That is not an optimisation. A pin
  /// added to an `MKMapView` drops onto the map with MapKit's own animation,
  /// so clearing and re-adding the list — which is what the obvious
  /// implementation does — would make every pin on screen drop again on every
  /// rebuild, for a rebuild the user did not cause and an animation they did
  /// not ask for.
  final List<CupertinoMapAnnotation> annotations;

  /// Whether to show where the user is. `MKMapView.showsUserLocation`, false
  /// by default on both platforms and false by default here.
  ///
  /// Read the section on showing the user in this class's documentation before
  /// setting this: it is what triggers the permission prompt, it needs a usage
  /// description in the app's `Info.plist`, and this package will not tell you
  /// whether the user said yes.
  final bool showsUserLocation;

  /// Whether the map can be panned. `MKMapView.isScrollEnabled`, true by
  /// default on both platforms (measured).
  final bool scrollEnabled;

  /// Whether the map can be zoomed. `MKMapView.isZoomEnabled`, true by
  /// default on both platforms (measured).
  final bool zoomEnabled;

  /// Whether the map can be rotated. `MKMapView.isRotateEnabled`, true by
  /// default on both platforms (measured).
  final bool rotateEnabled;

  /// Whether the compass is shown. `MKMapView.showsCompass`.
  ///
  /// Null, the default, leaves each platform's own — and they differ, which is
  /// why this is nullable rather than a `bool` with a default this package
  /// picked. Measured in a fresh `MKMapView`: **true on iOS** 27 and **false
  /// on macOS** 26. Pass a value to have the same compass on both.
  final bool? showsCompass;

  /// Whether the scale bar is shown. `MKMapView.showsScale`.
  ///
  /// Null leaves the platform's own, which is false on both iOS 27 and macOS
  /// 26 (measured). Nullable for the same reason as [showsCompass]: these two
  /// decorations belong to MapKit, and a default here would be this package
  /// asserting a value it does not own.
  final bool? showsScale;

  /// Called when the visible region settles, after a pan, a zoom, a rotation
  /// or a relayout. `mapView(_:regionDidChangeAnimated:)`.
  ///
  /// Once per move, when the move finishes — not per frame of a drag, which
  /// would be a platform-channel message per frame.
  ///
  /// Three things about what does and does not arrive here, each of them
  /// measured rather than assumed:
  ///
  ///  * **Your own [region] pushes do not come back.** `setRegion` fires the
  ///    delegate synchronously, and reporting that echo would hand the caller
  ///    a region to store and push down again. The native side suppresses the
  ///    callback it caused, including the deferred one a map that was still
  ///    zero-sized fires at its first layout.
  ///  * **A relayout does arrive.** Resizing the box re-fits the span to the
  ///    new aspect ratio, with the centre unchanged, and that is a real change
  ///    to what is on screen. Expect one of these on rotation or on a window
  ///    resize.
  ///  * **The span will not be the one you asked for.** See
  ///    [CupertinoMapRegion].
  final ValueChanged<CupertinoMapRegion>? onRegionChanged;

  /// Called with the [CupertinoMapAnnotation.id] of a pin the user selected.
  /// `mapView(_:didSelect:)`.
  ///
  /// Selecting a pin is also what opens its callout, so this arrives
  /// alongside MapKit's own presentation rather than instead of it. The user's
  /// own location is selectable too and never reported here: it is not one of
  /// your annotations and has no id.
  final ValueChanged<String>? onAnnotationTapped;

  @override
  Widget build(BuildContext context) {
    // One LayoutBuilder for both paths, because the box rule is the same
    // either way: neither a platform view nor the placeholder has a size of
    // its own, so an unbounded constraint is a caller error rather than
    // something to resolve quietly.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        assert(_debugCheckHasBoundedBox(constraints));
        if (!CupertinoNativeBackend.shouldRenderNatively(
          context,
          CupertinoNativeControl.mapView,
        )) {
          return const _MapUnavailable();
        }
        return NativeCupertinoMapView(
          region: region,
          mapType: mapType,
          annotations: annotations,
          showsUserLocation: showsUserLocation,
          scrollEnabled: scrollEnabled,
          zoomEnabled: zoomEnabled,
          rotateEnabled: rotateEnabled,
          showsCompass: showsCompass,
          showsScale: showsScale,
          onRegionChanged: onRegionChanged,
          onAnnotationTapped: onAnnotationTapped,
        );
      },
    );
  }

  /// Throws a [FlutterError] naming the unbounded axis, in debug only.
  ///
  /// A platform view takes `constraints.biggest`, so an unbounded constraint
  /// is an infinite box and a render-library error several frames of stack
  /// away from the widget that caused it. This says which widget, which axis
  /// and what to do about it instead.
  bool _debugCheckHasBoundedBox(BoxConstraints constraints) {
    if (constraints.hasBoundedWidth && constraints.hasBoundedHeight) {
      return true;
    }
    final String axis = !constraints.hasBoundedWidth && !constraints.hasBoundedHeight
        ? 'width and height'
        : (constraints.hasBoundedWidth ? 'height' : 'width');
    throw FlutterError.fromParts(<DiagnosticsNode>[
      ErrorSummary('A CupertinoMapView was given an unbounded $axis.'),
      ErrorDescription(
        'MKMapView has no intrinsic size — it reports noIntrinsicMetric in '
        'both directions — and there is no Flutter-painted map to take a size '
        'from, so a CupertinoMapView is exactly the box it is given and has '
        'nothing to fall back on.',
      ),
      ErrorHint(
        'Wrap it in an Expanded inside the Column or Row, or give it a '
        'SizedBox, an AspectRatio or a Positioned.fill.',
      ),
      DiagnosticsProperty<BoxConstraints>('constraints', constraints),
    ]);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<CupertinoMapRegion>('region', region));
    properties.add(
      EnumProperty<CupertinoMapType>('mapType', mapType, defaultValue: CupertinoMapType.standard),
    );
    properties.add(IntProperty('annotations', annotations.length, defaultValue: 0));
    properties.add(
      FlagProperty(
        'showsUserLocation',
        value: showsUserLocation,
        ifTrue: 'shows the user',
      ),
    );
    properties.add(FlagProperty('scrollEnabled', value: scrollEnabled, ifFalse: 'no scrolling'));
    properties.add(FlagProperty('zoomEnabled', value: zoomEnabled, ifFalse: 'no zooming'));
    properties.add(FlagProperty('rotateEnabled', value: rotateEnabled, ifFalse: 'no rotation'));
    properties.add(DiagnosticsProperty<bool>('showsCompass', showsCompass, defaultValue: null));
    properties.add(DiagnosticsProperty<bool>('showsScale', showsScale, defaultValue: null));
  }
}

/// What fills the box where there is no `MKMapView` to embed.
///
/// Deliberately not a drawing of a map. This package can reproduce a switch, a
/// slider or a level indicator closely enough that the fallback is the control
/// rather than a stand-in for it; it cannot reproduce Apple's map, and a grey
/// grid with a pin on it would be a convincing lie about what the app is
/// showing. So the box says what it is.
///
/// It is built to survive any box and any ancestry, because it is what runs
/// under `flutter test`:
///
///  * No [Column] or [Row], so a box too small for the message cannot report a
///    layout overflow — in a test that would be a [FlutterError] and a failed
///    test for a widget that merely had little room.
///  * A [ClipRect], so the text that does not fit is cut off rather than drawn
///    outside the map's box.
///  * An explicit [Directionality] and an explicit non-inheriting [TextStyle],
///    so a bare `pumpWidget(CupertinoMapView(...))` with no app, no
///    [MediaQuery] and no [DefaultTextStyle] above it lays out instead of
///    asserting.
class _MapUnavailable extends StatelessWidget {
  const _MapUnavailable();

  /// What the box says.
  ///
  /// Names the class rather than the platform, because the platform is not
  /// always why: this is also what a [CupertinoNativeRendering] scope set to
  /// never produces on an iPhone.
  static const String _message = 'No map here.\nMKMapView is iOS and macOS only.';

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CupertinoColors.tertiarySystemFill.resolveFrom(context),
          border: Border.all(
            color: CupertinoColors.separator.resolveFrom(context),
            width: _kPlaceholderBorderWidth,
          ),
        ),
        // Directionality.maybeOf rather than Directionality.of: under
        // `flutter test` this widget may be the whole tree, and Text needs a
        // reading direction from somewhere.
        child: Directionality(
          textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(_kPlaceholderPadding),
              child: Text(
                _message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  // inherit: false so this is the whole style: there may be no
                  // DefaultTextStyle above us to merge with.
                  inherit: false,
                  fontSize: _kPlaceholderTextSize,
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
