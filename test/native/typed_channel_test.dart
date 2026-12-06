// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// Checks the typed platform channel, which upstream's suite cannot reach.
///
/// The native backend is off under `flutter test` — `CupertinoNativeBackend`
/// reads `FLUTTER_TEST` and falls back to the Flutter-painted implementation,
/// which is what lets `package:cupertino_ui`'s own 1964 tests run here
/// unmodified. The consequence is that not one of those tests sends a single
/// message over the channel, so the whole generated layer is invisible to
/// them. These tests cover the part of it that can be checked in-process.
///
/// There are three kinds, and they fail for different reasons.
///
/// The first round-trips every properties struct through the generated codec,
/// populated field by field. That is not a test of Pigeon — it is a test that
/// each field's type is one the codec actually carries, which is the thing
/// that would otherwise be discovered as a `PlatformException` on a device.
/// Each case also asserts the struct's field count, so a field added to
/// `pigeons/cupertino_native.dart` and not added here fails rather than
/// passing untested.
///
/// The second checks the empty struct, because null is the whole protocol: a
/// null field means "this widget has no value here" and the native side must
/// leave the system default alone. An all-null struct is what most controls
/// actually send for most of their fields.
///
/// The third checks that the Flutter enums this package converts from are
/// fully covered. `NativeCodec.fontWeight` and friends switch over types this
/// package does not own, and the failure mode of a Flutter release adding a
/// case is a value silently rounded to a default.
library;

import 'dart:typed_data' show ByteData;
import 'dart:ui' show Brightness;

import 'package:cupertino_ui_alt/src/native/generated/cupertino_native.g.dart';
import 'package:cupertino_ui_alt/src/native/native_codec.dart';
import 'package:cupertino_ui_alt/src/native/native_view.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sends [value] through the codec the platform view and every generated API
/// use, and returns what the other side would decode.
Object? roundTrip(Object? value) {
  final ByteData? bytes = NativeControlView.codec.encodeMessage(value);
  expect(bytes, isNotNull, reason: 'the codec encoded $value to nothing');
  return NativeControlView.codec.decodeMessage(bytes);
}

/// Asserts that [struct] survives the codec unchanged and has exactly
/// [fieldCount] fields.
///
/// Equality is Pigeon's generated deep `==`, so this compares every field and
/// every element of every nested list.
void expectSurvives(Object struct, {required int fieldCount}) {
  // `dynamic` here, in a file about not using dynamic: Pigeon's data classes
  // share no supertype and Dart has no reflection, so there is no typed way to
  // ask an arbitrary one of them for its field list. This is the only place
  // that matters, it is test-only, and the alternative is twenty-two
  // hand-written call sites that would each have to be kept in step by hand —
  // which is the thing this test exists to stop.
  final List<Object?> encoded = (struct as dynamic).encode() as List<Object?>;
  expect(
    encoded.length,
    fieldCount,
    reason:
        '${struct.runtimeType} has ${encoded.length} fields, not $fieldCount. '
        'A field was added to pigeons/cupertino_native.dart; populate it in '
        'this test and update the count, or it crosses the channel untested.',
  );
  expect(roundTrip(struct), struct);
}

void main() {
  group('the comparison these tests rely on can fail', () {
    // Everything above asserts that a struct equals itself after a round
    // trip. That is only worth anything if two structs that differ are
    // unequal — otherwise every test here would pass against a codec that
    // threw the payload away. Pigeon generates the `==`, so this is checking
    // that what it generated is a deep comparison and not identity.
    test('one differing field is enough', () {
      expect(
        SwitchProperties(value: true),
        isNot(SwitchProperties(value: false)),
      );
      expect(
        SwitchProperties(value: true),
        isNot(SwitchProperties()),
        reason: 'a set field must not compare equal to an absent one',
      );
    });

    test('a difference inside a nested struct is enough', () {
      expect(
        SwitchProperties(theme: NativeTheme(brightness: NativeBrightness.dark)),
        isNot(SwitchProperties(theme: NativeTheme(brightness: NativeBrightness.light))),
      );
    });

    test('a difference inside a nested list is enough', () {
      expect(
        SegmentedControlProperties(
          segments: <NativeSegment>[NativeSegment(title: 'Day')],
        ),
        isNot(
          SegmentedControlProperties(
            segments: <NativeSegment>[NativeSegment(title: 'Week')],
          ),
        ),
        reason:
            'this is the comparison NativeControlView uses to decide whether '
            'to push, so a segment title change that compared equal would '
            'never reach the control',
      );
      expect(
        SegmentedControlProperties(segments: <NativeSegment>[NativeSegment(title: 'Day')]),
        isNot(SegmentedControlProperties(segments: <NativeSegment>[])),
      );
    });

    test('equal structs really are equal, list contents included', () {
      expect(
        SegmentedControlProperties(
          segments: <NativeSegment>[NativeSegment(title: 'Day'), NativeSegment(symbol: 'calendar')],
          selectedIndex: 1,
        ),
        SegmentedControlProperties(
          segments: <NativeSegment>[NativeSegment(title: 'Day'), NativeSegment(symbol: 'calendar')],
          selectedIndex: 1,
        ),
        reason:
            'two separately built but identical structs must compare equal, or '
            'NativeControlView would push on every single rebuild',
      );
    });
  });

  group('every properties struct survives the generated codec', () {
    test('NativeTheme, and the shared value types', () {
      expectSurvives(
        NativeTheme(brightness: NativeBrightness.dark, textScaleFactor: 1.25),
        fieldCount: 2,
      );
      expectSurvives(
        NativeEdgeInsets(left: 1.0, top: 2.0, right: 3.0, bottom: 4.0),
        fieldCount: 4,
      );
      expectSurvives(
        NativeRect(x: 10.0, y: 20.0, width: 30.0, height: 40.0),
        fieldCount: 4,
      );
    });

    test('SwitchProperties', () {
      expectSurvives(
        SwitchProperties(
          theme: NativeTheme(brightness: NativeBrightness.light, textScaleFactor: 1.0),
          textDirection: NativeTextDirection.rtl,
          value: true,
          enabled: true,
          focused: false,
          activeTrackColor: 0xFF34C759,
          inactiveTrackColor: 0x4D787880,
          thumbColor: 0xFFFFFFFF,
        ),
        fieldCount: 8,
      );
    });

    test('ToggleProperties, with the mixed state', () {
      expectSurvives(
        ToggleProperties(
          theme: NativeTheme(textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          // Null is the mixed state, which is a value and not an absence. The
          // round trip has to keep it distinguishable from false.
          value: null,
          tristate: true,
          selected: false,
          enabled: true,
          focused: true,
        ),
        fieldCount: 7,
      );
    });

    test('SliderProperties', () {
      expectSurvives(
        SliderProperties(
          theme: NativeTheme(textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          value: 0.42,
          min: -1.0,
          max: 2.5,
          divisions: 10,
          enabled: true,
          activeColor: 0xFF007AFF,
          thumbColor: 0xFFFFFFFF,
        ),
        fieldCount: 9,
      );
    });

    test('ActivityIndicatorProperties', () {
      expectSurvives(
        ActivityIndicatorProperties(
          theme: NativeTheme(textScaleFactor: 1.0),
          animating: true,
          radius: 14.0,
          defaultRadius: 10.0,
          color: 0xFF8E8E93,
        ),
        fieldCount: 5,
      );
    });

    test('LinearActivityIndicatorProperties', () {
      expectSurvives(
        LinearActivityIndicatorProperties(
          theme: NativeTheme(textScaleFactor: 1.0),
          progress: 0.75,
          color: 0xFF007AFF,
          trackColor: 0x33787880,
        ),
        fieldCount: 4,
      );
    });

    test('ButtonProperties', () {
      expectSurvives(
        ButtonProperties(
          theme: NativeTheme(brightness: NativeBrightness.dark, textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          title: 'Continue',
          symbol: 'arrow.right',
          symbolLeading: false,
          symbolSpacing: 6.0,
          style: NativeButtonStyle.filled,
          alignment: NativeButtonAlignment.centerLeft,
          enabled: true,
          focused: false,
          longPressable: true,
          fontSize: 17.0,
          fontWeight: NativeFontWeight.w600,
          letterSpacing: -0.4,
          foregroundColor: 0xFFFFFFFF,
          backgroundColor: 0xFF007AFF,
          focusColor: 0x33007AFF,
          cornerRadius: 12.0,
          contentInsets: NativeEdgeInsets(left: 16.0, top: 8.0, right: 16.0, bottom: 8.0),
        ),
        fieldCount: 19,
      );
    });

    test('StepperProperties', () {
      expectSurvives(
        StepperProperties(
          theme: NativeTheme(brightness: NativeBrightness.light, textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          value: 4.0,
          minimumValue: 0.0,
          maximumValue: 10.0,
          stepValue: 1.0,
          wraps: false,
          autorepeat: true,
          continuous: true,
          enabled: true,
        ),
        fieldCount: 10,
      );
    });

    test('PageControlProperties', () {
      expectSurvives(
        PageControlProperties(
          theme: NativeTheme(brightness: NativeBrightness.dark, textScaleFactor: 1.0),
          textDirection: NativeTextDirection.rtl,
          numberOfPages: 5,
          currentPage: 1,
          hidesForSinglePage: false,
          allowsContinuousInteraction: true,
          backgroundStyle: NativePageControlBackgroundStyle.prominent,
          pageIndicatorColor: 0x73FFFFFF,
          currentPageIndicatorColor: 0xFFFFFFFF,
          enabled: true,
        ),
        fieldCount: 10,
      );
    });

    test('ColorWellProperties', () {
      expectSurvives(
        ColorWellProperties(
          theme: NativeTheme(brightness: NativeBrightness.light, textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          color: 0xFF34C759,
          supportsAlpha: true,
          title: 'Accent',
          enabled: true,
        ),
        fieldCount: 6,
      );
    });

    test('PopUpButtonProperties', () {
      expectSurvives(
        PopUpButtonProperties(
          theme: NativeTheme(brightness: NativeBrightness.light, textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          title: 'Sort',
          symbol: 'arrow.up.arrow.down',
          items: <NativeMenuItem>[
            NativeMenuItem(title: 'Name', enabled: true),
            NativeMenuItem(separator: true),
            NativeMenuItem(title: 'Size', symbol: 'doc', enabled: true),
          ],
          selectedIndex: 0,
          pullsDown: false,
          enabled: true,
        ),
        fieldCount: 8,
      );
    });

    test('ComboButtonProperties', () {
      expectSurvives(
        ComboButtonProperties(
          theme: NativeTheme(brightness: NativeBrightness.light, textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          title: 'Save',
          symbol: 'square.and.arrow.down',
          imageScaling: NativeImageScaling.proportionallyDown,
          style: NativeComboButtonStyle.split,
          enabled: true,
          items: <NativeMenuItem>[
            NativeMenuItem(title: 'Save As\u2026', enabled: true),
            NativeMenuItem(separator: true),
            NativeMenuItem(title: 'Export\u2026', symbol: 'arrow.up.doc', enabled: true),
          ],
        ),
        fieldCount: 8,
      );
    });

    test('IconProperties', () {
      expectSurvives(
        IconProperties(
          theme: NativeTheme(textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          symbol: 'square.and.arrow.up',
          pointSize: 22.0,
          color: 0xFF007AFF,
          weight: NativeSymbolWeight.semibold,
          scale: NativeSymbolScale.large,
        ),
        fieldCount: 7,
      );
    });

    test('BarMaterialProperties', () {
      expectSurvives(
        BarMaterialProperties(
          theme: NativeTheme(textScaleFactor: 1.0),
          material: NativeBarMaterial.chrome,
          tintColor: 0xCCF2F2F7,
        ),
        fieldCount: 3,
      );
    });

    test('BoxProperties', () {
      expectSurvives(
        BoxProperties(
          theme: NativeTheme(brightness: NativeBrightness.dark),
          textDirection: NativeTextDirection.rtl,
          title: 'Appearance',
          titlePosition: NativeBoxTitlePosition.atTop,
          type: NativeBoxType.custom,
          fillColor: 0xFF1C1C1E,
          borderColor: 0x4D3C3C43,
          borderWidth: 1.0,
          cornerRadius: 6.0,
          transparent: false,
        ),
        fieldCount: 10,
      );
    });

    test('GlassContainerProperties carries its panels', () {
      // The one struct here with a list of nested classes in it. A codec that
      // flattened or dropped the nesting would still round-trip every other
      // struct in this file.
      expectSurvives(
        GlassContainerProperties(
          theme: NativeTheme(brightness: NativeBrightness.dark),
          spacing: 24.0,
          style: NativeGlassStyle.clear,
          tintColor: 0x33FFFFFF,
          panels: <GlassPanelGeometry>[
            GlassPanelGeometry(x: 0.0, y: 0.0, width: 44.0, height: 44.0, cornerRadius: 22.0),
            GlassPanelGeometry(x: 52.0, y: 0.0, width: 44.0, height: 44.0, cornerRadius: 22.0),
          ],
        ),
        fieldCount: 5,
      );
    });

    test('GlassPanelGeometry', () {
      expectSurvives(
        GlassPanelGeometry(x: 3.0, y: 5.0, width: 7.0, height: 11.0, cornerRadius: 13.0),
        fieldCount: 5,
      );
    });

    test('ScrubberProperties carries its items', () {
      // Nineteen fields and a nested list, which makes this the widest struct
      // in the macOS half. The items are the point: #94 turned on whether a
      // scrubber's items reduce to a struct at all, and this is that struct
      // going through the real codec.
      expectSurvives(
        ScrubberProperties(
          theme: NativeTheme(brightness: NativeBrightness.dark),
          textDirection: NativeTextDirection.ltr,
          items: <NativeScrubberItem>[
            NativeScrubberItem(title: 'Sun'),
            NativeScrubberItem(symbol: 'cloud'),
            NativeScrubberItem(title: 'both', symbol: 'sun.max'),
          ],
          selectedIndex: 2,
          layout: NativeScrubberLayout.proportional,
          itemWidth: 50.0,
          itemHeight: 30.0,
          itemSpacing: 6.0,
          visibleItems: 5,
          mode: NativeScrubberMode.free,
          selectionBackgroundStyle: NativeScrubberSelectionStyle.roundedBackground,
          selectionOverlayStyle: NativeScrubberSelectionStyle.outlineOverlay,
          itemAlignment: NativeScrubberItemAlignment.center,
          showsArrowButtons: true,
          showsAdditionalContentIndicators: true,
          floatsSelectionViews: true,
          continuous: true,
          backgroundColor: 0xFF1C1C1E,
          enabled: false,
        ),
        fieldCount: 19,
      );
    });

    test('NativeScrubberItem', () {
      expectSurvives(NativeScrubberItem(title: 'Mon', symbol: 'moon'), fieldCount: 2);
    });

    test('HelpButtonProperties and DisclosureButtonProperties', () {
      expectSurvives(
        HelpButtonProperties(
          theme: NativeTheme(textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          label: 'Help',
          enabled: true,
        ),
        fieldCount: 4,
      );
      expectSurvives(
        DisclosureButtonProperties(
          theme: NativeTheme(textScaleFactor: 1.0),
          textDirection: NativeTextDirection.rtl,
          label: 'Advanced',
          style: NativeDisclosureStyle.bezeled,
          expanded: true,
          enabled: false,
        ),
        fieldCount: 6,
      );
    });

    test('PickerProperties, with its row titles', () {
      expectSurvives(
        PickerProperties(
          theme: NativeTheme(textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          titles: <String>['Alpha', 'Bravo', 'Charlie'],
          selectedIndex: 1,
          itemExtent: 32.0,
          fontSize: 21.0,
          fontWeight: NativeFontWeight.w400,
          foregroundColor: 0xFF000000,
          backgroundColor: 0x00000000,
        ),
        fieldCount: 9,
      );
    });

    test('DatePickerProperties', () {
      expectSurvives(
        DatePickerProperties(
          theme: NativeTheme(textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          mode: NativeDatePickerMode.dateAndTime,
          initialMilliseconds: 1764892800000,
          minimumDate: 1733356800000,
          maximumDate: 1796428800000,
          minuteInterval: 15,
          backgroundColor: 0xFFFFFFFF,
          locale: 'en-GB',
        ),
        fieldCount: 9,
      );
    });

    test('SegmentedControlProperties, with its nested segments', () {
      expectSurvives(
        SegmentedControlProperties(
          theme: NativeTheme(textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          segments: <NativeSegment>[
            NativeSegment(title: 'Day', enabled: true),
            NativeSegment(symbol: 'calendar', enabled: true),
            NativeSegment(title: 'Year', enabled: false),
          ],
          selectedIndex: 0,
          style: NativeSegmentedStyle.sliding,
          momentary: false,
          proportionalWidth: true,
          fontSize: 13.0,
          fontWeight: NativeFontWeight.w500,
          thumbColor: 0xFFFFFFFF,
          backgroundColor: 0xFFE9E9EB,
          borderColor: 0xFF007AFF,
          foregroundColor: 0xFF000000,
          selectedForegroundColor: 0xFFFFFFFF,
          disabledForegroundColor: 0x4D000000,
        ),
        fieldCount: 15,
      );
    });

    test('NativeSegment on its own', () {
      expectSurvives(
        NativeSegment(title: 'Day', symbol: 'calendar', enabled: false),
        fieldCount: 3,
      );
    });

    test('TabBarProperties, with its nested items', () {
      expectSurvives(
        TabBarProperties(
          theme: NativeTheme(textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          items: <NativeTabBarItem>[
            NativeTabBarItem(
              symbol: 'house',
              selectedSymbol: 'house.fill',
              label: 'Home',
              tooltip: 'Go home',
            ),
            NativeTabBarItem(symbol: 'gear', label: 'Settings'),
          ],
          currentIndex: 0,
          iconSize: 30.0,
          enabled: true,
          activeColor: 0xFF007AFF,
          inactiveColor: 0xFF8E8E93,
          backgroundColor: 0xF0F9F9F9,
          translucent: true,
        ),
        fieldCount: 10,
      );
    });

    test('NativeTabBarItem on its own', () {
      expectSurvives(
        NativeTabBarItem(
          symbol: 'house',
          selectedSymbol: 'house.fill',
          label: 'Home',
          tooltip: 'Go home',
        ),
        fieldCount: 4,
      );
    });

    // Three of these fields do nothing a test here can see, and this is the
    // only thing in the suite that mentions any of them.
    //
    // `textRevision` lets the platform view tell a value the caller assigned
    // from the echo of a keystroke the field originated, which happens
    // entirely on the native side of a round trip that does not exist under
    // `flutter test`: `isAvailable` is false and every widget test renders
    // `EditableText`. Measured on a device instead -- a seven-character burst
    // injected into a native field arrived as four characters before the fix
    // and as seven after, against a painted field in the same app that took
    // all seven both times. See #76.
    //
    // `inputAccessoryItems` and `inputAccessoryTintColor` become a `UIToolbar`
    // installed as the field's `inputAccessoryView`, which only UIKit can do.
    // Measured the same way: `viewInsets.bottom` was 328 for a bare native
    // field and 376 for one carrying the bar, the 48 points `UIToolbar`
    // reports on iOS 27, and a press on its `Done` item arrived back in Dart.
    // See #72.
    //
    // All this test can do with the three is pin them onto the wire.
    test('TextFieldProperties, all thirty-eight fields', () {
      expectSurvives(
        TextFieldProperties(
          theme: NativeTheme(brightness: NativeBrightness.light, textScaleFactor: 1.0),
          textDirection: NativeTextDirection.ltr,
          text: 'hello',
          textRevision: 7,
          inputAccessoryItems: <NativeToolbarItem>[
            NativeToolbarItem(kind: NativeToolbarItemKind.flexibleSpace),
            NativeToolbarItem(
              kind: NativeToolbarItemKind.button,
              title: 'Done',
              style: NativeToolbarItemStyle.done,
              enabled: true,
            ),
          ],
          inputAccessoryTintColor: 0xFF0A84FF,
          selectionStart: 1,
          selectionEnd: 4,
          placeholder: 'Search',
          searchStyle: true,
          chrome: NativeTextFieldChrome.custom,
          enabled: true,
          readOnly: false,
          obscureText: false,
          keyboardType: NativeKeyboardType.email,
          textInputAction: NativeTextInputAction.search,
          textCapitalization: NativeTextCapitalization.sentences,
          textAlign: NativeTextAlign.start,
          autocorrect: true,
          enableSuggestions: true,
          smartDashes: true,
          smartQuotes: false,
          maxLength: 64,
          clearButtonMode: NativeOverlayVisibilityMode.editing,
          keyboardAppearance: NativeBrightness.dark,
          autofillHint: NativeAutofillHint.oneTimeCode,
          fontSize: 17.0,
          fontWeight: NativeFontWeight.w400,
          letterSpacing: 0.0,
          foregroundColor: 0xFF000000,
          placeholderColor: 0x4D3C3C43,
          placeholderFontSize: 17.0,
          cursorColor: 0xFF007AFF,
          backgroundColor: 0xFFFFFFFF,
          borderColor: 0x33000000,
          borderWidth: 1.0,
          borderRadius: 8.0,
          contentInsets: NativeEdgeInsets(left: 7.0, top: 6.0, right: 7.0, bottom: 6.0),
        ),
        fieldCount: 38,
      );
    });
  });

  group('the presenters', () {
    test('NativeAlertRequest, with its nested actions', () {
      expectSurvives(
        NativeAlertRequest(
          id: 7,
          style: NativeAlertStyle.actionSheet,
          title: 'Delete draft?',
          message: 'This cannot be undone.',
          actions: <NativeAlertAction>[
            NativeAlertAction(
              title: 'Delete',
              style: NativeAlertActionStyle.destructive,
              enabled: true,
              preferred: false,
            ),
            NativeAlertAction(
              title: 'Cancel',
              style: NativeAlertActionStyle.cancel,
              enabled: true,
              preferred: true,
            ),
          ],
          brightness: NativeBrightness.dark,
        ),
        fieldCount: 6,
      );
    });

    test('NativeAlertAction on its own', () {
      expectSurvives(
        NativeAlertAction(
          title: 'OK',
          style: NativeAlertActionStyle.normal,
          enabled: false,
          preferred: true,
        ),
        fieldCount: 4,
      );
    });

    test('NativeMenuRequest, with its items and anchor', () {
      expectSurvives(
        NativeMenuRequest(
          id: 3,
          items: <NativeMenuItem>[
            NativeMenuItem(
              separator: false,
              title: 'Share',
              subtitle: 'Send a copy',
              symbol: 'square.and.arrow.up',
              destructive: false,
              enabled: true,
            ),
            NativeMenuItem(separator: true),
            NativeMenuItem(separator: false, title: 'Delete', destructive: true, enabled: true),
          ],
          anchor: NativeRect(x: 120.5, y: 48.0, width: 44.0, height: 44.0),
          brightness: null,
        ),
        fieldCount: 4,
      );
    });

    test('NativeMenuItem on its own', () {
      expectSurvives(
        NativeMenuItem(
          separator: false,
          title: 'Share',
          subtitle: 'Send a copy',
          symbol: 'square.and.arrow.up',
          destructive: true,
          enabled: false,
        ),
        fieldCount: 6,
      );
    });
  });

  group('an all-null struct survives, because null is the protocol', () {
    // A control that was left at its defaults sends nulls, and the native side
    // reads a null as "leave the system default alone". If the codec could not
    // carry a null field the control would arrive misconfigured rather than
    // unconfigured, which is the harder bug to see.
    test('every struct', () {
      expectSurvives(NativeTheme(), fieldCount: 2);
      expectSurvives(NativeEdgeInsets(), fieldCount: 4);
      expectSurvives(NativeRect(), fieldCount: 4);
      expectSurvives(SwitchProperties(), fieldCount: 8);
      expectSurvives(ToggleProperties(), fieldCount: 7);
      expectSurvives(SliderProperties(), fieldCount: 9);
      expectSurvives(ActivityIndicatorProperties(), fieldCount: 5);
      expectSurvives(LinearActivityIndicatorProperties(), fieldCount: 4);
      expectSurvives(ButtonProperties(), fieldCount: 19);
      expectSurvives(StepperProperties(), fieldCount: 10);
      expectSurvives(PageControlProperties(), fieldCount: 10);
      expectSurvives(ColorWellProperties(), fieldCount: 6);
      expectSurvives(PopUpButtonProperties(), fieldCount: 8);
      expectSurvives(ComboButtonProperties(), fieldCount: 8);
      expectSurvives(IconProperties(), fieldCount: 7);
      expectSurvives(BarMaterialProperties(), fieldCount: 3);
      expectSurvives(GlassContainerProperties(), fieldCount: 5);
      expectSurvives(GlassPanelGeometry(), fieldCount: 5);
      expectSurvives(BoxProperties(), fieldCount: 10);
      expectSurvives(HelpButtonProperties(), fieldCount: 4);
      expectSurvives(DisclosureButtonProperties(), fieldCount: 6);
      expectSurvives(PickerProperties(), fieldCount: 9);
      expectSurvives(DatePickerProperties(), fieldCount: 9);
      expectSurvives(NativeSegment(), fieldCount: 3);
      expectSurvives(SegmentedControlProperties(), fieldCount: 15);
      expectSurvives(NativeTabBarItem(), fieldCount: 4);
      expectSurvives(TabBarProperties(), fieldCount: 10);
      expectSurvives(TextFieldProperties(), fieldCount: 38);
      expectSurvives(NativeAlertAction(), fieldCount: 4);
      expectSurvives(NativeAlertRequest(), fieldCount: 6);
      expectSurvives(NativeMenuItem(), fieldCount: 6);
      expectSurvives(NativeMenuRequest(), fieldCount: 4);
      expectSurvives(NativeScrubberItem(), fieldCount: 2);
      expectSurvives(ScrubberProperties(), fieldCount: 19);
    });

    test('an empty nested list is not a null one', () {
      // -1 rather than null is how "no segment selected" is spelled; see the
      // schema. A control with no segments at all still has to arrive as a
      // control with no segments, not as a control that said nothing.
      final SegmentedControlProperties empty = SegmentedControlProperties(
        segments: <NativeSegment>[],
        selectedIndex: -1,
      );
      final Object? decoded = roundTrip(empty);
      expect(decoded, empty);
      expect((decoded as SegmentedControlProperties).segments, isEmpty);
      expect(decoded.selectedIndex, -1);
      expect(SegmentedControlProperties().segments, isNull);
    });
  });

  group('every case of the Flutter enums this package converts from is covered', () {
    // These switches are over types the package does not own. A Flutter
    // release that adds a case would otherwise fall through to a default, and
    // the symptom would be one control quietly using the wrong value.
    test('Brightness', () {
      for (final Brightness value in Brightness.values) {
        expect(NativeCodec.brightness(value), isNotNull, reason: '$value is unmapped');
      }
      expect(NativeBrightness.values, hasLength(Brightness.values.length));
    });

    test('TextDirection', () {
      for (final TextDirection value in TextDirection.values) {
        expect(NativeCodec.textDirection(value), isNotNull, reason: '$value is unmapped');
      }
      expect(NativeTextDirection.values, hasLength(TextDirection.values.length));
    });

    test('FontWeight maps each of the nine steps to a distinct generated step', () {
      final Set<NativeFontWeight> seen = <NativeFontWeight>{};
      for (final FontWeight value in FontWeight.values) {
        final NativeFontWeight? mapped = NativeCodec.fontWeight(value);
        expect(mapped, isNotNull, reason: '$value is unmapped');
        seen.add(mapped!);
      }
      expect(
        seen,
        hasLength(FontWeight.values.length),
        reason:
            'two FontWeight values collapsed onto one NativeFontWeight, so a '
            'control cannot tell them apart',
      );
      expect(NativeCodec.fontWeight(null), isNull);
    });

    test('EdgeInsets keeps all four edges, unmirrored', () {
      // left stays left. The Dart side has already resolved padding against
      // the widget's own text direction, so swapping to leading/trailing here
      // would mirror it a second time under RTL.
      final NativeEdgeInsets insets = NativeCodec.insets(
        const EdgeInsets.fromLTRB(1.0, 2.0, 3.0, 4.0),
      );
      expect(insets.left, 1.0);
      expect(insets.top, 2.0);
      expect(insets.right, 3.0);
      expect(insets.bottom, 4.0);
    });
  });
}
