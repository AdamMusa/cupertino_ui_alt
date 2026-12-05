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

  /// Called after every layout pass, once the box Flutter gave the platform
  /// view is known.
  ///
  /// Nothing uses this but `NativeSearchBarView`, and for one reason: a
  /// `UISearchBar` is the only control here that has to tell Dart how tall it
  /// needs to be, and `sizeThatFits` means nothing until there is a width to
  /// fit into. Every other control either has an intrinsic size UIKit honours
  /// or is content to fill whatever box it is handed.
  var didLayout: (() -> Void)?

  override func layoutSubviews() {
    super.layoutSubviews()
    didLayout?()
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

/// Base class for every native-backed Cupertino control on iOS.
/// Owns the channel suffix — the platform view's id — that the control's
/// generated `@HostApi` and `@FlutterApi` are bound under, matching the suffix
/// the Dart `NativeControlView` binds. A subclass registers *itself* as the
/// implementation of its own generated protocol, so a message arriving on a
/// switch's channel arrives at a `NativeSwitchView` by construction: there is
/// no dictionary of views and no downcast on the message path.
///
/// Concrete controls subclass `TypedNativeControlPlatformView<Properties>`
/// rather than this. This half exists only because the engine's platform-view
/// factory protocol is not generic.
class NativeControlPlatformView: NSObject, FlutterPlatformView {
  let container = NativeControlContainerView()

  func view() -> UIView { container }

  /// The messenger the generated APIs are bound to.
  let messenger: FlutterBinaryMessenger

  /// The platform view's id, as the `messageChannelSuffix` both generated APIs
  /// use. The Dart side derives the same string from the same id.
  let channelSuffix: String

  required init(viewId: Int64, messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    self.channelSuffix = "\(viewId)"
    super.init()
  }

  /// Called by the factory once the subclass is fully constructed: builds the
  /// system control, binds the generated host API, then applies the creation
  /// parameters.
  ///
  /// Deferred rather than done in `init` so `build()` can touch the subclass's
  /// own stored properties.
  final func start(creationArguments: Any?) {
    build()
    register()
    applyCreationArguments(creationArguments)
  }

  deinit {
    unregister()
  }

  // MARK: - Subclass contract

  /// Creates the system control and installs it in `container`.
  func build() {
    preconditionFailure("\(type(of: self)) must override build()")
  }

  /// Binds this object as the implementation of its generated `@HostApi`:
  ///
  /// ```swift
  /// SwitchApiSetup.setUp(
  ///   binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  /// ```
  func register() {
    preconditionFailure("\(type(of: self)) must override register()")
  }

  /// Unbinds what `register()` bound. Called from `deinit`.
  func unregister() {
    preconditionFailure("\(type(of: self)) must override unregister()")
  }

  /// Applies the creation parameters. Overridden once, in
  /// `TypedNativeControlPlatformView`.
  func applyCreationArguments(_ arguments: Any?) {
    preconditionFailure("\(type(of: self)) must override applyCreationArguments(_:)")
  }
}

/// Base class for a control whose configuration is the generated struct
/// `Properties`.
///
/// ## The one cast
///
/// `applyCreationArguments(_:)` is the only place in this package where a
/// value from Dart is downcast. It has to be: the engine's platform-view
/// factory hands creation parameters over as `Any?`, and no generic signature
/// can narrow that. What makes it safe rather than hopeful is that the
/// factory's `createArgsCodec()` is the Pigeon codec generated from the same
/// schema as `Properties`, and Dart sends that same struct through that same
/// codec — so the only way this can fail is a view type registered against
/// the wrong properties struct, which is a one-line mistake in plugin
/// registration and fails loudly the first time that control is built, not
/// quietly at some later property.
///
/// Every push after creation arrives through the generated `setProperties`,
/// already typed, with no cast at all.
class TypedNativeControlPlatformView<Properties>: NativeControlPlatformView {
  override final func applyCreationArguments(_ arguments: Any?) {
    guard let properties = arguments as? Properties else {
      preconditionFailure(
        "\(type(of: self)) was created with creation parameters of type "
          + "\(type(of: arguments)), but expects \(Properties.self). The platform "
          + "view type is registered against the wrong properties struct."
      )
    }
    apply(properties)
  }

  /// Applies `properties` to the system control.
  ///
  /// Called once with the creation parameters and again for every push. The
  /// whole struct arrives each time, and a push only happens when the Dart side
  /// saw the struct change, so this does not have to work out what moved —
  /// except where re-applying an unchanged value is not free, which each
  /// override guards for itself.
  func apply(_ properties: Properties) {}
}
