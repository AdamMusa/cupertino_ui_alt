// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoLevelIndicator` with a real `NSLevelIndicator`.
///
/// One class, four controls: `levelIndicatorStyle` decides whether this is a
/// relevance meter, a capacity bar, that bar cut into blocks, or the Mac's own
/// row of stars. The capacity styles are the reason this is worth a platform
/// view at all -- AppKit recolours the whole fill when the value passes
/// `warningValue` and again when it passes `criticalValue`, and it does it in
/// `warningFillColor` and `criticalFillColor`, which default to
/// `systemYellowColor` and `systemRedColor`. Those are the system's colours for
/// a threshold crossing; nothing here sets them, so nothing here has to guess
/// at them.
///
/// `NSLevelIndicator` is macOS 10.4 and `isEditable` is 10.13, both below the
/// plugin's 11.0 floor, so no part of this class needs an availability gate.
final class NativeLevelIndicatorView: TypedNativeControlPlatformView<LevelIndicatorProperties>,
  LevelIndicatorApi
{
  private let indicator = NSLevelIndicator()

  /// Sends this indicator's events to the Dart widget that owns it.
  private lazy var events = LevelIndicatorEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    // Wired once and left alone. Whether the action can ever fire is
    // `isEditable`'s business, and `handleValueChanged` checks it rather than
    // trusting that: a target torn off and put back on every push would be
    // churn, and an indicator that reported a level the user cannot move would
    // be a lie about the control.
    indicator.target = self
    indicator.action = #selector(handleValueChanged)
    // Full width, its own height, centred vertically. Every style's height is
    // the system's to decide -- 12 points for relevancy and rating, 16 for the
    // capacity styles -- and the Dart side has already sized the box from
    // those same metrics, so there is nothing to stretch vertically. Width is
    // the other way round: relevancy and both capacity styles report
    // `noIntrinsicMetric`, so they take the box, and a rating indicator's own
    // intrinsic width is exactly the box the Dart side built for it.
    //
    // One measured caveat, so it is not rediscovered as a bug: the height Auto
    // Layout gives the control is its *alignment rect*, and on macOS 26 the
    // frame of a capacity or tick-marked indicator comes out two points taller
    // than that -- `alignmentRectInsets.bottom` is 2 -- while the rating and
    // relevancy styles have none. Those two points are slack the control does
    // not draw in, so the drawn indicator is the 12, 16 or 23 points the box
    // was built from.
    container.install(indicator, fill: .width)
  }

  override func register() {
    LevelIndicatorApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    LevelIndicatorApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: LevelIndicatorProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: LevelIndicatorProperties) {
    // Style before anything else: it is what decides which of the properties
    // below the control will even read.
    applyStyle(properties.style)
    applyRange(properties)
    applyThresholds(properties)
    applyTickMarks(properties)
    if let editable = properties.editable {
      indicator.isEditable = editable
    }
    // Writing `doubleValue` sends no action, so the value the Dart side echoes
    // back after our own event cannot come round again. The comparison is only
    // to leave the control untouched when nothing moved.
    if let value = properties.value, indicator.doubleValue != value {
      indicator.doubleValue = value
    }
    if let enabled = properties.enabled {
      indicator.isEnabled = enabled
    }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      indicator.userInterfaceLayoutDirection = direction
    }
  }

  /// Puts the pushed style on the control.
  ///
  /// Guarded, because this is the one property that changes what the control
  /// *is*: assigning it rebuilds the cell's drawing and invalidates the
  /// intrinsic size, which is not worth doing on a push that only moved the
  /// value.
  ///
  /// The `nil` arm is spelled `case nil` rather than `case .none`, which on an
  /// optional enum would bind `Optional.none` and never the enum's own case.
  private func applyStyle(_ style: NativeLevelIndicatorStyle?) {
    let resolved: NSLevelIndicator.Style?
    switch style {
    case .relevancy:
      resolved = .relevancy
    case .continuousCapacity:
      resolved = .continuousCapacity
    case .discreteCapacity:
      resolved = .discreteCapacity
    case .rating:
      resolved = .rating
    case nil:
      resolved = nil
    }
    // A null style means the Dart widget has no value here, so AppKit's own
    // default -- discrete capacity -- stays standing.
    guard let resolved, indicator.levelIndicatorStyle != resolved else { return }
    indicator.levelIndicatorStyle = resolved
  }

  /// Moves the range without ever inverting it.
  ///
  /// `NSLevelIndicator` applies each end as given: raising the floor above the
  /// current ceiling leaves `minValue > maxValue` and the indicator is
  /// meaningless until the ceiling catches up. Raising the ceiling first avoids
  /// that. A null end leaves the control's own -- which the Dart widget never
  /// relies on, because it always sends both.
  private func applyRange(_ properties: LevelIndicatorProperties) {
    let minimum = properties.minValue ?? indicator.minValue
    let maximum = properties.maxValue ?? indicator.maxValue
    if minimum > indicator.maxValue {
      indicator.maxValue = maximum
      indicator.minValue = minimum
    } else {
      indicator.minValue = minimum
      indicator.maxValue = maximum
    }
  }

  /// The two thresholds the capacity styles recolour at.
  ///
  /// Set whatever the style is, because they are the control's own state and a
  /// relevancy or rating indicator simply never reads them -- both report the
  /// same `fillColor` for all three states. A null threshold leaves AppKit's
  /// own 0, which on a 0-based scale is no threshold at all.
  private func applyThresholds(_ properties: LevelIndicatorProperties) {
    if let warning = properties.warningValue {
      indicator.warningValue = warning
    }
    if let critical = properties.criticalValue {
      indicator.criticalValue = critical
    }
  }

  /// The tick marks, and the side they sit on.
  ///
  /// `NSTickMarkPosition` has four names for two values -- `leading` is
  /// `above`, `trailing` is `below` -- so the schema carries the two that say
  /// where the marks land on a horizontal control, and they map straight
  /// across.
  private func applyTickMarks(_ properties: LevelIndicatorProperties) {
    if let count = properties.numberOfTickMarks {
      indicator.numberOfTickMarks = Int(count)
    }
    if let major = properties.numberOfMajorTickMarks {
      indicator.numberOfMajorTickMarks = Int(major)
    }
    switch properties.tickMarkPosition {
    case .below:
      indicator.tickMarkPosition = .below
    case .above:
      indicator.tickMarkPosition = .above
    case nil:
      break
    }
  }

  @objc private func handleValueChanged() {
    // An indicator that is not editable reports nothing. AppKit should not be
    // tracking one at all, so this is a second lock on the same door rather
    // than the only one.
    guard indicator.isEditable else { return }
    events.onChanged(value: indicator.doubleValue) { _ in }
  }
}
