// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Flutter
import UIKit

/// A container that centres one system control inside the box Flutter gave the
/// platform view.
///
/// Flutter sizes the platform view to the metrics the Flutter-painted widget
/// would have used — 59x39 for a switch, say — while `UISwitch` has a 51x31
/// intrinsic size. Centring inside the larger box keeps layout identical to
/// upstream, and forwarding hit tests from the margin keeps the whole box
/// tappable, which is how the Flutter version behaves.
final class NativeControlContainerView: UIView {
  /// The system control this container hosts.
  private(set) var control: UIView?

  /// Whether the control should be stretched to fill the container instead of
  /// centred at its intrinsic size.
  ///
  /// Text fields and sliders want the full width; switches and checkboxes want
  /// their intrinsic size.
  var fillsContainer: Bool = false

  /// How a control is placed inside the box Flutter gave the platform view.
  enum Fill {
    /// Centred at its own intrinsic size. Switches and the like.
    case intrinsic
    /// Stretched to the whole box. Sliders, segmented controls, buttons.
    case both
    /// The full width, its own height, centred vertically.
    ///
    /// For a control whose height is the system's to decide — a rounded-rect
    /// text field is a fixed height on each release of iOS, and stretching one
    /// to the Flutter box would leave its border the wrong size and its glyphs
    /// adrift. The Flutter box is unchanged either way; this only says where
    /// the control sits inside it.
    case width
  }

  func install(_ control: UIView, fill: Fill) {
    self.control?.removeFromSuperview()
    self.control = control
    self.fillsContainer = fill != .intrinsic
    control.translatesAutoresizingMaskIntoConstraints = false
    addSubview(control)
    if fill == .width {
      NSLayoutConstraint.activate([
        control.leadingAnchor.constraint(equalTo: leadingAnchor),
        control.trailingAnchor.constraint(equalTo: trailingAnchor),
        control.centerYAnchor.constraint(equalTo: centerYAnchor),
      ])
      return
    }
    if fill == .both {
      NSLayoutConstraint.activate([
        control.leadingAnchor.constraint(equalTo: leadingAnchor),
        control.trailingAnchor.constraint(equalTo: trailingAnchor),
        control.topAnchor.constraint(equalTo: topAnchor),
        control.bottomAnchor.constraint(equalTo: bottomAnchor),
      ])
    } else {
      NSLayoutConstraint.activate([
        control.centerXAnchor.constraint(equalTo: centerXAnchor),
        control.centerYAnchor.constraint(equalTo: centerYAnchor),
      ])
    }
  }

  /// The two-mode form the existing call sites use.
  func install(_ control: UIView, fillsContainer: Bool = false) {
    install(control, fill: fillsContainer ? .both : .intrinsic)
  }

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    if let hit = super.hitTest(point, with: event) {
      return hit
    }
    // The point is inside the Flutter box but outside the control's own frame.
    // The Flutter-painted widget treats that whole box as part of the control,
    // so hand the touch to the control rather than letting it fall through.
    if bounds.contains(point), let control, control.isUserInteractionEnabled {
      return control
    }
    return nil
  }
}

/// Base class for every native-backed Cupertino control.
///
/// Owns the per-instance method channel named `<viewType>/<viewId>`, which is
/// the same name the Dart `NativeControlView` constructs. Property pushes
/// arrive as `setProperties` with only the entries that changed, so
/// `apply(properties:)` must treat a missing key as "unchanged" and an explicit
/// `NSNull` as "reset to default".
class NativeControlPlatformView: NSObject, FlutterPlatformView {
  private let channel: FlutterMethodChannel
  let container = NativeControlContainerView()

  /// The properties the Dart side has sent so far, merged across pushes.
  ///
  /// Kept because a control sometimes needs a property it was not told about in
  /// this particular push — recomputing a slider's thumb position needs `min`
  /// and `max` even when only `value` changed.
  private(set) var properties: [String: Any] = [:]

  required init(viewId: Int64, arguments: Any?, messenger: FlutterBinaryMessenger, viewType: String)
  {
    channel = FlutterMethodChannel(
      name: "\(viewType)/\(viewId)",
      binaryMessenger: messenger
    )
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    if let initial = arguments as? [String: Any] {
      properties = initial
    }
  }

  /// Called by the factory once the subclass is fully constructed.
  final func applyInitialProperties() {
    build()
    apply(properties: properties)
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "setProperties":
      guard let changed = call.arguments as? [String: Any] else {
        result(
          FlutterError(
            code: "bad-arguments",
            message: "setProperties expects a Map<String, Object?>",
            details: String(describing: call.arguments)
          ))
        return
      }
      properties.merge(changed) { _, new in new }
      apply(properties: changed)
      result(nil)
    default:
      if let handled = handle(method: call.method, arguments: call.arguments) {
        result(handled)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Sends an event up to the Dart widget, where it arrives at
  /// `NativeControlView.onEvent`.
  final func send(_ event: String, _ arguments: Any? = nil) {
    channel.invokeMethod(event, arguments: arguments)
  }

  // MARK: - Subclass contract

  /// Creates the system control and installs it into `container`.
  func build() {
    preconditionFailure("\(type(of: self)) must override build()")
  }

  /// Applies the given properties. Only the keys present have changed.
  func apply(properties: [String: Any]) {}

  /// Handles a method call other than `setProperties`. Return nil for
  /// unimplemented.
  func handle(method: String, arguments: Any?) -> Any?? { nil }

  // MARK: - FlutterPlatformView

  func view() -> UIView { container }
}

/// Reads a possibly-absent, possibly-null property.
///
/// A key that is absent means "unchanged"; a key whose value is `NSNull` means
/// "reset to the system default". Both come back as nil here, so callers that
/// need to tell them apart check `properties.keys.contains` themselves.
extension Dictionary where Key == String, Value == Any {
  func value<T>(_ key: String, as type: T.Type) -> T? {
    guard let raw = self[key], !(raw is NSNull) else { return nil }
    return raw as? T
  }

  func bool(_ key: String) -> Bool? { (self[key] as? NSNumber)?.boolValue }
  func double(_ key: String) -> Double? { (self[key] as? NSNumber)?.doubleValue }
  func int(_ key: String) -> Int? { (self[key] as? NSNumber)?.intValue }
  func string(_ key: String) -> String? { value(key, as: String.self) }
  func color(_ key: String) -> UIColor? { ColorCodec.color(self[key]) }
}
