import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// These check the Dart-level API shape only (constructor params match
// Material's). Full widget-tree pumping needs a real platform view, which
// isn't available under flutter_test's default harness -- exercise that
// manually via the example app on a simulator/device instead.
void main() {
  test('ElevatedButton mirrors the Material constructor shape', () {
    final button = ElevatedButton(onPressed: () {}, child: const Text('Go'));
    expect(button.onPressed, isNotNull);
    expect(button.child, isA<Text>());
  });

  test('TextButton and OutlinedButton accept onPressed/child like Material', () {
    final text = TextButton(onPressed: null, child: const Text('Text'));
    final outlined = OutlinedButton(onPressed: null, child: const Text('Outlined'));
    expect(text.onPressed, isNull);
    expect(outlined.onPressed, isNull);
  });

  test('IconButton accepts an icon widget and onPressed like Material', () {
    const iconButton = IconButton(icon: Icon(IconData(0xe5ca)), onPressed: null);
    expect(iconButton.onPressed, isNull);
  });
}
