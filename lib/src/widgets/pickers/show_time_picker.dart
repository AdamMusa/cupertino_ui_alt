import 'package:flutter/widgets.dart';

import '../buttons/text_button.dart';
import '../dialogs/show_modal_bottom_sheet.dart';
import 'native_date_picker.dart';
import 'time_of_day.dart';

/// Material-API-compatible `showTimePicker`, presented in a native-themed
/// bottom sheet with a Done button, using UIDatePicker/NSDatePicker's
/// time mode. See [showDatePicker] for the same visual-idiom tradeoff.
Future<TimeOfDay?> showTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
}) {
  final now = DateTime.now();
  var selected = DateTime(now.year, now.month, now.day, initialTime.hour, initialTime.minute);
  return showModalBottomSheet<TimeOfDay>(
    context: context,
    builder: (context) {
      return SizedBox(
        height: 260,
        child: Column(
          children: [
            Expanded(
              child: NativeDatePicker(
                mode: NativeDatePickerMode.time,
                value: selected,
                onChanged: (date) => selected = date,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(
                    TimeOfDay(hour: selected.hour, minute: selected.minute),
                  ),
                  child: const Text('Done'),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
