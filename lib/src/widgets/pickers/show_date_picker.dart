import 'package:flutter/widgets.dart';

import '../buttons/text_button.dart';
import '../dialogs/show_modal_bottom_sheet.dart';
import 'native_date_picker.dart';

/// Material-API-compatible `showDatePicker`, presented in a native-themed
/// bottom sheet with a Done button. Material shows a full calendar-grid
/// picker; this uses the native date-wheel UIDatePicker/NSDatePicker
/// instead -- a deliberate visual deviation toward each platform's own
/// picker idiom, same tradeoff as [showTimePicker].
Future<DateTime?> showDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  var selected = initialDate;
  return showModalBottomSheet<DateTime>(
    context: context,
    builder: (context) {
      return SizedBox(
        height: 260,
        child: Column(
          children: [
            Expanded(
              child: NativeDatePicker(
                mode: NativeDatePickerMode.date,
                value: selected,
                minimumDate: firstDate,
                maximumDate: lastDate,
                onChanged: (date) => selected = date,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(selected),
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
