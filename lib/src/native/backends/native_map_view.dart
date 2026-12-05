// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_map_view.dart';
library;

import 'package:flutter/widgets.dart';

import '../cupertino_map_view.dart';
import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoMapView] as a real `MKMapView`.
///
/// Not a public widget: [CupertinoMapView] builds it on iOS and macOS and
/// shows its placeholder everywhere else. There is no composed form to fall
/// back to and there is no `fallbackReason` either — every field of
/// `MapViewProperties` lands on a documented `MKMapView` property that exists
/// on both platforms, so there is no configuration of this widget a Mac or an
/// iPhone has to decline. A non-Apple platform never reaches here because
/// `CupertinoNativeBackend.shouldRenderNatively` already answers false for
/// [CupertinoNativeControl.mapView] there.
class NativeCupertinoMapView extends StatefulWidget {
  /// Creates the native backing for a [CupertinoMapView].
  const NativeCupertinoMapView({
    super.key,
    required this.region,
    required this.mapType,
    required this.annotations,
    required this.showsUserLocation,
    required this.scrollEnabled,
    required this.zoomEnabled,
    required this.rotateEnabled,
    required this.showsCompass,
    required this.showsScale,
    required this.onRegionChanged,
    required this.onAnnotationTapped,
  });

  /// Where the map looks. `MKMapView.setRegion(_:animated:)`.
  final CupertinoMapRegion region;

  /// Streets, satellite imagery or both. `MKMapView.mapType`.
  final CupertinoMapType mapType;

  /// The pins, matched by [CupertinoMapAnnotation.id] against the ones the map
  /// already holds.
  final List<CupertinoMapAnnotation> annotations;

  /// `MKMapView.showsUserLocation`, and the property that triggers the
  /// location prompt.
  final bool showsUserLocation;

  /// `MKMapView.isScrollEnabled`.
  final bool scrollEnabled;

  /// `MKMapView.isZoomEnabled`.
  final bool zoomEnabled;

  /// `MKMapView.isRotateEnabled`.
  final bool rotateEnabled;

  /// `MKMapView.showsCompass`, or null to leave the platform's own default —
  /// which differs between the two. See [CupertinoMapView.showsCompass].
  final bool? showsCompass;

  /// `MKMapView.showsScale`, or null to leave the platform's own default.
  final bool? showsScale;

  /// Called when the visible region settles.
  final ValueChanged<CupertinoMapRegion>? onRegionChanged;

  /// Called with the id of a pin the user selected.
  final ValueChanged<String>? onAnnotationTapped;

  @override
  State<NativeCupertinoMapView> createState() => _NativeCupertinoMapViewState();
}

class _NativeCupertinoMapViewState extends State<NativeCupertinoMapView>
    implements MapViewEvents {
  NativePropertyPush<MapViewProperties> _bind(String suffix) {
    MapViewEvents.setUp(this, messageChannelSuffix: suffix);
    return MapViewApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    MapViewEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onRegionChanged(NativeMapRegion region) {
    final ValueChanged<CupertinoMapRegion>? callback = widget.onRegionChanged;
    if (callback == null) {
      return;
    }
    // Everything on the wire is optional, so a region with a field missing is
    // representable even though the native side never sends one. Dropping it
    // is the only honest answer: there is no sensible value to substitute for
    // a missing latitude, and a region half made up would be worse than a
    // callback that did not fire.
    final NativeCoordinate? center = region.center;
    final double? latitude = center?.latitude;
    final double? longitude = center?.longitude;
    final double? latitudeSpan = region.latitudeSpan;
    final double? longitudeSpan = region.longitudeSpan;
    if (latitude == null || longitude == null || latitudeSpan == null || longitudeSpan == null) {
      return;
    }
    // Not asserted, clamped. These numbers are MapKit's own report of where it
    // ended up, so they are in range by construction -- but they arrive from
    // outside Dart, and an assert here would turn a system quirk into a crash
    // in the caller's app rather than in this package's tests. The
    // CupertinoMapCoordinate asserts exist to catch what a *caller* sends
    // down; this direction has no caller to blame.
    callback(
      CupertinoMapRegion(
        center: CupertinoMapCoordinate(
          latitude: latitude.clamp(-90.0, 90.0),
          longitude: longitude.clamp(-180.0, 180.0),
        ),
        latitudeSpan: latitudeSpan.clamp(0.0, 180.0),
        longitudeSpan: longitudeSpan.clamp(0.0, 360.0),
      ),
    );
  }

  @override
  void onAnnotationTapped(String id) {
    widget.onAnnotationTapped?.call(id);
  }

  @override
  Widget build(BuildContext context) {
    final MapViewProperties properties = MapViewProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      region: NativeMapRegion(
        center: NativeCoordinate(
          latitude: widget.region.center.latitude,
          longitude: widget.region.center.longitude,
        ),
        latitudeSpan: widget.region.latitudeSpan,
        longitudeSpan: widget.region.longitudeSpan,
      ),
      mapType: switch (widget.mapType) {
        CupertinoMapType.standard => NativeMapType.standard,
        CupertinoMapType.satellite => NativeMapType.satellite,
        CupertinoMapType.hybrid => NativeMapType.hybrid,
      },
      annotations: <NativeMapAnnotation>[
        for (final CupertinoMapAnnotation annotation in widget.annotations)
          NativeMapAnnotation(
            id: annotation.id,
            coordinate: NativeCoordinate(
              latitude: annotation.coordinate.latitude,
              longitude: annotation.coordinate.longitude,
            ),
            title: annotation.title,
            subtitle: annotation.subtitle,
          ),
      ],
      showsUserLocation: widget.showsUserLocation,
      scrollEnabled: widget.scrollEnabled,
      zoomEnabled: widget.zoomEnabled,
      rotateEnabled: widget.rotateEnabled,
      // Null, not false. These two have different defaults on the two
      // platforms -- showsCompass is true on iOS and false on macOS -- so null
      // is the only value that means "leave MapKit's own alone", and sending
      // false would be this package quietly turning the iOS compass off.
      showsCompass: widget.showsCompass,
      showsScale: widget.showsScale,
    );

    // No NativeMeasuredView: there is nothing to measure. Every other control
    // here lays out its Flutter-painted form to fix the box; a map has none,
    // so the box is the caller's and CupertinoMapView asserts that it is
    // bounded.
    return NativeControlView<MapViewProperties>(
      control: CupertinoNativeControl.mapView,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
