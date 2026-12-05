// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit
import MapKit

/// One pin on the map, carrying the id the Dart caller gave it.
///
/// `MKPointAnnotation` has no identifier of its own, and the delegate hands
/// back an `MKAnnotationView` rather than anything this view put on the map.
/// Subclassing is how the two ends are tied together: the id travels on the
/// annotation, and `view.annotation as? MapViewPin` recovers it. Measured to
/// work on both platforms -- selecting a pin reports the right id, and the
/// annotation view MapKit builds for it keeps pointing at the same object
/// after the coordinate and the title are changed underneath it.
///
/// `private` at file scope rather than internal, so the iOS counterpart of
/// this class can carry the same name.
private final class MapViewPin: MKPointAnnotation {
  init(id: String) {
    self.id = id
    super.init()
  }

  /// The caller's own identifier, which goes back out through
  /// `MapViewEvents.onAnnotationTapped`.
  let id: String
}

/// Backs `CupertinoMapView` with a real `MKMapView`.
///
/// `MKMapView` is macOS 10.9 and every property this class touches is 10.10 or
/// older, well under the plugin's macOS 11 floor, so nothing here needs an
/// availability gate. `mapView(_:didSelect:)` is taken in its
/// `MKAnnotationView` form because it is the only one there is here: the
/// `MKAnnotation` overload is `API_AVAILABLE(ios(16.0))
/// API_UNAVAILABLE(macos)`, and implementing it on this platform is a compile
/// error -- "cannot override 'mapView' which has been marked unavailable" --
/// not merely a no-op.
///
/// This is the AppKit twin of `ios/Classes/Views/NativeMapViewView.swift`, and
/// the two differ in exactly three places: the appearance override, the layout
/// direction, and `showsCompass`, whose default is false here and true on iOS.
/// Everything else -- the region guards, the delegate echo, the annotation
/// diff -- is the same logic because `MKMapView` behaves the same on both,
/// which was measured rather than taken on trust.
final class NativeMapViewView: TypedNativeControlPlatformView<MapViewProperties>,
  MapViewApi, MKMapViewDelegate
{
  private let map = MKMapView()

  /// The pins this view has put on the map, by the caller's id.
  ///
  /// The map's own `annotations` array is not this: it also holds
  /// `MKUserLocation` when `showsUserLocation` is on, and it carries no ids.
  private var pins: [String: MapViewPin] = [:]

  /// The region this view last asked MapKit for, as it arrived from Dart.
  ///
  /// Compared against, rather than `map.region`, for a measured reason:
  /// MapKit widens one of the two spans to the view's aspect ratio, so
  /// `map.region` never equals what was pushed. A 0.05 by 0.05 region on a
  /// 400 by 400 view reads back as 0.05 by 0.0629 on macOS 26. Comparing
  /// against the map would therefore make every push a move.
  private var requestedRegion: NativeMapRegion?

  /// Whether the delegate call arriving now is one this view caused.
  ///
  /// `setRegion(_:animated: false)` calls `regionWillChange` and
  /// `regionDidChange` *synchronously*, inside the call -- measured on macOS
  /// 26 and iOS 27, exactly once each. So a flag held across the call is an
  /// exact answer and not a race.
  private var isApplyingRegion = false

  /// Whether a `setRegion` is still waiting for a first layout to take effect.
  ///
  /// The other half of the same guard. A `setRegion` on a map whose bounds are
  /// still empty -- which is every creation-parameter push, because Flutter
  /// has not given the platform view a box yet -- fires *no* delegate call at
  /// the time and exactly one later, when the view is first laid out at a real
  /// size. Measured on both platforms. `isApplyingRegion` cannot catch that
  /// one, because it is long over by then.
  private var awaitsDeferredRegionChange = false

  /// The last region sent to Dart, so an identical one is not sent twice.
  ///
  /// The belt to the braces above. Together they close the loop this package
  /// has hit before: report a region, the caller stores it and pushes it back,
  /// the push moves the map, the move reports a region, and round it goes.
  private var reportedRegion: NativeMapRegion?

  /// Sends this map's events to the Dart widget that owns it.
  private lazy var events = MapViewEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    map.delegate = self
    // The whole box. A map has no intrinsic size -- `intrinsicContentSize` is
    // (-1, -1), `noIntrinsicMetric` in both directions, measured -- so there
    // is nothing to centre at and nothing to stretch *from*. The Dart side
    // asserts the box is bounded for the same reason.
    container.install(map, fill: .both)
  }

  deinit {
    // MapKit observes its annotations and keeps a location manager alive for
    // the blue dot. Both outlive a plain release otherwise, and the delegate
    // is weak, so a tile or a location arriving after this object has gone
    // would be delivered to nothing. Taking all three down in order is
    // cheaper than finding out which one bites.
    map.delegate = nil
    map.showsUserLocation = false
    map.removeAnnotations(Array(pins.values))
  }

  override func register() {
    MapViewApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    MapViewApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: MapViewProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: MapViewProperties) {
    applyMapType(properties.mapType)
    if let enabled = properties.scrollEnabled {
      map.isScrollEnabled = enabled
    }
    if let enabled = properties.zoomEnabled {
      map.isZoomEnabled = enabled
    }
    if let enabled = properties.rotateEnabled {
      map.isRotateEnabled = enabled
    }
    // Null leaves MapKit's own, which is what the Dart side's nullable
    // properties mean: the compass defaults to off here and on on iOS
    // (measured), so there is no single value this package could send.
    if let shows = properties.showsCompass {
      map.showsCompass = shows
    }
    if let shows = properties.showsScale {
      map.showsScale = shows
    }
    // The property that makes Core Location ask the user. Nothing here
    // requests authorisation or reads it back; see the Dart documentation.
    if let shows = properties.showsUserLocation, map.showsUserLocation != shows {
      map.showsUserLocation = shows
    }
    applyAnnotations(properties.annotations)
    applyRegion(properties.region)
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    // The map's own tiles are not mirrored and should not be: a map of London
    // reads the same way in Arabic. This only moves MapKit's own subviews --
    // the compass, the scale, the callout's layout -- to the side a
    // right-to-left reader expects them on.
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      map.userInterfaceLayoutDirection = direction
    }
  }

  // MARK: - Region

  /// Moves the map, unless it was already asked for this region.
  ///
  /// Three guards, in order, and each one earns its place:
  ///
  /// 1. A null region means the Dart widget named nothing here, so the map
  ///    keeps what it has.
  /// 2. A region equal to the last one requested is a no-op. The schema
  ///    requires this and the reason is the user: a rebuild that only changed
  ///    the map type, or added a pin, must not drag the map back to where the
  ///    caller last put it, undoing a pan the user made in between.
  /// 3. An invalid region is dropped. This one is not politeness.
  ///    `-[MKMapView setRegion:animated:]` raises
  ///    `NSInvalidArgumentException` for a coordinate or a span out of range,
  ///    and for a NaN in any of the four numbers -- measured on macOS 26 and
  ///    iOS 27, `Invalid Region <center:nan, nan span:+1.00000000,
  ///    +1.00000000>`. An Objective-C exception cannot be caught from Swift,
  ///    so that is not an error the caller sees, it is the app gone.
  ///    `CupertinoMapCoordinate` and `CupertinoMapRegion` assert in debug so a
  ///    developer finds this in their own build; this is what stops a release
  ///    build dying for a number that got past them.
  private func applyRegion(_ value: NativeMapRegion?) {
    guard let value, value != requestedRegion else { return }
    guard let region = Self.coordinateRegion(from: value) else { return }
    requestedRegion = value
    // An empty-bounds map defers the move to its first layout and fires the
    // delegate then; a laid-out one fires it inside the call below. Both are
    // measured, and the two flags cover one case each.
    let deferred = map.bounds.isEmpty
    isApplyingRegion = true
    map.setRegion(region, animated: false)
    isApplyingRegion = false
    if deferred {
      awaitsDeferredRegionChange = true
    }
  }

  /// The generated region as an `MKCoordinateRegion`, or nil if MapKit would
  /// refuse it.
  ///
  /// The bounds are MapKit's own, found by binary search rather than read off
  /// a header that does not state them: 180 by 360 degrees of span is
  /// accepted, 181 by 360 and 180 by 361 both raise `Invalid Region`, and so
  /// does any negative span. A span of zero is fine -- MapKit reads it as "as
  /// close as possible" and clamps it to the closest zoom the box can show,
  /// 0.000213 by 0.000268 degrees on a 400 by 400 view.
  ///
  /// Every comparison against a NaN is false, so the range checks reject a
  /// NaN span without a separate test for one. The centre's NaN is caught by
  /// `CLLocationCoordinate2DIsValid`, which answers false for it (measured).
  private static func coordinateRegion(from value: NativeMapRegion) -> MKCoordinateRegion? {
    guard let center = value.center,
      let latitude = center.latitude,
      let longitude = center.longitude,
      let latitudeSpan = value.latitudeSpan,
      let longitudeSpan = value.longitudeSpan
    else { return nil }
    let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    guard CLLocationCoordinate2DIsValid(coordinate),
      latitudeSpan >= 0, latitudeSpan <= 180,
      longitudeSpan >= 0, longitudeSpan <= 360
    else { return nil }
    return MKCoordinateRegion(
      center: coordinate,
      span: MKCoordinateSpan(latitudeDelta: latitudeSpan, longitudeDelta: longitudeSpan)
    )
  }

  /// The map's current region, in the generated form.
  private static func value(of region: MKCoordinateRegion) -> NativeMapRegion {
    return NativeMapRegion(
      center: NativeCoordinate(
        latitude: region.center.latitude,
        longitude: region.center.longitude
      ),
      latitudeSpan: region.span.latitudeDelta,
      longitudeSpan: region.span.longitudeDelta
    )
  }

  // MARK: - MKMapViewDelegate

  /// Reports where the map settled, unless this view is the reason it moved.
  ///
  /// The echo is the thing to get right here. `setRegion` fires this, Dart
  /// would hand the region to the caller, a caller holding it in state would
  /// push it straight back down, and the push would move the map again --
  /// which is the loop. Both forms of the echo are suppressed: the
  /// synchronous one by `isApplyingRegion`, and the one a still-unsized map
  /// defers to its first layout by `awaitsDeferredRegionChange`.
  ///
  /// What is *not* suppressed is a relayout. Resizing the view re-fits the
  /// span to the new aspect ratio and fires this with a span that is genuinely
  /// different -- measured: 300 by 600 points gives a 0.0249 by 0.02 span
  /// where 600 by 300 gives 0.0125 by 0.04, same centre -- so a window resize
  /// or a split-view drag does report. That cannot loop either: a push of the
  /// reported region calls `setRegion` with what the map is already showing,
  /// and MapKit fires nothing at all for that (measured, delta of zero
  /// delegate calls), so it settles after one round trip.
  func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
    if isApplyingRegion {
      return
    }
    if awaitsDeferredRegionChange {
      awaitsDeferredRegionChange = false
      return
    }
    let value = Self.value(of: mapView.region)
    guard value != reportedRegion else { return }
    reportedRegion = value
    events.onRegionChanged(region: value) { _ in }
  }

  /// Reports the selected pin by the id the caller gave it.
  ///
  /// The cast is the filter as well as the lookup: `MKUserLocation` is
  /// selectable too, and the blue dot is not one of the caller's annotations
  /// and has no id to report.
  func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
    guard let pin = view.annotation as? MapViewPin else { return }
    events.onAnnotationTapped(id: pin.id) { _ in }
  }

  // MARK: - Annotations

  /// Brings the map's pins in line with the pushed list, in place.
  ///
  /// A diff rather than a clear-and-re-add, and the schema is explicit about
  /// why: `addAnnotation` drops the pin onto the map with MapKit's own
  /// animation, so re-adding the whole list would make every pin on screen
  /// drop again on a rebuild the user did not cause. Matching on the caller's
  /// own id means a pin that is still in the list keeps its annotation view --
  /// measured: `map.view(for:)` still answers the same `MKMarkerAnnotationView`
  /// after the coordinate and the title have been changed under it, and the
  /// pin slides rather than re-dropping.
  ///
  /// An annotation whose coordinate MapKit would refuse is skipped, for the
  /// same reason `applyRegion` drops an invalid region: there is no error
  /// channel here that is better than the app staying up.
  private func applyAnnotations(_ value: [NativeMapAnnotation]?) {
    guard let value else { return }
    var wanted = Set<String>()
    for annotation in value {
      guard let id = annotation.id,
        let coordinate = Self.coordinate(from: annotation.coordinate)
      else { continue }
      wanted.insert(id)
      if let pin = pins[id] {
        // Each assignment is guarded, not out of thrift but because these are
        // the properties MapKit observes: writing the same coordinate back is
        // a move of zero distance that it still processes.
        if pin.coordinate.latitude != coordinate.latitude
          || pin.coordinate.longitude != coordinate.longitude
        {
          pin.coordinate = coordinate
        }
        if pin.title != annotation.title {
          pin.title = annotation.title
        }
        if pin.subtitle != annotation.subtitle {
          pin.subtitle = annotation.subtitle
        }
        continue
      }
      let pin = MapViewPin(id: id)
      pin.coordinate = coordinate
      pin.title = annotation.title
      pin.subtitle = annotation.subtitle
      pins[id] = pin
      map.addAnnotation(pin)
    }
    // Collected first and removed after, because this walks the same
    // dictionary the removal mutates.
    let gone = pins.keys.filter { !wanted.contains($0) }
    guard !gone.isEmpty else { return }
    map.removeAnnotations(gone.compactMap { pins.removeValue(forKey: $0) })
  }

  /// The generated coordinate as a `CLLocationCoordinate2D`, or nil if MapKit
  /// would refuse it.
  private static func coordinate(from value: NativeCoordinate?) -> CLLocationCoordinate2D? {
    guard let value, let latitude = value.latitude, let longitude = value.longitude else {
      return nil
    }
    let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    guard CLLocationCoordinate2DIsValid(coordinate) else { return nil }
    return coordinate
  }

  // MARK: - Map type

  /// The pushed map type, or MapKit's own when the Dart widget named none.
  ///
  /// Guarded, because assigning `mapType` is a full re-render of the map's
  /// tiles and not worth doing on a push that only moved a pin.
  ///
  /// The `nil` arm is spelled `case nil` rather than `case .none`: on an
  /// optional enum, `.none` binds `Optional.none` and never the enum's own
  /// case.
  private func applyMapType(_ value: NativeMapType?) {
    let resolved: MKMapType?
    switch value {
    case .standard:
      resolved = .standard
    case .satellite:
      resolved = .satellite
    case .hybrid:
      resolved = .hybrid
    case nil:
      resolved = nil
    }
    guard let resolved, map.mapType != resolved else { return }
    map.mapType = resolved
  }
}
