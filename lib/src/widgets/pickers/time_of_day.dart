import 'package:flutter/widgets.dart';

/// Minimal mirror of Material's `TimeOfDay` (defined in material.dart,
/// which this package deliberately never imports).
@immutable
class TimeOfDay {
  const TimeOfDay({required this.hour, required this.minute});

  final int hour;
  final int minute;
}
