import 'package:flutter/widgets.dart';

import '../../platform_view/native_control_view.dart';

enum NativeDatePickerMode { date, time, dateAndTime }

/// Shared native date/time control (UIDatePicker on iOS, NSDatePicker on
/// macOS) backing [showDatePicker] and [showTimePicker].
class NativeDatePicker extends StatefulWidget {
  const NativeDatePicker({
    super.key,
    required this.mode,
    required this.value,
    required this.onChanged,
    this.minimumDate,
    this.maximumDate,
  });

  final NativeDatePickerMode mode;
  final DateTime value;
  final ValueChanged<DateTime>? onChanged;
  final DateTime? minimumDate;
  final DateTime? maximumDate;

  @override
  State<NativeDatePicker> createState() => _NativeDatePickerState();
}

class _NativeDatePickerState extends State<NativeDatePicker> {
  MethodChannel? _channel;

  @override
  void didUpdateWidget(NativeDatePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _channel?.invokeMethod<void>('setProperties', _properties);
  }

  Map<String, dynamic> get _properties => {
        'mode': widget.mode.name,
        'valueMillis': widget.value.millisecondsSinceEpoch,
        'minMillis': widget.minimumDate?.millisecondsSinceEpoch,
        'maxMillis': widget.maximumDate?.millisecondsSinceEpoch,
      };

  Future<dynamic> _onMethodCall(MethodCall call) async {
    if (call.method == 'onChanged') {
      widget.onChanged?.call(DateTime.fromMillisecondsSinceEpoch(call.arguments as int));
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 216,
      child: NativeControlView(
        viewType: 'cupertino_ui_alt/date_picker',
        creationParams: _properties,
        onPlatformViewCreated: (channel) {
          _channel = channel;
          channel.setMethodCallHandler(_onMethodCall);
        },
      ),
    );
  }
}
