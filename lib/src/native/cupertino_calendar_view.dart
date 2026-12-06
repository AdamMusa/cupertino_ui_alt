// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../date_picker.dart';
/// @docImport '../global_cupertino_localizations.dart';
/// @docImport 'cupertino_page_control.dart';
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../colors.dart';
import '../icons.dart';
import '../localizations.dart';
import '../theme.dart';
import 'backends/native_calendar_view.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';

/// The width of the painted month grid: seven 36-point cells.
///
/// These metrics are this package's own, not a system measurement.
/// `UICalendarView` publishes no cell size, no row height and no font, and
/// `NSDatePicker` publishes only a whole-control intrinsic size (138.5 x 148,
/// measured). So there is nothing here to borrow, and these are chosen to read
/// well at a Cupertino text size rather than to match either system control
/// point for point.
///
/// The grid does not grow past this in a wider box. A cell is square, so a
/// grid that filled its parent's width would be as tall as six sevenths of
/// that width — a calendar in a full-width column would be taller than the
/// screen. It shrinks in a narrower or shorter box, and nowhere else.
const double _kNaturalWidth = 252.0;

/// The box an `NSDatePicker` in its calendar style occupies, and draws in.
///
/// `intrinsicContentSize` on macOS 27, for `.clockAndCalendar` with
/// `.yearMonthDay`: 138.5 x 148, the same at `mini`, `small`, `regular` and
/// `large`. Adding `.hourMinute` widens it to 275.5 and leaves the height
/// alone, which is the clock drawn beside the month rather than a bigger
/// month.
///
/// **The control draws at this size whatever frame it is given.** Measured:
/// installing the picker stretched to the Flutter box rather than centred in
/// it -- `fill: .both` against `fill: .intrinsic` -- moves nothing on screen,
/// because `NSDatePicker` lays its month grid out at its own size and ignores
/// the rest. So on macOS the box has to come down to the control; the control
/// will not come up to the box.
///
/// That is why this widget is the one place where [NativeMeasuredView] is not
/// handed the painted subtree. Everywhere else the painted tree is upstream's
/// and the system control matches it to within a point. Here the painted
/// metrics are this package's own (see [_kNaturalWidth]) and nothing obliges
/// them to agree, so sizing the native path from them left a 138.5 x 148
/// calendar adrift in a 252 x 272 hole with the caller's next widget pushed a
/// hundred points below it.
///
/// There is no counterpart on iOS: `UICalendarView` publishes no intrinsic
/// size and does fill the box it is given, so that path still measures from
/// the painted grid.
const double kCupertinoMacCalendarWidth = 138.5;

/// The height of that box. See [kCupertinoMacCalendarWidth].
const double kCupertinoMacCalendarHeight = 148.0;

/// The height of the month title and its two paging chevrons.
const double _kHeaderHeight = 36.0;

/// The height of the row of weekday initials.
const double _kWeekdayHeight = 20.0;

/// How many week rows the grid always draws.
///
/// Six, always, even for a month that fits in four or five. A month grid whose
/// height followed its own week count would change this widget's box as the
/// user pages — and because the painted grid is what fixes the box the native
/// view is given, the native calendar would be resized every time the user
/// moved a month. Six rows is also the most any month needs, so nothing is
/// ever clipped.
const int _kWeekRows = 6;

/// The diameter of the selected day's filled circle, as a fraction of the
/// cell.
const double _kMarkerScale = 0.82;

/// A month of days: a real `UICalendarView` on iOS 16 and later, and a real
/// `NSDatePicker` in its calendar style on macOS.
///
/// There is no calendar in `package:cupertino_ui` — [CupertinoDatePicker] is a
/// wheel, which is a different control for a different job — so this widget's
/// API is this package's own design, as [CupertinoPageControl]'s is.
///
/// ```dart
/// CupertinoCalendarView(
///   selected: _day,
///   minimum: DateTime(2026, 1, 1),
///   maximum: DateTime(2026, 12, 31),
///   onSelected: (DateTime? day) => setState(() => _day = day),
/// )
/// ```
///
/// The widget is controlled: the native calendar reports the day the user
/// picked through [onSelected], and [selected] is what is actually shown.
/// Dropping the callback, or never writing the value back, leaves the calendar
/// where it was.
///
/// ## The macOS control is a counterpart, not an equivalent
///
/// On macOS this is an `NSDatePicker` with `datePickerStyle` set to
/// `.clockAndCalendar`, which is AppKit's month grid and the nearest thing a
/// Mac has. It is **not** a `UICalendarView` with a different skin, and the
/// differences are real rather than unimplemented:
///
///  * **No decorations.** `UICalendarView` can mark days with dots, images and
///    labels. `NSDatePicker` draws day numbers and nothing else. This widget
///    exposes no decoration API precisely because only one of the two could
///    honour it.
///  * **No multi-date selection.** `UICalendarSelectionMultiDate` exists on
///    iOS and has no AppKit counterpart, so the API here is one day or none.
///  * **No visible-month event.** [onVisibleMonthChanged] never fires on
///    macOS. Measured: `NSDatePickerCellDelegate` has exactly one method,
///    `datePickerCell:validateProposedDateValue:timeInterval:`, and nothing
///    public on `NSDatePicker` or `NSDatePickerCell` reports which month is on
///    screen. [visibleMonth] is ignored there for the same reason.
///  * **"Nothing selected" cannot be expressed.** `NSDatePicker.dateValue` is
///    a non-optional `Date` and refuses to be cleared — measured: assigning
///    `nil` to `objectValue`, on the picker and on its cell alike, leaves the
///    previous value in place. So a `null` [selected] shows today's month with
///    today marked on macOS, where on iOS it shows a calendar with no day
///    picked at all.
///  * **[tintColor] is inert.** Measured: `NSDatePicker` responds to neither
///    `tintColor` nor `contentTintColor`, and `setValue(_:forKey: "tintColor")`
///    raises `NSUnknownKeyException` — the class is not key-value coding
///    compliant for it. Its `textColor` is settable but changes nothing in the
///    calendar style, also measured: the control renders identically with
///    `textColor` set to `systemPink`. The selection colour on a Mac is the
///    system accent, which is the user's choice and not the app's.
///
/// ## Below iOS 16, and everywhere else
///
/// `UICalendarView` arrived in iOS 16, so on iOS 15 there is no factory
/// registered and [CupertinoNativeControl.calendarView] is filtered out of
/// [CupertinoNativeBackend.supportedControls]. There, on Android, under
/// `flutter test` and wherever the native backend is off, this widget paints
/// its own month grid — and unlike a web view or a map, a calendar is a grid
/// of day numbers, which is a thing a package can honestly draw. The painted
/// grid is a working calendar: it pages, it marks the selection, it greys the
/// days outside [minimum] and [maximum], and it reports taps.
///
/// It is also what fixes this widget's size on every platform. The native view
/// is laid out in the box the painted grid produced, as every control in this
/// package is; see [NativeMeasuredView].
///
/// Two honest limits of the painted grid, both of them localisation:
///
///  * **Its week always starts on Sunday.** Which day a week starts on is
///    CLDR's `firstDayOfWeek`, and there is no way to reach it from here.
///    [CupertinoLocalizations] does not publish it; `MaterialLocalizations`
///    does, but reaching into Material from a Cupertino package is not a
///    trade worth making; and `package:intl` carries the datum only behind
///    locale data the app may never have initialised — measured,
///    `DateFormat.localeExists` itself throws `LocaleDataException` for any
///    locale but `en_US` until `initializeDateFormatting` has run. The native
///    calendars start the week where the system's calendar does, so this is a
///    difference between the two paths and is called out rather than hidden.
///  * **Its weekday initials are read out of
///    [CupertinoLocalizations.datePickerDayOfMonth].** That method formats a
///    day number with an optional weekday name, and it is the only localised
///    weekday name a Cupertino app has. See `_weekdayInitial`.
///
/// The month name and the year in the header are
/// [CupertinoLocalizations.datePickerStandaloneMonth] and
/// [CupertinoLocalizations.datePickerYear], so they are properly localised in
/// an app that installs [GlobalCupertinoLocalizations.delegates] and US
/// English in one that does not.
///
/// ## Dates are days, not instants
///
/// A calendar selects a *day*. Every [DateTime] this widget takes or hands
/// back is read and written as the three fields `year`, `month` and `day` and
/// nothing else:
///
///  * a time of day is **ignored**: `DateTime(2026, 3, 15, 23, 30)` is the
///    15th, the same as `DateTime(2026, 3, 15)`;
///  * a UTC [DateTime] is read by its own UTC fields, so
///    `DateTime.utc(2026, 3, 15, 23, 30)` is also the 15th. The value is never
///    shifted into another zone, which is what would otherwise make a calendar
///    select the square next door for half the world;
///  * what comes back from [onSelected] is a **local** [DateTime] at midnight.
///    Local because it is what a caller compares against `DateTime.now()` and
///    formats for display; midnight because there is no other time of day a
///    day has.
///
/// The same rule crosses the channel, where a day is an integer count of days
/// since 1970-01-01 rather than a timestamp. See
/// [CupertinoCalendarDayCodec] for the arithmetic and why
/// [DateTime.difference] is not it.
///
/// See also:
///
///  * [CupertinoNativeControl.calendarView], which records the iOS 16 floor.
///  * [CupertinoDatePicker], the wheel, which is a different control.
class CupertinoCalendarView extends StatefulWidget {
  /// Creates a calendar showing [visibleMonth], with [selected] picked.
  const CupertinoCalendarView({
    super.key,
    this.selected,
    this.onSelected,
    this.minimum,
    this.maximum,
    this.visibleMonth,
    this.onVisibleMonthChanged,
    this.enabled = true,
    this.tintColor,
  });

  /// The chosen day, or null for a calendar with nothing picked.
  ///
  /// Read as a day and not as an instant; see the class documentation. Null is
  /// a real state on iOS — `UICalendarSelectionSingleDate.selectedDate` is
  /// optional — and cannot be expressed on macOS, where it shows today
  /// instead.
  final DateTime? selected;

  /// Called with the day the user picked, or null when they deselected one.
  ///
  /// Not called for a day that arrived through [selected]: a programmatic
  /// selection is something the caller already knows about, and echoing it
  /// back is how a controlled widget ends up in a loop.
  ///
  /// Null makes the whole calendar non-interactive — no selection and no
  /// paging — exactly as a null `onPageChanged` does to a
  /// [CupertinoPageControl]. That is stronger than it first looks, and it is
  /// deliberate: a native calendar nobody is listening to would keep whatever
  /// day the user tapped, while [selected] still said null, and nothing would
  /// ever push the two back together. A caller who wants paging without
  /// selection passes a callback that ignores its argument.
  final ValueChanged<DateTime?>? onSelected;

  /// The earliest day that may be picked, or null for no limit.
  ///
  /// On iOS this is the start of `UICalendarView.availableDateRange`, so UIKit
  /// draws the days before it as unselectable. On macOS it is
  /// `NSDatePicker.minDate`, which **clamps the value rather than greying the
  /// days** — measured: with `minDate` at the 10th, assigning the 1st leaves
  /// `dateValue` on the 10th, and the drawn grid is pixel-for-pixel the same
  /// as one with no range at all.
  final DateTime? minimum;

  /// The latest day that may be picked, or null for no limit.
  ///
  /// `UICalendarView.availableDateRange`'s end, and `NSDatePicker.maxDate`.
  /// The same measured difference as [minimum].
  final DateTime? maximum;

  /// The month to show, or null to let the calendar page itself.
  ///
  /// Only the year and month are read; the day is ignored. Passing a value
  /// makes the shown month a controlled property: paging calls
  /// [onVisibleMonthChanged] and the calendar moves when — and only when — the
  /// caller passes the new month back. Leaving it null lets the calendar keep
  /// its own place, which is what `UICalendarView` does when
  /// `visibleDateComponents` is never assigned.
  ///
  /// Ignored on macOS, where `NSDatePicker` has no equivalent: its visible
  /// month follows its selection and there is no public way to scroll it.
  final DateTime? visibleMonth;

  /// Called with the first of the month the calendar moved to.
  ///
  /// iOS and the painted grid only. `UICalendarView`'s
  /// `calendarView(_:didChangeVisibleDateComponentsFrom:)` is iOS 16.2, and
  /// AppKit publishes nothing at all for this.
  final ValueChanged<DateTime>? onVisibleMonthChanged;

  /// Whether the calendar responds to touches at all.
  ///
  /// False stops selection *and* paging. Neither system class draws a
  /// disabled calendar differently on its own — `UICalendarView` has no
  /// enabled state in its header — so on iOS this is
  /// `isUserInteractionEnabled` and nothing more. `NSDatePicker.isEnabled`
  /// does dim its day numbers — measured, 1,889 pixels of a 139 x 148 control
  /// change between an enabled rendering and a disabled one.
  ///
  /// A null [onSelected] has the same effect as setting this false, for the
  /// reason given there.
  final bool enabled;

  /// The colour of the selected day's marker.
  ///
  /// Null is the ambient [CupertinoThemeData.primaryColor] on the painted
  /// grid and the system's own tint on iOS. Inert on macOS; see the class
  /// documentation.
  final Color? tintColor;

  @override
  State<CupertinoCalendarView> createState() => _CupertinoCalendarViewState();
}

class _CupertinoCalendarViewState extends State<CupertinoCalendarView> {
  /// The month the painted grid is showing while [CupertinoCalendarView
  /// .visibleMonth] is null.
  ///
  /// Only ever read on the uncontrolled path. When the caller does pass a
  /// month, that one wins and this is not consulted — which is what makes
  /// passing one actually control the widget rather than merely seed it.
  late DateTime _month = _firstOfMonth(
    widget.visibleMonth ?? widget.selected ?? DateTime.now(),
  );

  @override
  void didUpdateWidget(CupertinoCalendarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A controlled month that moved is also where an uncontrolled grid should
    // resume from if the caller later stops passing one.
    if (widget.visibleMonth != null && widget.visibleMonth != oldWidget.visibleMonth) {
      _month = _firstOfMonth(widget.visibleMonth!);
    }
  }

  /// The first of the month [date] falls in, at local midnight.
  static DateTime _firstOfMonth(DateTime date) => DateTime(date.year, date.month);

  /// [date] with its time of day dropped, as a local [DateTime].
  ///
  /// The fields are taken as written, so a UTC [DateTime] keeps its UTC date
  /// rather than being shifted into the local zone. See the class
  /// documentation.
  static DateTime? _day(DateTime? date) {
    if (date == null) {
      return null;
    }
    return DateTime(date.year, date.month, date.day);
  }

  void _handleMonthChanged(DateTime month) {
    final DateTime first = _firstOfMonth(month);
    if (widget.visibleMonth == null) {
      setState(() => _month = first);
    }
    widget.onVisibleMonthChanged?.call(first);
  }

  @override
  Widget build(BuildContext context) {
    final DateTime? selected = _day(widget.selected);
    final DateTime? minimum = _day(widget.minimum);
    final DateTime? maximum = _day(widget.maximum);
    final DateTime month = _firstOfMonth(widget.visibleMonth ?? _month);

    // One rule for both paths: a calendar is live when it is enabled and
    // somebody is listening for the day. See [onSelected].
    final bool live = widget.enabled && widget.onSelected != null;

    _PaintedCalendar painted({required bool interactive}) {
      return _PaintedCalendar(
        month: month,
        selected: selected,
        minimum: minimum,
        maximum: maximum,
        enabled: live && interactive,
        tintColor: widget.tintColor,
        onSelected: live && interactive ? widget.onSelected : null,
        onMonthChanged: live && interactive ? _handleMonthChanged : null,
      );
    }

    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.calendarView,
    )) {
      return painted(interactive: true);
    }
    // The measuring copy is the non-interactive one: the geometry is the same,
    // and it is never painted or hit-tested, so giving it callbacks would only
    // be a second calendar listening for taps that cannot reach it.
    //
    // Except on macOS, where the real control has a size of its own and does
    // not take the one it is offered: see [kCupertinoMacCalendarWidth].
    return NativeMeasuredView(
      sizedBy: defaultTargetPlatform == TargetPlatform.macOS
          ? const SizedBox(
              width: kCupertinoMacCalendarWidth,
              height: kCupertinoMacCalendarHeight,
            )
          : painted(interactive: false),
      child: NativeCupertinoCalendarView(
        selected: selected,
        minimum: minimum,
        maximum: maximum,
        visibleMonth: month,
        enabled: live,
        tintColor: widget.tintColor,
        onSelected: widget.onSelected,
        onVisibleMonthChanged: _handleMonthChanged,
      ),
    );
  }
}

/// The month grid, drawn by this package where there is no system calendar to
/// embed.
///
/// Also the measure for the native one; see [NativeMeasuredView].
class _PaintedCalendar extends StatelessWidget {
  const _PaintedCalendar({
    required this.month,
    required this.selected,
    required this.minimum,
    required this.maximum,
    required this.enabled,
    required this.tintColor,
    required this.onSelected,
    required this.onMonthChanged,
  });

  /// The first of the month on show, at local midnight.
  final DateTime month;

  /// The picked day, already stripped of its time of day.
  final DateTime? selected;

  final DateTime? minimum;
  final DateTime? maximum;
  final bool enabled;
  final Color? tintColor;

  /// Null for the copy that only measures, and for a calendar whose owner is
  /// not listening.
  final ValueChanged<DateTime?>? onSelected;

  /// Null for the copy that only measures.
  final ValueChanged<DateTime>? onMonthChanged;

  /// The localised initial for [weekday], where 1 is Monday as
  /// [DateTime.weekday] numbers it.
  ///
  /// [CupertinoLocalizations] has no weekday names of its own. What it does
  /// have is [CupertinoLocalizations.datePickerDayOfMonth], which formats a
  /// day number *with* a weekday name when it is given one, and both
  /// implementations an app can have build that string the same way: the
  /// default US English one as `' $weekday $day '`, and the `intl`-backed
  /// [GlobalCupertinoLocalizations] as `'$weekday $day'`. So the weekday name
  /// is the first whitespace-separated token, and the day number — which is
  /// the only other token — is what is left.
  ///
  /// This is the one place in the package that reads a piece out of a
  /// localised string rather than being given it, and it is here because the
  /// alternative is a column of letters this package wrote in English. A
  /// [CupertinoLocalizations] that formatted the two the other way round would
  /// put a day number in the header; the day cells and the month title would
  /// still be right, and nothing would throw.
  static String _weekdayInitial(CupertinoLocalizations localizations, int weekday) {
    final String formatted = localizations.datePickerDayOfMonth(1, weekday);
    for (final String token in formatted.split(' ')) {
      if (token.isNotEmpty && token != '1') {
        // One grapheme would be the true "initial", but a locale whose weekday
        // names are not alphabetic — Japanese writes them as a single
        // character already — is better served by the first character of the
        // name than by a slice of it, and `characters` is not a dependency
        // here. Two is the common Cupertino abbreviation and fits the cell.
        return token.length <= 2 ? token : token.substring(0, 2);
      }
    }
    return '';
  }

  /// How many days [month] has.
  ///
  /// Day zero of the next month is the last day of this one, which is how
  /// [DateTime]'s own normalisation answers this without a leap-year rule.
  static int _daysInMonth(DateTime month) => DateTime(month.year, month.month + 1, 0).day;

  /// Whether [day] is inside [minimum] and [maximum].
  bool _isInRange(DateTime day) {
    if (minimum != null && day.isBefore(minimum!)) {
      return false;
    }
    if (maximum != null && day.isAfter(maximum!)) {
      return false;
    }
    return true;
  }

  /// Whether any day of [candidate]'s month can be reached.
  ///
  /// A month entirely before [minimum] or after [maximum] is one the chevron
  /// should not offer, which is also what `UICalendarView` does with a month
  /// outside its `availableDateRange`.
  bool _isMonthReachable(DateTime candidate) {
    final DateTime first = DateTime(candidate.year, candidate.month);
    final DateTime last = DateTime(candidate.year, candidate.month, _daysInMonth(first));
    if (minimum != null && last.isBefore(minimum!)) {
      return false;
    }
    if (maximum != null && first.isAfter(maximum!)) {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final CupertinoLocalizations localizations =
        Localizations.of<CupertinoLocalizations>(context, CupertinoLocalizations) ??
        const DefaultCupertinoLocalizations();
    final CupertinoThemeData theme = CupertinoTheme.of(context);
    final Color tint = tintColor ?? theme.primaryColor;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double chrome = _kHeaderHeight + _kWeekdayHeight;
        double cell = math.min(
          constraints.hasBoundedWidth ? constraints.maxWidth : _kNaturalWidth,
          _kNaturalWidth,
        ) /
            7.0;
        // A box shorter than the cells that width produced shrinks them
        // further, so the grid never overflows a parent that measured it.
        if (constraints.hasBoundedHeight) {
          cell = math.min(cell, math.max(constraints.maxHeight - chrome, 0.0) / _kWeekRows);
        }
        final double width = cell * 7.0;
        return SizedBox(
          width: width,
          height: chrome + _kWeekRows * cell,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _buildHeader(context, localizations, theme, cell),
              _buildWeekdays(context, localizations, cell),
              ..._buildWeeks(context, localizations, tint, cell),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(
    BuildContext context,
    CupertinoLocalizations localizations,
    CupertinoThemeData theme,
    double cell,
  ) {
    final DateTime previous = DateTime(month.year, month.month - 1);
    final DateTime next = DateTime(month.year, month.month + 1);
    final Color label = CupertinoColors.label.resolveFrom(context);
    final Color inactive = CupertinoColors.tertiaryLabel.resolveFrom(context);
    Widget chevron(IconData icon, DateTime target) {
      final bool active = enabled && onMonthChanged != null && _isMonthReachable(target);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: active ? () => onMonthChanged!(target) : null,
        child: SizedBox(
          width: _kHeaderHeight,
          height: _kHeaderHeight,
          child: Center(
            child: Icon(icon, size: 18.0, color: active ? theme.primaryColor : inactive),
          ),
        ),
      );
    }

    return SizedBox(
      height: _kHeaderHeight,
      child: Row(
        children: <Widget>[
          const SizedBox(width: 6.0),
          Expanded(
            child: Text(
              '${localizations.datePickerStandaloneMonth(month.month)} '
              '${localizations.datePickerYear(month.year)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.textStyle.copyWith(
                fontSize: 17.0,
                fontWeight: FontWeight.w600,
                color: label,
              ),
            ),
          ),
          chevron(CupertinoIcons.chevron_back, previous),
          chevron(CupertinoIcons.chevron_forward, next),
        ],
      ),
    );
  }

  Widget _buildWeekdays(
    BuildContext context,
    CupertinoLocalizations localizations,
    double cell,
  ) {
    return SizedBox(
      height: _kWeekdayHeight,
      child: Row(
        children: <Widget>[
          for (int column = 0; column < 7; column += 1)
            SizedBox(
              width: cell,
              child: Center(
                child: Text(
                  // Column 0 is Sunday; see the class documentation on why the
                  // week always starts there. DateTime numbers Sunday 7.
                  _weekdayInitial(localizations, column == 0 ? DateTime.sunday : column),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w600,
                    color: CupertinoColors.secondaryLabel.resolveFrom(context),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildWeeks(
    BuildContext context,
    CupertinoLocalizations localizations,
    Color tint,
    double cell,
  ) {
    // `DateTime.weekday` is 1..7 for Monday..Sunday, and column 0 is Sunday,
    // so Sunday's offset is 0 and Monday's is 1 — which is `weekday % 7`.
    final int leading = month.weekday % 7;
    final int days = _daysInMonth(month);
    final DateTime today = DateTime.now();
    final DateTime todayDay = DateTime(today.year, today.month, today.day);
    return <Widget>[
      for (int row = 0; row < _kWeekRows; row += 1)
        SizedBox(
          height: cell,
          child: Row(
            children: <Widget>[
              for (int column = 0; column < 7; column += 1)
                SizedBox(
                  width: cell,
                  child: _buildDay(
                    context: context,
                    localizations: localizations,
                    tint: tint,
                    cell: cell,
                    // Days before the first and after the last are the
                    // neighbouring months', drawn greyed where they fall in
                    // the grid rather than left blank — which is what both
                    // system calendars do.
                    date: DateTime(month.year, month.month, row * 7 + column + 1 - leading),
                    inMonth: row * 7 + column >= leading && row * 7 + column - leading < days,
                    today: todayDay,
                  ),
                ),
            ],
          ),
        ),
    ];
  }

  Widget _buildDay({
    required BuildContext context,
    required CupertinoLocalizations localizations,
    required Color tint,
    required double cell,
    required DateTime date,
    required bool inMonth,
    required DateTime today,
  }) {
    final bool selectable = inMonth && enabled && onSelected != null && _isInRange(date);
    final bool isSelected = selected != null && selected == date;
    final bool isToday = date == today;
    final Color foreground;
    if (isSelected) {
      foreground = CupertinoColors.white;
    } else if (!inMonth || !_isInRange(date)) {
      foreground = CupertinoColors.tertiaryLabel.resolveFrom(context);
    } else if (isToday) {
      foreground = tint;
    } else {
      foreground = CupertinoColors.label.resolveFrom(context);
    }
    final double marker = cell * _kMarkerScale;
    return Semantics(
      button: selectable,
      selected: isSelected,
      label: localizations.datePickerMediumDate(date),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Tapping the day that is already picked deselects it, which is what
        // `UICalendarSelectionSingleDate` does and why its delegate's date is
        // nullable.
        onTap: selectable ? () => onSelected!(isSelected ? null : date) : null,
        child: Center(
          child: SizedBox.square(
            dimension: marker,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? tint : const Color(0x00000000),
              ),
              child: Center(
                child: Text(
                  '${date.day}',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 15.0,
                    fontWeight: isSelected || isToday ? FontWeight.w600 : FontWeight.w400,
                    color: foreground,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
