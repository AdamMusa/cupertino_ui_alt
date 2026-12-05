// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoCalendarView` with a real `NSDatePicker` in its calendar
/// style.
///
/// **A counterpart, not an equivalent.** AppKit has no `UICalendarView`, and
/// `NSDatePicker` with `datePickerStyle = .clockAndCalendar` is the nearest
/// thing a Mac has: a month grid the user clicks a day in. What it does not
/// have, measured on this machine rather than taken from the header:
///
///  * **No decorations.** The class draws day numbers. There is no public way
///    to put a dot, an image or a label on a day, which is why the widget's
///    API has none.
///  * **No multi-date selection.** `dateValue` is one `Date`. There is no
///    `NSCalendarSelectionMultiDate`.
///  * **No visible-month report.** `NSDatePickerCellDelegate` has exactly one
///    method, `datePickerCell:validateProposedDateValue:timeInterval:` --
///    confirmed by `protocol_copyMethodDescriptionList`, which lists that one
///    and nothing else. The displayed month lives behind private selectors
///    (`_calendarFirstDayOfDisplayedMonthDateComponents`,
///    `_clockAndCalendarAdvanceMonth`) and is published nowhere. So
///    `CalendarViewEvents.onVisibleMonthChanged` is never sent from here and
///    `visibleMonth` is read by nothing: AppKit moves the calendar to the
///    month of whatever day is selected and offers no way to ask for another.
///  * **No "nothing selected".** `dateValue` is a non-optional `Date` and
///    refuses to be cleared: assigning nil to `objectValue`, on the picker and
///    on its cell alike, leaves the previous value in place, and `dateValue`
///    reads back unchanged. A fresh picker sits on 2001-01-01 -- the Cocoa
///    reference date, not today -- so a null selection cannot simply be left
///    alone either. `applySelection` shows today instead, and the Dart side's
///    documentation says so.
///  * **No tint.** The picker responds to neither `setTintColor:` nor
///    `setContentTintColor:`, and `setValue(_:forKey: "tintColor")` raises
///    `NSUnknownKeyException` -- it is not key-value coding compliant for the
///    key. `textColor` *is* settable and changes nothing in this style:
///    rendered twice, once untouched and once with `textColor` set to
///    `systemPink`, the two bitmaps differ in zero pixels. The selection
///    colour on a Mac is the system accent, which belongs to the user.
///    `CalendarViewProperties.tintColor` is therefore inert here, exactly as
///    the web view's `textDirection` is.
///
/// What it does have: `minDate` and `maxDate`, which **clamp the value rather
/// than grey the days**. Measured: with `minDate` on the 10th, assigning the
/// 1st leaves `dateValue` on the 10th, and assigning `minDate` after a value
/// outside it moves that value too. The drawn grid is unchanged either way --
/// the same two renderings differ in zero pixels with and without a range --
/// so a Mac user sees a day they cannot keep rather than a day they cannot
/// click. `isEnabled` is the one property that does change the drawing, by
/// 1,889 pixels of dimmed day numbers.
///
/// `NSDatePicker` is far below the plugin's macOS 11 floor, so unlike the iOS
/// side nothing here is gated and the factory is registered unconditionally.
final class NativeCalendarViewView: TypedNativeControlPlatformView<CalendarViewProperties>,
  CalendarViewApi
{
  /// Seconds in a day. The wire format's unit.
  private static let secondsPerDay: TimeInterval = 86_400

  /// The calendar the wire's day numbers are counted in: proleptic Gregorian
  /// in UTC, which is the one reading of "days since 1970-01-01" that is the
  /// same number on every device.
  private static let wireCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
    return calendar
  }()

  private let picker = NSDatePicker()

  /// Sends this view's events to the Dart widget that owns it.
  private lazy var events = CalendarViewEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// Whether a property push is in flight.
  ///
  /// Measured: assigning `dateValue` from code does **not** send the action --
  /// a target counting invocations stayed at zero across a programmatic write.
  /// This guard is kept anyway, because `NSDatePickerCell` has a private
  /// `_constrainAndSetDateValue:...sendActionIfChanged:...` that says the
  /// other behaviour exists somewhere in the class, and the cost of being
  /// wrong is a push-report-push loop.
  private var isApplying = false

  /// The day number last pushed down. `.some(nil)` is "told to show nothing",
  /// which is a different state from "never told".
  private var appliedSelection: Int64??

  override func build() {
    picker.datePickerStyle = .clockAndCalendar
    // The calendar alone. Adding `.hourMinute` puts AppKit's clock face beside
    // it and widens the control from 138.5 points to 275.5 -- both measured --
    // and this widget is a calendar, not a date-and-time picker.
    picker.datePickerElements = [.yearMonthDay]
    picker.target = self
    picker.action = #selector(handleSelection)
    // Centred at its own size rather than stretched, which is what
    // `NativeDatePickerView` does with the same class and for the same reason:
    // `NSDatePicker.intrinsicContentSize` in this style is a real (138.5,
    // 148), measured, and that is the size its grid is drawn at. The Flutter
    // box comes from the month grid the Dart side paints and is normally
    // larger; the container forwards clicks from the margin, so the whole box
    // still belongs to the calendar.
    container.install(picker, fill: .intrinsic)
  }

  override func register() {
    CalendarViewApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    CalendarViewApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: CalendarViewProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: CalendarViewProperties) {
    isApplying = true
    defer { isApplying = false }
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      picker.userInterfaceLayoutDirection = direction
    }
    picker.isEnabled = properties.enabled ?? true
    // `properties.tintColor` and `properties.visibleMonth` are read by nothing
    // here; see the class documentation for what was measured and why.
    applyRange(properties)
    applySelection(properties)
  }

  // MARK: - Applying properties

  /// Narrows the picker to the days between `minimum` and `maximum`.
  ///
  /// Whole days at each end: a `maxDate` at noon on the last day would make
  /// that day's own evening unreachable. Applied before the selection, because
  /// a range that arrives afterwards drags the value with it.
  private func applyRange(_ properties: CalendarViewProperties) {
    let calendar = gregorianInDisplayZone()
    picker.minDate = properties.minimum?.daysSinceEpoch
      .flatMap { anchor(forDays: $0) }
      .map { calendar.startOfDay(for: $0) }
    picker.maxDate = properties.maximum?.daysSinceEpoch
      .flatMap { anchor(forDays: $0) }
      .map { anchor in
        let start = calendar.startOfDay(for: anchor)
        return calendar.date(byAdding: DateComponents(day: 1, second: -1), to: start) ?? start
      }
  }

  /// Puts the Dart side's day on the picker.
  ///
  /// Guarded by what was last applied rather than by `picker.dateValue`:
  /// reading the picker back would make a day the user clicked look like a day
  /// already applied, so a caller who refused that click would never get the
  /// picker put back where their state says it should be.
  ///
  /// A null selection becomes today, which is this class's one invention and
  /// is forced: `dateValue` cannot be cleared, and leaving it alone would
  /// leave a fresh picker showing January 2001.
  private func applySelection(_ properties: CalendarViewProperties) {
    let days = properties.selected?.daysSinceEpoch
    if let appliedSelection, appliedSelection == days {
      return
    }
    appliedSelection = .some(days)
    guard let days, let anchor = anchor(forDays: days) else {
      picker.dateValue = gregorianInDisplayZone().startOfDay(for: Date())
      return
    }
    picker.dateValue = gregorianInDisplayZone().startOfDay(for: anchor)
  }

  // MARK: - Reporting

  @objc private func handleSelection() {
    guard !isApplying else { return }
    let days = self.days(for: picker.dateValue)
    guard appliedSelection != .some(days) else { return }
    appliedSelection = .some(days)
    events.onSelected(date: NativeCalendarDate(daysSinceEpoch: days)) { _ in }
  }

  // MARK: - Days and dates

  /// The time zone the picker shows days in.
  ///
  /// Measured: `NSDatePicker.timeZone` and `NSDatePicker.calendar` are both
  /// **nil** on a fresh picker, which means "the current ones" rather than
  /// "none".
  private func displayZone() -> TimeZone {
    return picker.timeZone ?? picker.calendar?.timeZone ?? .current
  }

  /// A Gregorian calendar in the picker's time zone.
  ///
  /// The wire's day number is a civil date, and a civil date is Gregorian
  /// whatever calendar the picker spells it in.
  private func gregorianInDisplayZone() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = displayZone()
    return calendar
  }

  /// An instant at noon on the day `days` names, in the picker's time zone.
  ///
  /// Noon rather than midnight because a few zones have no midnight on the day
  /// they start daylight saving, and an instant that does not exist is one
  /// `Calendar` has to move -- possibly onto the day before.
  private func anchor(forDays days: Int64) -> Date? {
    let instant = Date(timeIntervalSince1970: Double(days) * Self.secondsPerDay)
    let civil = Self.wireCalendar.dateComponents([.year, .month, .day], from: instant)
    var components = DateComponents()
    components.year = civil.year
    components.month = civil.month
    components.day = civil.day
    components.hour = 12
    return gregorianInDisplayZone().date(from: components)
  }

  /// The day number for the civil date `date` falls on in the picker's zone.
  private func days(for date: Date) -> Int64 {
    let civil = gregorianInDisplayZone().dateComponents([.year, .month, .day], from: date)
    var components = DateComponents()
    components.year = civil.year
    components.month = civil.month
    components.day = civil.day
    guard let midnight = Self.wireCalendar.date(from: components) else { return 0 }
    return Int64((midnight.timeIntervalSince1970 / Self.secondsPerDay).rounded(.down))
  }
}
