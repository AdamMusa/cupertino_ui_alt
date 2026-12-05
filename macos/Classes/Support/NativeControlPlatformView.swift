// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit
import FlutterMacOS

/// A container that centres one system control inside the box Flutter gave the
/// platform view.
///
/// The macOS counterpart of the iOS container, with one difference that matters:
/// AppKit's default coordinate system is bottom-left origin, so the container
/// is flipped to match Flutter's top-left origin. Without that, anything
/// positioned by frame rather than by constraint lands mirrored vertically.
final class NativeControlContainerView: NSView {
  private(set) var control: NSView?

  /// Whether this container refuses clicks outright.
  ///
  /// True for the visual-effect backdrop, which stands in for a
  /// `BackdropFilter`: an inert layer must not take a click meant for the
  /// Flutter content drawn over it. AppKit has no `isUserInteractionEnabled`,
  /// so the refusal has to happen in `hitTest`.
  var isInert: Bool = false

  override var isFlipped: Bool { true }

  /// How a control is placed inside the box Flutter gave the platform view.
  enum Fill {
    /// Centred at its own intrinsic size. Switches, checkboxes, radios.
    case intrinsic
    /// Stretched to the whole box. Sliders, segmented controls, buttons.
    case both
    /// The full width, its own height, centred vertically.
    ///
    /// For a control whose height is the system's to decide — a bezeled text
    /// field is a fixed height on each release of macOS, and stretching one to
    /// the Flutter box would leave its bezel the wrong size and its glyphs
    /// adrift at the bottom. The Flutter box is unchanged either way; this
    /// only says where the control sits inside it.
    case width
  }

  func install(_ control: NSView, fill: Fill) {
    self.control?.removeFromSuperview()
    self.control = control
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
  func install(_ control: NSView, fillsContainer: Bool = false) {
    install(control, fill: fillsContainer ? .both : .intrinsic)
  }

  override func hitTest(_ point: NSPoint) -> NSView? {
    if isInert {
      return nil
    }
    if let hit = super.hitTest(point) {
      return hit
    }
    // Inside the Flutter box but outside the control's own frame. The
    // Flutter-painted widget treats the whole box as part of the control, so
    // hand the click to the control instead of letting it fall through.
    let local = convert(point, from: superview)
    if bounds.contains(local), let control {
      return control
    }
    return nil
  }
}

/// Base class for every native-backed Cupertino control on macOS.
///
/// Owns the per-instance method channel named `<viewType>/<viewId>`, matching
/// the name the Dart `NativeControlView` constructs. Property pushes carry only
/// the entries that changed, so `apply(properties:)` treats a missing key as
/// "unchanged" and an explicit `NSNull` as "reset to default".
class NativeControlPlatformView: NSObject {
  private let channel: FlutterMethodChannel
  let container = NativeControlContainerView()

  /// Properties merged across every push so far.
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

  /// Sends an event up to the Dart widget's `NativeControlView.onEvent`.
  final func send(_ event: String, _ arguments: Any? = nil) {
    channel.invokeMethod(event, arguments: arguments)
  }

  // MARK: - Subclass contract

  func build() {
    preconditionFailure("\(type(of: self)) must override build()")
  }

  func apply(properties: [String: Any]) {}

  func handle(method: String, arguments: Any?) -> Any?? { nil }
}

extension Dictionary where Key == String, Value == Any {
  func value<T>(_ key: String, as type: T.Type) -> T? {
    guard let raw = self[key], !(raw is NSNull) else { return nil }
    return raw as? T
  }

  func bool(_ key: String) -> Bool? { (self[key] as? NSNumber)?.boolValue }
  func double(_ key: String) -> Double? { (self[key] as? NSNumber)?.doubleValue }
  func int(_ key: String) -> Int? { (self[key] as? NSNumber)?.intValue }
  func string(_ key: String) -> String? { value(key, as: String.self) }
  func color(_ key: String) -> NSColor? { ColorCodec.color(self[key]) }
}
