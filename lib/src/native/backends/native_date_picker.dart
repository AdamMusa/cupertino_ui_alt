// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../date_picker.dart';
library;

import 'package:flutter/widgets.dart';

import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Which `UIDatePicker.Mode` a picker runs in.
enum NativeDatePickerMode {
  /// Hours and minutes. `UIDatePicker.Mode.time`.
  time,

  /// A calendar date. `UIDatePicker.Mode.date`.
  date,

  /// Both. `UIDatePicker.Mode.dateAndTime`.
  dateAndTime,

  /// A countdown duration, for [CupertinoTimerPicker].
  /// `UIDatePicker.Mode.countDownTimer`.
  countDownTimer,
}

/// Renders a [CupertinoDatePicker] or a [CupertinoTimerPicker] as a real
/// `UIDatePicker` (iOS) or `NSDatePicker` (macOS).
///
/// ## Why this one is worth embedding
///
/// The wheel picker is the hardest Cupertino widget to paint convincingly:
/// upstream reproduces it with a `ListWheelScrollView` per column, the column
/// widths estimated by measuring localised strings, and the whole arrangement
/// re-derived for each of the four modes and each locale's date order. All of
/// that is the system's own job in `UIDatePicker`, which also knows the
/// locale's calendar, its era, its AM/PM placement and its accessibility
/// behaviour.
///
/// ## Uncontrolled, like the widget it backs
///
/// [CupertinoDatePicker] takes an `initialDateTime` and reports changes; it
/// does not accept a later date pushed in from above, and neither does this.
/// The initial value is captured once and sent as a creation parameter, so a
/// rebuild cannot snap the wheels back under the user's finger. [minimumDate]
/// and [maximumDate] are live, because narrowing the range has to take effect.
class NativeCupertinoDatePicker extends StatefulWidget {
  /// Creates the native backing for a date, time or countdown picker.
  const NativeCupertinoDatePicker({
    super.key,
    required this.mode,
    required this.initialMilliseconds,
    required this.onMillisecondsChanged,
    this.minimumDate,
    this.maximumDate,
    this.minuteInterval = 1,
    this.backgroundColor,
  });

  /// Which mode the native picker runs in.
  final NativeDatePickerMode mode;

  /// The value the picker starts at.
  ///
  /// Milliseconds since the epoch for a date or time picker, and a plain count
  /// of milliseconds for [NativeDatePickerMode.countDownTimer], which is a
  /// duration rather than an instant. The two call sites convert, because only
  /// they know which one they meant.
  final int initialMilliseconds;

  /// Called whenever the user moves the picker, in the same units as
  /// [initialMilliseconds].
  final ValueChanged<int> onMillisecondsChanged;

  /// The earliest value the picker allows.
  final DateTime? minimumDate;

  /// The latest value the picker allows.
  final DateTime? maximumDate;

  /// The granularity of the minute wheel. Maps to
  /// `UIDatePicker.minuteInterval`.
  final int minuteInterval;

  /// A colour painted behind the picker.
  final Color? backgroundColor;

  /// Why a [CupertinoDatePicker] configuration cannot be rendered by a system
  /// date picker, or null if it can.
  ///
  /// Everything listed here is a knob on Flutter's wheel rather than on the
  /// system control. `UIDatePicker` lays its columns out from the locale, so a
  /// caller who overrode the column order, the row height, the selection
  /// overlay or the clock format is asking for something it cannot do, and
  /// those pickers keep upstream's implementation.
  static String? datePickerFallbackReason({
    required Object mode,
    required bool use24hFormat,
    required bool systemUses24hFormat,
    required Object? dateOrder,
    required bool showDayOfWeek,
    required bool showTimeSeparator,
    required double itemExtent,
    required double defaultItemExtent,
    required Object? selectionOverlayBuilder,
    required Object? selectableDayPredicate,
    required bool reportsOnScrollEnd,
    required bool isMonthYear,
    required int minuteInterval,
  }) {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      // UIDatePicker has no month-and-year mode.
      'the monthYear mode has no UIDatePicker equivalent': isMonthYear,
      // UIDatePicker takes the clock format from the user's settings, and
      // upstream's default is 12-hour regardless of them.
      'use24hFormat disagrees with the system clock setting':
          use24hFormat != systemUses24hFormat,
      'dateOrder overrides the locale\'s column order': dateOrder != null,
      'showDayOfWeek is not something UIDatePicker can be asked for': showDayOfWeek,
      'showTimeSeparator is not something UIDatePicker can be asked for': showTimeSeparator,
      'itemExtent is not the default row height': itemExtent != defaultItemExtent,
      'selectionOverlayBuilder replaces the selection highlight':
          selectionOverlayBuilder != null,
      // UIDatePicker's range is a pair of dates; it cannot ask a predicate
      // about each day.
      'selectableDayPredicate cannot be expressed as a date range':
          selectableDayPredicate != null,
      // UIDatePicker reports every change as the wheel turns.
      'changeReportingBehavior is onScrollEnd': reportsOnScrollEnd,
      // NSDatePicker picks its fields from datePickerElements and has no
      // minute granularity.
      'minuteInterval has no NSDatePicker equivalent':
          CupertinoNativeBackend.isAppKit && minuteInterval != 1,
    });
  }

  /// Why a [CupertinoTimerPicker] configuration cannot be rendered by a system
  /// countdown picker, or null if it can.
  static String? timerPickerFallbackReason({
    required bool isHoursAndMinutes,
    required int secondInterval,
    required bool isCentred,
    required double itemExtent,
    required double defaultItemExtent,
    required Object? selectionOverlayBuilder,
    required bool reportsOnScrollEnd,
  }) {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      // UIDatePicker.countDownTimer is hours and minutes. It has no seconds
      // wheel, so the hms and ms modes have nothing to map onto.
      'only the hm mode has a countDownTimer equivalent': !isHoursAndMinutes,
      'secondInterval has no countDownTimer equivalent': secondInterval != 1,
      'alignment is not the centre': !isCentred,
      'itemExtent is not the default row height': itemExtent != defaultItemExtent,
      'selectionOverlayBuilder replaces the selection highlight':
          selectionOverlayBuilder != null,
      'changeReportingBehavior is onScrollEnd': reportsOnScrollEnd,
    });
  }

  @override
  State<NativeCupertinoDatePicker> createState() => _NativeCupertinoDatePickerState();
}

class _NativeCupertinoDatePickerState extends State<NativeCupertinoDatePicker> {
  /// The initial value, captured once.
  ///
  /// Read lazily and never again, so a rebuild carrying a different
  /// `initialMilliseconds` cannot move the wheels under the user's finger.
  /// That matches upstream, whose own state also reads it once.
  late final int _initialMillis = widget.initialMilliseconds;

  void _handleEvent(String event, Object? arguments) {
    if (event != 'onChanged') {
      return;
    }
    final int? millis = switch (arguments) {
      final int value => value,
      final double value => value.round(),
      _ => null,
    };
    if (millis == null) {
      return;
    }
    widget.onMillisecondsChanged(millis);
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, Object?> properties = <String, Object?>{
      ...NativeCodec.themeProperties(context),
      'mode': widget.mode.name,
      'initialMilliseconds': _initialMillis,
      'minimumDate': widget.minimumDate?.millisecondsSinceEpoch,
      'maximumDate': widget.maximumDate?.millisecondsSinceEpoch,
      'minuteInterval': widget.minuteInterval,
      'backgroundColor': NativeCodec.encodeColor(widget.backgroundColor, context),
      'locale': Localizations.maybeLocaleOf(context)?.toLanguageTag(),
      'textDirection': NativeCodec.encodeTextDirection(Directionality.of(context)),
    };

    // No SizedBox: upstream's picker fills the box it is given, and so does
    // UIDatePicker in its wheels style.
    return NativeControlView(
      control: widget.mode == NativeDatePickerMode.countDownTimer
          ? CupertinoNativeControl.timerPicker
          : CupertinoNativeControl.datePicker,
      properties: properties,
      onEvent: _handleEvent,
    );
  }
}
