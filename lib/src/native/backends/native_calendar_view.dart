// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_calendar_view.dart';
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Turns a [DateTime] into the day number [NativeCalendarDate] carries, and
/// back.
///
/// The schema sends a calendar day as a count of days since 1970-01-01 rather
/// than as a timestamp, because a calendar selects a *day* and a timestamp
/// forces every hop to choose a time of day and a zone to express it in. This
/// is the arithmetic that keeps the two sides agreeing about which square is
/// which, and it is worth being exact about, because an off-by-one here is a
/// calendar that selects yesterday for half the planet.
///
/// ## The rule
///
/// A [DateTime] is read as the three fields `year`, `month` and `day` **as it
/// reports them**, and nothing else:
///
///  * the time of day is dropped;
///  * `isUtc` is not consulted and no zone conversion happens. A UTC
///    [DateTime] reports its UTC fields and a local one reports its local
///    fields, and in both cases those fields are the date the caller wrote.
///    `DateTime(2026, 3, 15, 23, 30)` and `DateTime.utc(2026, 3, 15, 23, 30)`
///    are both the 15th, where converting either into the other's zone would
///    have made one of them the 16th.
///
/// Coming back the other way, a day number becomes a **local** [DateTime] at
/// midnight: local because it is what a caller compares against
/// `DateTime.now()`, midnight because a day has no other time.
///
/// ## Why not `DateTime.difference`
///
/// Because it measures elapsed time, not elapsed days, and a day that a
/// daylight-saving change made 23 or 25 hours long is not a whole day to
/// [Duration.inDays], which truncates. Measured in `America/EST` on this
/// machine, with 1970-01-01 as the origin:
///
/// ```text
/// 2026-03-15   exact = 20527   difference = 20526   DISAGREE
/// 2026-07-04   exact = 20638   difference = 20637   DISAGREE
/// 1970-07-01   exact =   181   difference =   180   DISAGREE
/// ```
///
/// Every date inside daylight-saving time is off by one. So the conversion
/// goes through [DateTime.utc], whose epoch milliseconds are an exact multiple
/// of a day for any midnight because UTC has no transitions at all.
abstract final class CupertinoCalendarDayCodec {
  /// The number of days from 1970-01-01 to [date]'s own calendar date.
  static int days(DateTime date) {
    return DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }

  /// The local [DateTime] at midnight on the day [days] counts to.
  static DateTime date(int days) {
    final DateTime utc = DateTime.fromMillisecondsSinceEpoch(
      days * Duration.millisecondsPerDay,
      isUtc: true,
    );
    return DateTime(utc.year, utc.month, utc.day);
  }

  /// [date] as the wire type, or null for "the caller named nothing here".
  static NativeCalendarDate? encode(DateTime? date) {
    if (date == null) {
      return null;
    }
    return NativeCalendarDate(daysSinceEpoch: days(date));
  }

  /// The day [wire] names, or null when it names none.
  ///
  /// [NativeCalendarDate.daysSinceEpoch] is nullable in the generated code
  /// because every Pigeon field is, and here that nullability is load-bearing
  /// rather than incidental: `CalendarViewEvents.onSelected` takes a
  /// non-optional [NativeCalendarDate] whose day number is null when the user
  /// cleared the selection.
  static DateTime? decode(NativeCalendarDate? wire) {
    final int? days = wire?.daysSinceEpoch;
    return days == null ? null : date(days);
  }
}

/// Embeds the real `UICalendarView` or `NSDatePicker` behind a
/// [CupertinoCalendarView].
///
/// Not a public widget: [CupertinoCalendarView] builds it where
/// [CupertinoNativeControl.calendarView] has a backend and paints its own
/// month grid everywhere else.
///
/// There is no `fallbackReason` here. Every field of
/// [CalendarViewProperties] lands on the real class on iOS, and the two that
/// cannot on macOS — `visibleMonth` and `tintColor` — are documented as inert
/// there rather than dragging the whole widget onto the painted path; see
/// [CupertinoCalendarView] for the measurements behind that.
class NativeCupertinoCalendarView extends StatefulWidget {
  /// Creates the native backing for a [CupertinoCalendarView].
  const NativeCupertinoCalendarView({
    super.key,
    required this.selected,
    required this.minimum,
    required this.maximum,
    required this.visibleMonth,
    required this.enabled,
    required this.tintColor,
    required this.onSelected,
    required this.onVisibleMonthChanged,
  });

  /// The picked day, already stripped of its time of day, or null for none.
  final DateTime? selected;

  /// The first selectable day, or null for no limit.
  final DateTime? minimum;

  /// The last selectable day, or null for no limit.
  final DateTime? maximum;

  /// The month to show, as its first day.
  ///
  /// Never null: [CupertinoCalendarView] always knows which month it is
  /// showing, whether the caller named one or the widget is keeping its own
  /// place, so the native view is always told rather than left to choose.
  final DateTime visibleMonth;

  /// Whether the calendar takes touches at all.
  final bool enabled;

  /// The selection colour, or null for the system's own. Inert on macOS.
  final Color? tintColor;

  /// Called with the day the user picked, or null when they cleared it.
  final ValueChanged<DateTime?>? onSelected;

  /// Called with the first of the month the user paged to. iOS only.
  final ValueChanged<DateTime> onVisibleMonthChanged;

  @override
  State<NativeCupertinoCalendarView> createState() => _NativeCupertinoCalendarViewState();
}

class _NativeCupertinoCalendarViewState extends State<NativeCupertinoCalendarView>
    implements CalendarViewEvents {
  NativePropertyPush<CalendarViewProperties> _bind(String suffix) {
    CalendarViewEvents.setUp(this, messageChannelSuffix: suffix);
    return CalendarViewApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    CalendarViewEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onSelected(NativeCalendarDate date) {
    // The native side has already moved its own marker, and it only sends this
    // for a selection the user made — never for one pushed down from here. The
    // parent decides whether the day it names is the day that gets shown, and
    // the rebuild pushes the authoritative value back down.
    widget.onSelected?.call(CupertinoCalendarDayCodec.decode(date));
  }

  @override
  void onVisibleMonthChanged(NativeCalendarDate month) {
    final DateTime? first = CupertinoCalendarDayCodec.decode(month);
    if (first == null) {
      // The schema's type says a month is a day number, and a month with no
      // day number is not a month. Nothing on either platform produces one;
      // dropping it is cheaper than inventing a date for it.
      return;
    }
    widget.onVisibleMonthChanged(first);
  }

  @override
  Widget build(BuildContext context) {
    final CalendarViewProperties properties = CalendarViewProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      selected: CupertinoCalendarDayCodec.encode(widget.selected),
      minimum: CupertinoCalendarDayCodec.encode(widget.minimum),
      maximum: CupertinoCalendarDayCodec.encode(widget.maximum),
      visibleMonth: CupertinoCalendarDayCodec.encode(widget.visibleMonth),
      enabled: widget.enabled,
      tintColor: NativeCodec.encodeColor(widget.tintColor, context),
    );

    return NativeControlView<CalendarViewProperties>(
      control: CupertinoNativeControl.calendarView,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
      // A calendar that cannot be touched should not swallow a touch meant for
      // whatever it is sitting on, the same bargain CupertinoPageControl
      // makes. The native views stop tracking on their own as well.
      hitTestBehavior: widget.enabled
          ? PlatformViewHitTestBehavior.opaque
          : PlatformViewHitTestBehavior.transparent,
    );
  }
}
