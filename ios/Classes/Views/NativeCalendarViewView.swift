// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoCalendarView` with a real `UICalendarView`.
///
/// The month grid, the paging, the Dynamic Type reflow, the accessibility
/// rotor and the selection animation are all UIKit's. What this class does is
/// translate between a day number and UIKit's `DateComponents`, and keep an
/// echo from turning a controlled widget into a loop.
///
/// `UICalendarView` is iOS 16, so the whole class is annotated rather than the
/// statements inside it -- there is no older calendar to degrade to, and the
/// factory is registered only inside `if #available(iOS 16.0, *)`, so below 16
/// this type is never asked for. `CupertinoNativeBackend.supportedControls`
/// has already filtered the control out there and the Dart side paints its own
/// month grid. The annotation is also what lets `calendarView` be a stored
/// property of the gated type at all; a class that had to compile at the iOS
/// 15 floor would have to hold it as a `UIView` and cast it back inside each
/// `#available`, the way `NativePhotoPickerPresenter` does.
///
/// ## Days, not instants
///
/// The schema carries a day as a count of days since 1970-01-01, and UIKit
/// wants `DateComponents` in the view's own calendar. Those are not the same
/// thing and the conversion is the part most likely to be quietly wrong, so it
/// goes through one place: `civilDate(forDays:)` reads the day number in a
/// **UTC Gregorian** calendar, `anchor(forDays:)` turns that civil date into
/// an instant at noon in the view's own time zone -- noon so that no
/// daylight-saving transition can push it into the day next door -- and
/// `components(forDays:)` hands that instant to the view's calendar to be
/// spelled however that calendar spells it. The way back is the mirror image.
///
/// ## The echo rule
///
/// `UICalendarSelectionSingleDateDelegate.dateSelection(_:didSelectDate:)` is
/// documented as firing *after the user selects a date*, and
/// `calendarView(_:didChangeVisibleDateComponentsFrom:)` as firing when the
/// visible date changed *from user interaction*. Both are nonetheless wrapped
/// in `isApplying`, because neither statement is something this package can
/// verify without a device and the cost of being wrong is an infinite loop:
/// Dart pushes a day, the view reports it, Dart pushes it again.
@available(iOS 16.0, *)
final class NativeCalendarViewView: TypedNativeControlPlatformView<CalendarViewProperties>,
  CalendarViewApi, UICalendarViewDelegate, UICalendarSelectionSingleDateDelegate
{
  /// Seconds in a day. The wire format's unit.
  private static let secondsPerDay: TimeInterval = 86_400

  /// The calendar the wire's day numbers are counted in.
  ///
  /// Proleptic Gregorian in UTC, which is the one reading of "days since
  /// 1970-01-01" that is the same number on every device. Deliberately not the
  /// user's calendar: what crosses the channel is a civil date, and the user's
  /// calendar is how it is *shown*.
  private static let wireCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
    return calendar
  }()

  private let calendarView = UICalendarView()

  /// Sends this view's events to the Dart widget that owns it.
  private lazy var events = CalendarViewEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The single-date selection behaviour.
  ///
  /// `UICalendarView.selectionBehavior` is a `strong` property, so the view
  /// retains this; the reference is kept here only so the selected day can be
  /// read and written without a downcast on every push. Its own `delegate` is
  /// `weak`, and what retains `self` is the platform-view factory.
  private var selection: UICalendarSelectionSingleDate?

  /// Whether a property push is in flight.
  ///
  /// Set around every write that could make UIKit call back, so an event this
  /// class caused is never reported as one the user caused. See the class
  /// documentation.
  private var isApplying = false

  /// The day number last pushed down, as the view was last *told* to show it.
  ///
  /// `.some(nil)` is "told to show nothing", which is a different state from
  /// "never told", and that is why this is doubly optional.
  private var appliedSelection: Int64??

  /// The first day of the month the view was last told to show.
  private var appliedMonth: Int64?

  override func build() {
    calendarView.delegate = self
    // No decorations anywhere in this widget's API, because `NSDatePicker` has
    // no counterpart for them and a calendar that could be decorated on one
    // platform only would be an API that lies. Turning the flag off is also
    // what stops UIKit asking for a decoration per visible day.
    calendarView.wantsDateDecorations = false
    let single = UICalendarSelectionSingleDate(delegate: self)
    selection = single
    calendarView.selectionBehavior = single
    // The whole box, unlike a control sitting at its own size inside one: a
    // calendar is a grid that lays itself out in whatever it is given, and the
    // Dart side has already fixed that box with the month grid it paints.
    container.install(calendarView, fill: .both)
  }

  deinit {
    // Both are weak, so UIKit is not keeping this object alive; the point is
    // that a view Flutter has finished with must stop calling back into it.
    calendarView.delegate = nil
    calendarView.selectionBehavior = nil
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
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    calendarView.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
    // `UIView.tintColor` is what `UICalendarView` draws its selection and its
    // today marker in. Assigning nil puts it back on the inherited tint rather
    // than clearing it, which is the behaviour a null property wants.
    calendarView.tintColor = ColorCodec.color(properties.tintColor)
    // `UICalendarView` has no enabled state at all -- there is no `isEnabled`
    // in its header and nothing that dims it -- so a disabled calendar here is
    // one that does not take touches. It is not drawn differently, which the
    // Dart side's documentation says rather than this class inventing a dimmed
    // look UIKit does not have.
    calendarView.isUserInteractionEnabled = properties.enabled ?? true
    applyAvailableRange(properties)
    applySelection(properties)
    applyVisibleMonth(properties)
  }

  // MARK: - Applying properties

  /// Narrows the calendar to the days between `minimum` and `maximum`.
  ///
  /// `availableDateRange` is a non-optional `DateInterval` whose default runs
  /// from `distantPast` to `distantFuture`, so "no limit" is that default
  /// rather than nil. The interval is built from the *whole* day at each end:
  /// a range whose last instant was noon on the maximum day would make that
  /// day's own evening unreachable.
  ///
  /// `DateInterval(start:end:)` traps when the end precedes the start, so a
  /// caller who crossed the two gets an empty interval instead of a crash.
  private func applyAvailableRange(_ properties: CalendarViewProperties) {
    let calendar = gregorianInDisplayZone()
    var start = Date.distantPast
    var end = Date.distantFuture
    if let days = properties.minimum?.daysSinceEpoch, let anchor = anchor(forDays: days) {
      start = calendar.startOfDay(for: anchor)
    }
    if let days = properties.maximum?.daysSinceEpoch, let anchor = anchor(forDays: days) {
      let dayStart = calendar.startOfDay(for: anchor)
      end = calendar.date(byAdding: DateComponents(day: 1, second: -1), to: dayStart) ?? dayStart
    }
    let range = DateInterval(start: start, end: max(start, end))
    guard range != calendarView.availableDateRange else { return }
    calendarView.availableDateRange = range
  }

  /// Puts the Dart side's day on the view, or takes the selection off it.
  ///
  /// Guarded by what was last applied rather than by what the view currently
  /// holds. Reading `selection.selectedDate` back would make a day the user
  /// chose look like a day already applied, so a caller who refused that
  /// choice -- did not write it into their state -- would never get the view
  /// put back where their state says it should be.
  private func applySelection(_ properties: CalendarViewProperties) {
    guard let selection else { return }
    let days = properties.selected?.daysSinceEpoch
    if let appliedSelection, appliedSelection == days {
      return
    }
    appliedSelection = .some(days)
    guard let days, let components = components(forDays: days) else {
      selection.setSelected(nil, animated: false)
      return
    }
    selection.setSelected(components, animated: false)
  }

  /// Scrolls the view to the month the Dart side is showing.
  ///
  /// Only when it actually moved, and only when the month is inside
  /// `availableDateRange` -- the header makes that a requirement of the
  /// property rather than something it clamps for you.
  private func applyVisibleMonth(_ properties: CalendarViewProperties) {
    guard let days = properties.visibleMonth?.daysSinceEpoch, days != appliedMonth else {
      return
    }
    guard let anchor = anchor(forDays: days),
      calendarView.availableDateRange.contains(anchor),
      let components = components(for: anchor)
    else {
      return
    }
    appliedMonth = days
    calendarView.setVisibleDateComponents(components, animated: false)
  }

  // MARK: - UICalendarSelectionSingleDateDelegate

  func dateSelection(
    _ selection: UICalendarSelectionSingleDate, didSelectDate dateComponents: DateComponents?
  ) {
    guard !isApplying else { return }
    // A nil `dateComponents` is the user deselecting the day they had, which
    // the schema carries as a `NativeCalendarDate` with no day number rather
    // than as no event.
    let days = dateComponents.flatMap { self.days(for: $0) }
    appliedSelection = .some(days)
    events.onSelected(date: NativeCalendarDate(daysSinceEpoch: days)) { _ in }
  }

  // MARK: - UICalendarViewDelegate

  /// `didChangeVisibleDateComponentsFrom:` is iOS 16.2, two point releases
  /// after the class itself, so it carries its own annotation. On 16.0 and
  /// 16.1 the calendar simply never reports a page, which is the same answer
  /// macOS gives for a different reason.
  @available(iOS 16.2, *)
  func calendarView(
    _ calendarView: UICalendarView,
    didChangeVisibleDateComponentsFrom previousDateComponents: DateComponents
  ) {
    guard !isApplying else { return }
    // What is reported is the first day of the month on show, not whatever day
    // the view happens to name: a month is addressed by its first day on this
    // channel, and `dateInterval(of:for:)` is what knows where a month starts
    // in the view's own calendar rather than in a Gregorian guess at it.
    let calendar = calendarView.calendar
    guard let date = calendar.date(from: calendarView.visibleDateComponents),
      let month = calendar.dateInterval(of: .month, for: date)?.start
    else {
      return
    }
    let days = self.days(for: month)
    guard days != appliedMonth else { return }
    appliedMonth = days
    events.onVisibleMonthChanged(month: NativeCalendarDate(daysSinceEpoch: days)) { _ in }
  }

  // MARK: - Days and dates

  /// The time zone the view is showing days in.
  ///
  /// `UICalendarView.timeZone` is nil by default, meaning the calendar's own,
  /// which is the current one unless the app changed it.
  private func displayZone() -> TimeZone {
    return calendarView.timeZone ?? calendarView.calendar.timeZone
  }

  /// A Gregorian calendar in the view's time zone.
  ///
  /// Not `calendarView.calendar`: the wire's day number is a *civil* date, and
  /// a civil date is Gregorian whatever calendar the view spells it in. The
  /// view's calendar is used for the components handed to UIKit and for
  /// nothing else.
  private func gregorianInDisplayZone() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = displayZone()
    return calendar
  }

  /// The civil date `days` names, in the proleptic Gregorian calendar.
  private static func civilDate(forDays days: Int64) -> DateComponents {
    let instant = Date(timeIntervalSince1970: Double(days) * secondsPerDay)
    return wireCalendar.dateComponents([.year, .month, .day], from: instant)
  }

  /// An instant at noon on the day `days` names, in the view's time zone.
  ///
  /// Noon rather than midnight because a handful of zones have no midnight on
  /// the day they start daylight saving, and an instant that does not exist is
  /// one `Calendar` has to move -- possibly onto the day before.
  private func anchor(forDays days: Int64) -> Date? {
    let civil = Self.civilDate(forDays: days)
    var components = DateComponents()
    components.year = civil.year
    components.month = civil.month
    components.day = civil.day
    components.hour = 12
    return gregorianInDisplayZone().date(from: components)
  }

  /// The day `days` names, spelled in the view's own calendar.
  private func components(forDays days: Int64) -> DateComponents? {
    guard let anchor = anchor(forDays: days) else { return nil }
    return components(for: anchor)
  }

  private func components(for date: Date) -> DateComponents? {
    return calendarView.calendar.dateComponents([.year, .month, .day], from: date)
  }

  /// The day number for the civil date `date` falls on in the view's zone.
  private func days(for date: Date) -> Int64 {
    let civil = gregorianInDisplayZone().dateComponents([.year, .month, .day], from: date)
    var components = DateComponents()
    components.year = civil.year
    components.month = civil.month
    components.day = civil.day
    guard let midnight = Self.wireCalendar.date(from: components) else { return 0 }
    return Int64((midnight.timeIntervalSince1970 / Self.secondsPerDay).rounded(.down))
  }

  /// The day number for a `DateComponents` UIKit handed over.
  ///
  /// The components carry their own calendar, so `date` resolves them in it;
  /// the view's calendar is the fallback for a set that did not.
  private func days(for components: DateComponents) -> Int64? {
    guard let date = components.date ?? calendarView.calendar.date(from: components) else {
      return nil
    }
    return days(for: date)
  }
}
