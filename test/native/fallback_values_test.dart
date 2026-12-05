// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Tranche 8: the `fallbackReason` of every control that carries a value or a
// selection — the switch, the checkbox and the radio, the date and timer
// pickers, the wheel picker, the stepper, the segmented control, the tab bar,
// the two activity indicators and the button.
//
// These twelve functions are the whole of this package's promise that nothing
// is silently dropped. A non-null answer means the widget keeps upstream's
// painter and looks exactly as it does in `package:cupertino_ui`; a null
// answer means a system control is about to be handed this configuration and
// had better be able to express all of it. Nothing else in the package checks
// that, and under `flutter test` nothing else can — the backend is off, so
// both answers render the same pixels. A reversed comparison here is
// invisible everywhere except in this file.
//
// Six things here are worth more than the per-flag coverage.
//
//  * **The empty case**, first group. If a plainly configured widget of each
//    kind did not come back null, the native path would be dead for the
//    common case and nobody would notice, because the fallback looks right.
//
//  * **The defaults that are not null.** `itemExtent`, `diameterRatio`,
//    `squeeze`, `magnification` and `pressedOpacity` are all "differs from the
//    default" rather than "is set", and `use24hFormat` is compared against the
//    *device's* clock setting rather than against a constant. Each is tested
//    in both directions, because a backwards comparison shows up nowhere else.
//
//  * **The property whose absence is a reason too.** `CupertinoPicker`'s
//    `selectionOverlay` defaults to a widget, so it is the one property both
//    of whose directions are unexpressible: *null* asks for no highlight,
//    which `UIPickerView` cannot do, and a custom one asks for a highlight it
//    cannot draw. Only the standard overlay, with all three of its arguments
//    left where they are, is expressible — the opposite shape from every other
//    reason in the package, and from how `CupertinoDatePicker` asks the same
//    question.
//
//  * **The reasons that fire together.** `describeFallback` joins them with
//    ', ' in the order the map declares them, and a caller reads that string.
//    Those tests derive the joined answer from the single-flag answers rather
//    than hard-coding the text, so they pin the order without restating it.
//
//  * **The platform-dependent reasons.** `native_stepper` and
//    `native_date_picker` are the only two that consult
//    `CupertinoNativeBackend.isAppKit`. It is a `static final` read from
//    `Platform.isMacOS`, so only the branch belonging to the host running the
//    suite can be reached — see 'a platform-dependent reason reads the host'
//    below, which pins that and is the reason those two tests assert a
//    consequence of `isAppKit` rather than a fixed answer, in the style of
//    `os_version_test.dart`.
//
//  * **The last group**, which exists so the rest cannot become a tautology:
//    `describeFallback` really does distinguish a reason from no reason, and
//    the describers these functions lean on really do answer non-null for the
//    inputs the "expressible" tests feed them. Without it, a change that made
//    `describeFallback` return null unconditionally — or that broke the SF
//    Symbol table — would leave this file green while it tested nothing.
//
// Two tests here were `skip:`ped as disagreements with the code rather than
// with each other — a custom `selectionOverlay` and an explicit
// `pressedOpacity: null`, both accepted and then ignored. Tranche 9 fixed both
// (#63), so nothing in this file is skipped; each of the two now says what it
// used to find.

import 'dart:io' show Platform;

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_activity_indicator.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_button.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_date_picker.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_picker.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_segmented_control.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_stepper.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_switch.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_tab_bar.dart';
import 'package:cupertino_ui_alt/src/native/backends/native_toggle.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const Color _red = Color(0xFFFF0000);

/// An icon whose glyph has an SF Symbol, so a describer can reduce it.
const Icon _symbol = Icon(CupertinoIcons.share);

/// Any colour at all. These reasons are about a colour being named, never
/// about which one, so one constant serves every test that names one.
const Color _pink = Color(0xFFFF2D55);

/// [NativeCupertinoSwitch.fallbackReason] with nothing set, so each test names
/// only the property it is about.
String? switchReason({
  Object? thumbIcon,
  Object? activeThumbImage,
  Object? inactiveThumbImage,
  Object? trackOutlineColor,
  Object? trackOutlineWidth,
  Color? inactiveThumbColor,
  Color? onLabelColor,
  Color? offLabelColor,
  Color? focusColor,
  // The three resolved track and thumb colours #62 added. Null here means the
  // caller asked for no colour of their own, which is the only configuration
  // an NSSwitch can honour; the switch's own tests for that reason are being
  // written alongside it.
  Color? effectiveActiveTrackColor,
  Color? effectiveInactiveTrackColor,
  Color? effectiveThumbColor,
}) {
  return NativeCupertinoSwitch.fallbackReason(
    thumbIcon: thumbIcon,
    activeThumbImage: activeThumbImage,
    inactiveThumbImage: inactiveThumbImage,
    trackOutlineColor: trackOutlineColor,
    trackOutlineWidth: trackOutlineWidth,
    inactiveThumbColor: inactiveThumbColor,
    onLabelColor: onLabelColor,
    offLabelColor: offLabelColor,
    focusColor: focusColor,
    effectiveActiveTrackColor: effectiveActiveTrackColor,
    effectiveInactiveTrackColor: effectiveInactiveTrackColor,
    effectiveThumbColor: effectiveThumbColor,
  );
}

/// [NativeCupertinoCheckbox.fallbackReason] with nothing set.
String? checkboxReason({
  Object? activeColor,
  Object? inactiveColor,
  Object? checkColor,
  Object? fillColor,
  Object? side,
  Object? shape,
  Object? focusColor,
}) {
  return NativeCupertinoCheckbox.fallbackReason(
    activeColor: activeColor,
    inactiveColor: inactiveColor,
    checkColor: checkColor,
    fillColor: fillColor,
    side: side,
    shape: shape,
    focusColor: focusColor,
  );
}

/// [NativeCupertinoRadio.fallbackReason] with nothing set.
String? radioReason({
  Object? activeColor,
  Object? inactiveColor,
  Object? fillColor,
  Object? focusColor,
  bool useCheckmarkStyle = false,
}) {
  return NativeCupertinoRadio.fallbackReason(
    activeColor: activeColor,
    inactiveColor: inactiveColor,
    fillColor: fillColor,
    focusColor: focusColor,
    useCheckmarkStyle: useCheckmarkStyle,
  );
}

/// [NativeCupertinoDatePicker.datePickerFallbackReason] with the arguments a
/// plain `CupertinoDatePicker` on a 12-hour device passes.
///
/// The defaults are upstream's own: `itemExtent` is `_kItemExtent`, which is
/// 32, and `use24hFormat` is false and agrees with `systemUses24hFormat`.
String? datePickerReason({
  CupertinoDatePickerMode mode = CupertinoDatePickerMode.dateAndTime,
  bool use24hFormat = false,
  bool systemUses24hFormat = false,
  Object? dateOrder,
  bool showDayOfWeek = false,
  bool showTimeSeparator = false,
  double itemExtent = 32.0,
  double defaultItemExtent = 32.0,
  Object? selectionOverlayBuilder,
  Object? selectableDayPredicate,
  bool reportsOnScrollEnd = false,
  int minuteInterval = 1,
}) {
  return NativeCupertinoDatePicker.datePickerFallbackReason(
    mode: mode,
    use24hFormat: use24hFormat,
    systemUses24hFormat: systemUses24hFormat,
    dateOrder: dateOrder,
    showDayOfWeek: showDayOfWeek,
    showTimeSeparator: showTimeSeparator,
    itemExtent: itemExtent,
    defaultItemExtent: defaultItemExtent,
    selectionOverlayBuilder: selectionOverlayBuilder,
    selectableDayPredicate: selectableDayPredicate,
    reportsOnScrollEnd: reportsOnScrollEnd,
    minuteInterval: minuteInterval,
  );
}

/// [NativeCupertinoDatePicker.timerPickerFallbackReason] with the arguments a
/// plain `CupertinoTimerPicker` in its `hm` mode passes.
String? timerPickerReason({
  bool isHoursAndMinutes = true,
  int secondInterval = 1,
  bool isCentred = true,
  double itemExtent = 32.0,
  double defaultItemExtent = 32.0,
  Object? selectionOverlayBuilder,
  bool reportsOnScrollEnd = false,
}) {
  return NativeCupertinoDatePicker.timerPickerFallbackReason(
    isHoursAndMinutes: isHoursAndMinutes,
    secondInterval: secondInterval,
    isCentred: isCentred,
    itemExtent: itemExtent,
    defaultItemExtent: defaultItemExtent,
    selectionOverlayBuilder: selectionOverlayBuilder,
    reportsOnScrollEnd: reportsOnScrollEnd,
  );
}

/// [NativeCupertinoPicker.fallbackReason] with the arguments a plain
/// `CupertinoPicker` of three text rows passes.
///
/// Every geometry default here is upstream's: 1.07, 0.0, 1.0, 1.45, and a
/// non-null [CupertinoPickerDefaultSelectionOverlay].
String? pickerReason({
  Object? childDelegate,
  bool looping = false,
  double diameterRatio = 1.07,
  double offAxisFraction = 0.0,
  bool useMagnifier = false,
  double magnification = 1.0,
  double squeeze = 1.45,
  Object? selectionOverlay = const CupertinoPickerDefaultSelectionOverlay(),
  bool titlesDescribed = true,
}) {
  return NativeCupertinoPicker.fallbackReason(
    childDelegate: childDelegate ?? listDelegate(),
    looping: looping,
    diameterRatio: diameterRatio,
    offAxisFraction: offAxisFraction,
    useMagnifier: useMagnifier,
    magnification: magnification,
    squeeze: squeeze,
    selectionOverlay: selectionOverlay,
    titlesDescribed: titlesDescribed,
  );
}

/// Three text rows held eagerly, which is the only delegate a `UIPickerView`
/// can be given.
ListWheelChildListDelegate listDelegate() {
  return ListWheelChildListDelegate(
    children: const <Widget>[Text('Apple'), Text('Pear'), Text('Plum')],
  );
}

/// [NativeCupertinoButton.fallbackReason] with the arguments a plain
/// `CupertinoButton` with a text label passes.
String? buttonReason({
  Widget child = const Text('OK'),
  BorderRadius? borderRadius,
  AlignmentGeometry alignment = Alignment.center,
  double? pressedOpacity = 0.4,
}) {
  return NativeCupertinoButton.fallbackReason(
    child: child,
    borderRadius: borderRadius,
    alignment: alignment,
    pressedOpacity: pressedOpacity,
  );
}

/// [NativeCupertinoTabBar.fallbackReason] for a bar of two symbol icons with
/// upstream's own hairline border.
String? tabBarReason({
  List<BottomNavigationBarItem>? items,
  bool borderIsDefault = true,
}) {
  return NativeCupertinoTabBar.fallbackReason(
    items:
        items ??
        const <BottomNavigationBarItem>[
          BottomNavigationBarItem(icon: _symbol, label: 'Share'),
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.trash), label: 'Trash'),
        ],
    borderIsDefault: borderIsDefault,
  );
}

void main() {
  group('a plainly configured control is expressible', () {
    test('every value control with nothing unusual set comes back null', () {
      // The most important assertion in the file. Each of these is the
      // configuration the overwhelming majority of callers write; if any of
      // them produced a reason, that widget would never render natively and
      // the fallback would hide it, because the fallback is correct.
      expect(switchReason(), isNull, reason: 'switch');
      expect(checkboxReason(), isNull, reason: 'checkbox');
      expect(radioReason(), isNull, reason: 'radio');
      expect(datePickerReason(), isNull, reason: 'date picker');
      expect(timerPickerReason(), isNull, reason: 'timer picker');
      expect(pickerReason(), isNull, reason: 'wheel picker');
      expect(NativeCupertinoStepper.fallbackReason(continuous: true), isNull);
      expect(
        NativeCupertinoSegmentedControl.fallbackReason(
          children: const <Widget>[Text('A'), Text('B')],
        ),
        isNull,
        reason: 'segmented control',
      );
      expect(tabBarReason(), isNull, reason: 'tab bar');
      expect(
        NativeCupertinoActivityIndicator.fallbackReason(progress: 1.0),
        isNull,
        reason: 'activity indicator',
      );
      expect(
        NativeCupertinoLinearActivityIndicator.fallbackReason(height: 4.5),
        isNull,
        reason: 'linear activity indicator',
      );
      expect(buttonReason(), isNull, reason: 'button');
    });

    test('a control with nothing to render is also expressible, which is odd', () {
      // Neither of these two asks whether it has anything to show, so an
      // empty one is handed to the system control. Harmless rather than
      // right: upstream asserts a segmented control has at least two children
      // and a tab bar at least two items, so these configurations cannot
      // reach here from the widgets. Pinned because the answer is surprising
      // enough that someone reading only `fallbackReason` would assume the
      // emptiness was checked.
      expect(
        NativeCupertinoSegmentedControl.fallbackReason(children: const <Widget>[]),
        isNull,
      );
      expect(tabBarReason(items: const <BottomNavigationBarItem>[]), isNull);
    });
  });

  group('the switch', () {
    test('each property a system switch has no equivalent for is a reason', () {
      final Map<String, String?> answers = <String, String?>{
        'thumbIcon': switchReason(thumbIcon: _symbol),
        'activeThumbImage': switchReason(activeThumbImage: _symbol),
        'inactiveThumbImage': switchReason(inactiveThumbImage: _symbol),
        'trackOutlineColor': switchReason(trackOutlineColor: _red),
        'trackOutlineWidth': switchReason(trackOutlineWidth: 2.0),
        'inactiveThumbColor': switchReason(inactiveThumbColor: _red),
        'onLabelColor': switchReason(onLabelColor: _red),
        'offLabelColor': switchReason(offLabelColor: _red),
        'focusColor': switchReason(focusColor: _red),
      };
      for (final MapEntry<String, String?> answer in answers.entries) {
        expect(answer.value, isNotNull, reason: '${answer.key} was accepted');
      }
      // Nine properties, nine distinct reasons. A copy-pasted key would
      // otherwise be invisible: a map literal silently keeps the last of two
      // equal keys, so one of the nine would stop being reported at all.
      expect(answers.values.toSet(), hasLength(9));
    });

    test('two unexpressible properties are reported together, in the declared order', () {
      // A caller reads this string, so the order is part of the answer. Both
      // halves are derived from the single-property answers rather than
      // written out, which pins the order without restating the text.
      final String? first = switchReason(thumbIcon: _symbol);
      final String? last = switchReason(focusColor: _red);
      expect(
        switchReason(thumbIcon: _symbol, focusColor: _red),
        '$first, $last',
      );
      // And the other way round: the argument order cannot change it, because
      // the map's declaration order is what decides.
      expect(
        switchReason(focusColor: _red, thumbIcon: _symbol),
        '$first, $last',
      );
    });

    test('all nine reasons at once read in the order the map declares them', () {
      final String? all = switchReason(
        thumbIcon: _symbol,
        activeThumbImage: _symbol,
        inactiveThumbImage: _symbol,
        trackOutlineColor: _red,
        trackOutlineWidth: 2.0,
        inactiveThumbColor: _red,
        onLabelColor: _red,
        offLabelColor: _red,
        focusColor: _red,
      );
      expect(all!.split(', '), hasLength(9));
      expect(
        all,
        <String?>[
          switchReason(thumbIcon: _symbol),
          switchReason(activeThumbImage: _symbol),
          switchReason(inactiveThumbImage: _symbol),
          switchReason(trackOutlineColor: _red),
          switchReason(trackOutlineWidth: 2.0),
          switchReason(inactiveThumbColor: _red),
          switchReason(onLabelColor: _red),
          switchReason(offLabelColor: _red),
          switchReason(focusColor: _red),
        ].join(', '),
      );
    });

    test('the thumb colour for the on state is expressible and the off one is not', () {
      // `UISwitch` has a single `thumbTintColor` for both states, so
      // `thumbColor` goes over the wire and is not asked about here at all,
      // while `inactiveThumbColor` has nowhere to go. The asymmetry is the
      // whole decision, and it is only visible as the absence of a parameter.
      expect(switchReason(inactiveThumbColor: _red), isNotNull);
      expect(switchReason(), isNull);
    });

    test('a switch asks no platform question, though NSSwitch shows none of its colours', () {
      // This is the one place a sibling disagrees. `native_stepper` and
      // `native_date_picker` both gate a reason on
      // `CupertinoNativeBackend.isAppKit` precisely because AppKit cannot
      // express something UIKit can. The switch does not: its three colours
      // are accepted on both platforms, and `NativeSwitchView.apply` on macOS
      // never reads `activeTrackColor`, `inactiveTrackColor` or `thumbColor`
      // — so on a Mac they are dropped while the control still renders
      // natively, which is exactly the outcome `fallbackReason` exists to
      // prevent. Asserted as "the same answer whatever the host is" rather
      // than as a judgement, and reported.
      // The same host, the same kind of gap, two answers: on a Mac the
      // stepper refuses a configuration AppKit cannot honour, and the switch
      // accepts three colours AppKit cannot show.
      expect(switchReason(), isNull);
      expect(
        NativeCupertinoStepper.fallbackReason(continuous: false) == null,
        !CupertinoNativeBackend.isAppKit,
      );
    });
  });

  group("the switch's colours, which only UIKit has anywhere to put", () {
    // #62. NSSwitch draws in the user's system accent colour and takes no
    // colour of its own: there is no AppKit counterpart to onTintColor,
    // tintColor or thumbTintColor, and `macos/Classes/Views/NativeSwitchView
    // .swift` read none of the three. So a Mac was dropping them in silence,
    // while its own class comment claimed a layer tint it never performed.
    //
    // Like the stepper's and the date picker's, this reason reads the host, so
    // each assertion is a consequence of `isAppKit` rather than a fixed
    // answer. That is the only honest form it has: on this Mac the UIKit half
    // is unreachable, and on a Linux runner the AppKit half would be.

    test('a switch that asked for no colour is expressible on either platform', () {
      expect(switchReason(), isNull);
    });

    test('each of the three is a reason on AppKit and none of them is on UIKit', () {
      for (final (String name, String? reason) in <(String, String?)>[
        ('activeTrackColor', switchReason(effectiveActiveTrackColor: _pink)),
        ('inactiveTrackColor', switchReason(effectiveInactiveTrackColor: _pink)),
        ('thumbColor', switchReason(effectiveThumbColor: _pink)),
      ]) {
        expect(
          reason,
          CupertinoNativeBackend.isAppKit ? isNotNull : isNull,
          reason: '$name on ${CupertinoNativeBackend.isAppKit ? "AppKit" : "UIKit"}',
        );
      }
    });

    test('all three together are one reason, not three', () {
      // They are one entry in the map because they are one fact about
      // NSSwitch, and a caller who set all three has one thing wrong rather
      // than three. Pinned so the string a reader sees cannot triple.
      final String? all = switchReason(
        effectiveActiveTrackColor: _pink,
        effectiveInactiveTrackColor: _pink,
        effectiveThumbColor: _pink,
      );
      expect(all, switchReason(effectiveThumbColor: _pink));
    });

    test('a colour is not confused with the properties that are never native', () {
      // `thumbColor` is honoured on iOS and `inactiveThumbColor` is honoured
      // nowhere -- UISwitch has one thumbTintColor for both states. Two
      // similar-looking properties, two different answers, and only one of
      // them depends on the platform.
      expect(switchReason(inactiveThumbColor: _pink), isNotNull);
      expect(
        switchReason(effectiveThumbColor: _pink),
        CupertinoNativeBackend.isAppKit ? isNotNull : isNull,
      );
    });

    test('the colours are checked as sent, not as the caller wrote them', () {
      // The part of #62 the issue did not have: `lib/src/switch.dart` resolves
      // `activeTrackColor` to the theme's primaryColor when `applyThemeToAll`
      // is on, so an app can give every switch a track colour without naming
      // one. Checking `widget.activeTrackColor` would have missed exactly the
      // case most likely to arise, so the call site passes what it is about to
      // send. This is the Dart half of that; the resolution itself is in
      // switch.dart and is not reachable from here, because under
      // `flutter test` the native branch is never taken.
      expect(switchReason(effectiveActiveTrackColor: null), isNull);
      expect(
        switchReason(effectiveActiveTrackColor: _pink),
        CupertinoNativeBackend.isAppKit ? isNotNull : isNull,
      );
    });
  });

  group('the checkbox and the radio', () {
    test('every colour, border and shape a checkbox asks for is a reason', () {
      final Map<String, String?> answers = <String, String?>{
        'activeColor': checkboxReason(activeColor: _red),
        'inactiveColor': checkboxReason(inactiveColor: _red),
        'checkColor': checkboxReason(checkColor: _red),
        'fillColor': checkboxReason(fillColor: _red),
        'side': checkboxReason(side: const BorderSide()),
        'shape': checkboxReason(shape: const CircleBorder()),
        'focusColor': checkboxReason(focusColor: _red),
      };
      for (final MapEntry<String, String?> answer in answers.entries) {
        expect(answer.value, isNotNull, reason: '${answer.key} was accepted');
      }
      expect(answers.values.toSet(), hasLength(7));
    });

    test('the mixed state is expressible, so the value is not an argument at all', () {
      // `NSButton` with `allowsMixedState` has the same three states
      // `CupertinoCheckbox` does, so none of them is a reason — which is why
      // neither `value` nor `tristate` appears in this function's parameter
      // list, and why this test cannot be written as three calls. The wire
      // form of the mixed value is covered in `typed_channel_test.dart`.
      //
      // The assertion that carries the weight is the call itself: adding a
      // `value` or `tristate` argument, which is what refusing the mixed
      // state would require, stops this file compiling.
      expect(checkboxReason(), isNull);
      // The seven reasons that do exist are all about appearance; not one of
      // them can fire because of the value the checkbox holds.
      expect(
        checkboxReason(
          activeColor: _red,
          inactiveColor: _red,
          checkColor: _red,
          fillColor: _red,
          side: const BorderSide(),
          shape: const CircleBorder(),
          focusColor: _red,
        )!.split(', '),
        hasLength(7),
      );
    });

    test('the two agree about the four colours they share', () {
      // The same property refused by both, for the same reason: `NSButton`
      // draws a checkbox and a radio in the user's accent colour and offers
      // no way to change either. A test rather than a comment because the two
      // functions are separate lists that could drift apart.
      expect(checkboxReason(activeColor: _red), radioReason(activeColor: _red));
      expect(checkboxReason(inactiveColor: _red), radioReason(inactiveColor: _red));
      expect(checkboxReason(fillColor: _red), radioReason(fillColor: _red));
      expect(checkboxReason(focusColor: _red), radioReason(focusColor: _red));
    });

    test('a radio refuses the checkmark style, the one reason that is not a colour', () {
      // `useCheckmarkStyle` is a bool, so the reason is the flag being set
      // rather than a property being non-null — the only reason in this file
      // where `true` is the unexpressible value and `false` is the default.
      expect(radioReason(useCheckmarkStyle: true), isNotNull);
      expect(radioReason(useCheckmarkStyle: false), isNull);
      // And a checkbox has no such knob, so the two lists are not the same
      // list with different wording.
      expect(radioReason(useCheckmarkStyle: true), isNot(checkboxReason(shape: _red)));
    });
  });

  group('the date picker', () {
    test('the monthYear mode has no native equivalent', () {
      expect(datePickerReason(mode: CupertinoDatePickerMode.monthYear), isNotNull);
      expect(datePickerReason(mode: CupertinoDatePickerMode.dateAndTime), isNull);
      // The other three modes, so this is about monthYear and not about the
      // default being the one that passes.
      expect(datePickerReason(mode: CupertinoDatePickerMode.date), isNull);
      expect(datePickerReason(mode: CupertinoDatePickerMode.time), isNull);
    });

    test('the mode decides it, and there is no second argument to disagree with', () {
      // #64, and the reverse of what this test used to assert. `mode` was a
      // `required Object` the body never read, and a derived `isMonthYear`
      // made the decision, so the two could be passed disagreeing:
      // `mode: monthYear, isMonthYear: false` came back expressible, and a
      // monthYear picker was handed to a `UIDatePicker` that has no such mode.
      // The boolean is gone and the enum is typed, so the contradiction no
      // longer has a spelling — which is why this test can only assert that
      // the parameter list is the short one.
      expect(
        datePickerReason(mode: CupertinoDatePickerMode.monthYear),
        'the monthYear mode has no UIDatePicker equivalent',
      );
    });

    test('the clock format is a reason only when it disagrees with the device', () {
      // Not "use24hFormat is set": the comparison is against the user's own
      // setting, because `UIDatePicker` reads that and cannot be overridden.
      // All four combinations, because a reversed comparison here would be
      // invisible on a 12-hour machine — which is what the test environment
      // is by default.
      expect(datePickerReason(use24hFormat: false, systemUses24hFormat: false), isNull);
      expect(datePickerReason(use24hFormat: true, systemUses24hFormat: true), isNull);
      expect(datePickerReason(use24hFormat: true, systemUses24hFormat: false), isNotNull);
      expect(datePickerReason(use24hFormat: false, systemUses24hFormat: true), isNotNull);
    });

    test('a plain date picker on a 24-hour device keeps the painter', () {
      // The consequence of the rule above, stated as its own test because it
      // is surprising and correct: `use24hFormat` defaults to false, so on a
      // device set to 24-hour time the *default* configuration is the one
      // that falls back, and a caller has to opt in to match the system.
      expect(datePickerReason(systemUses24hFormat: true), isNotNull);
    });

    test('itemExtent is a reason only when it differs from the default', () {
      expect(datePickerReason(itemExtent: 32.0, defaultItemExtent: 32.0), isNull);
      expect(datePickerReason(itemExtent: 44.0, defaultItemExtent: 32.0), isNotNull);
      // Both directions: a smaller row is as unexpressible as a larger one,
      // and the default being 32 is not what the comparison is against — a
      // picker whose own default moved would still be expressible at it.
      expect(datePickerReason(itemExtent: 20.0, defaultItemExtent: 32.0), isNotNull);
      expect(datePickerReason(itemExtent: 44.0, defaultItemExtent: 44.0), isNull);
    });

    test('each wheel knob with no UIDatePicker form is a reason', () {
      final Map<String, String?> answers = <String, String?>{
        'dateOrder': datePickerReason(dateOrder: DatePickerDateOrder.dmy),
        'showDayOfWeek': datePickerReason(showDayOfWeek: true),
        'showTimeSeparator': datePickerReason(showTimeSeparator: true),
        'selectionOverlayBuilder': datePickerReason(
          selectionOverlayBuilder: (BuildContext context, {
            required int columnCount,
            required int selectedIndex,
          }) => const SizedBox(),
        ),
        'selectableDayPredicate': datePickerReason(
          selectableDayPredicate: (DateTime day) => true,
        ),
        'reportsOnScrollEnd': datePickerReason(reportsOnScrollEnd: true),
        'monthYear': datePickerReason(mode: CupertinoDatePickerMode.monthYear),
      };
      for (final MapEntry<String, String?> answer in answers.entries) {
        expect(answer.value, isNotNull, reason: '${answer.key} was accepted');
      }
      expect(answers.values.toSet(), hasLength(7));
    });

    test('a minute interval keeps the painter on macOS and not on iOS', () {
      // The reason the backend's own documentation cites for existing:
      // `NSDatePicker` picks its fields from `datePickerElements` and has no
      // minute granularity, while `UIDatePicker.minuteInterval` does.
      //
      // Only one side of this is reachable under `flutter test`.
      // `CupertinoNativeBackend.isAppKit` is a `static final` initialised from
      // `Platform.isMacOS`; the function does not take the platform as an
      // argument, and there is no seam to inject one. So this asserts a
      // consequence of the host rather than a fixed answer — on a Mac the
      // non-AppKit branch is unreachable, and on Linux CI the AppKit one is.
      expect(
        datePickerReason(minuteInterval: 5),
        CupertinoNativeBackend.isAppKit ? isNotNull : isNull,
      );
      // An interval of 1 is every minute, which is what both platforms do
      // anyway, so it is not a reason on either.
      expect(datePickerReason(minuteInterval: 1), isNull);
    });

    test('a platform reason joins the others in its declared position, which is last', () {
      final String? joined = datePickerReason(showDayOfWeek: true, minuteInterval: 5);
      if (CupertinoNativeBackend.isAppKit) {
        expect(joined!.split(', '), hasLength(2));
        expect(
          joined,
          '${datePickerReason(showDayOfWeek: true)}, '
          '${datePickerReason(minuteInterval: 5)}',
        );
      } else {
        expect(joined, datePickerReason(showDayOfWeek: true));
      }
    });
  });

  group('the timer picker', () {
    test('only the hm mode has a countdown equivalent', () {
      // The absence of a seconds wheel on `UIDatePicker.countDownTimer` is
      // the reason, so here the *false* argument is the unexpressible one.
      expect(timerPickerReason(isHoursAndMinutes: true), isNull);
      expect(timerPickerReason(isHoursAndMinutes: false), isNotNull);
    });

    test('a second interval is a reason but a minute interval is never asked about', () {
      // The sibling disagreement worth knowing: the date picker refuses
      // `minuteInterval != 1` on macOS, and this function does not mention
      // `minuteInterval` at all even though the widget passes one down to the
      // native control. That is consistent rather than an oversight —
      // `CupertinoNativeControl.timerPicker` has no AppKit backend, so the
      // only platform that can reach it is the one where the interval works.
      expect(timerPickerReason(secondInterval: 5), isNotNull);
      expect(timerPickerReason(secondInterval: 1), isNull);
    });

    test('the alignment must be the centre, and the row height the default', () {
      expect(timerPickerReason(isCentred: false), isNotNull);
      expect(timerPickerReason(isCentred: true), isNull);
      expect(timerPickerReason(itemExtent: 44.0, defaultItemExtent: 32.0), isNotNull);
      expect(timerPickerReason(itemExtent: 44.0, defaultItemExtent: 44.0), isNull);
    });

    test('the two pickers word their shared reasons identically', () {
      // `itemExtent`, `selectionOverlayBuilder` and `changeReportingBehavior`
      // are asked about by both functions. Same text in both means a caller
      // who matched on one string has matched on both.
      expect(
        timerPickerReason(itemExtent: 44.0),
        datePickerReason(itemExtent: 44.0),
      );
      expect(
        timerPickerReason(reportsOnScrollEnd: true),
        datePickerReason(reportsOnScrollEnd: true),
      );
    });
  });

  group('the wheel picker', () {
    test('rows a UIPickerView cannot be given up front are a reason', () {
      expect(
        pickerReason(
          childDelegate: ListWheelChildBuilderDelegate(
            builder: (BuildContext context, int index) => const Text('x'),
            childCount: 3,
          ),
        ),
        isNotNull,
      );
      expect(pickerReason(childDelegate: listDelegate()), isNull);
    });

    test('a row that is not plain text is a reason', () {
      // `titlesDescribed` is the describer's answer passed back in, so this
      // is the one reason the function cannot work out for itself.
      expect(pickerReason(titlesDescribed: false), isNotNull);
      expect(pickerReason(titlesDescribed: true), isNull);
    });

    test('a looping wheel is told that it loops, and told nothing untrue', () {
      // #64, and the reverse of what this test used to assert. A looping
      // delegate used to collect two other reasons as well as its own.
      // `ListWheelChildLoopingListDelegate` extends `ListWheelChildDelegate`
      // rather than `ListWheelChildListDelegate`, so it failed that type test
      // and was told its rows "are built lazily" — false, it is holding every
      // one of them — and, because `describeTitles` refuses it on the same
      // type test, was also told a row "holds a widget", which nothing had
      // looked at. Both pointed at the right painter and said the wrong thing,
      // and it is the string a caller reads.
      final ListWheelChildLoopingListDelegate looping =
          ListWheelChildLoopingListDelegate(children: const <Widget>[Text('A')]);
      expect(
        pickerReason(childDelegate: looping, looping: true),
        'UIPickerView does not loop',
      );
      // With the describer's own answer passed back in, which is what the call
      // site does: `describeTitles` returns null for a looping delegate, so
      // this is the combination a real looping picker produces.
      expect(
        pickerReason(childDelegate: looping, looping: true, titlesDescribed: false),
        'UIPickerView does not loop',
      );
      // The reason is not simply the delegate's type: a wheel whose rows a
      // UIPickerView really cannot be given up front still gets the lazy
      // sentence, so the gate above narrowed that entry rather than losing it.
      // And it gets *only* that one — a builder delegate used to be told a row
      // holds a widget as well, on the same unexamined evidence as the looping
      // one, though every row it builds may be a plain Text.
      expect(
        pickerReason(
          childDelegate: ListWheelChildBuilderDelegate(
            builder: (BuildContext context, int index) => const Text('x'),
            childCount: 1,
          ),
          titlesDescribed: false,
        ),
        'the rows are built lazily, and a UIPickerView needs them all up front',
      );
    });

    test('a joined wheel reason cannot be split back apart', () {
      // Worth knowing before anyone tries, and the reason nothing in this file
      // parses an answer: `describeFallback` joins with ', ' and two of the
      // wheel's own reasons contain ', ' themselves, so splitting on it yields
      // three pieces for two reasons. The switch's nine and the tab bar's two
      // do split cleanly; these do not, and nothing may rely on either.
      final String? reason = pickerReason(titlesDescribed: false, diameterRatio: 2.0);
      expect(
        reason,
        'a row holds a widget, and a UIPickerView row holds only a string, '
        'diameterRatio is not the default; UIPickerView has one cylinder',
      );
      expect(reason!.split(', '), hasLength(3));
    });

    test('each geometry knob is a reason only when it differs from upstream default', () {
      expect(pickerReason(diameterRatio: 1.07), isNull);
      expect(pickerReason(diameterRatio: 2.0), isNotNull);
      expect(pickerReason(offAxisFraction: 0.0), isNull);
      expect(pickerReason(offAxisFraction: 0.5), isNotNull);
      expect(pickerReason(magnification: 1.0), isNull);
      expect(pickerReason(magnification: 1.5), isNotNull);
      expect(pickerReason(squeeze: 1.45), isNull);
      expect(pickerReason(squeeze: 1.0), isNotNull);
      expect(pickerReason(useMagnifier: false), isNull);
      expect(pickerReason(useMagnifier: true), isNotNull);
      // The defaults are hard-coded in the function rather than passed in,
      // unlike the date picker's `defaultItemExtent`. So this is the one
      // place where upstream moving a default would silently turn every plain
      // picker into a fallback, and these four literals are the only thing
      // that would notice.
      expect(pickerReason(diameterRatio: 1.0699999), isNotNull);
    });

    test('a row height is expressible here but not in the date picker', () {
      // Two backends, the same question, different answers — both right.
      // `UIPickerView.rowHeight` is settable, so the wheel picker sends
      // `itemExtent` over the wire and never refuses it; `UIDatePicker` lays
      // its own rows out, so the date picker refuses any row height but the
      // default. Worth stating because the two widgets look alike and one of
      // them is built out of the other's columns.
      expect(pickerReason(), isNull);
      expect(datePickerReason(itemExtent: 44.0), isNotNull);
    });

    test('a missing selection overlay is a reason, where the date picker wants one', () {
      // The only reason in the package whose trigger is a property's
      // *absence*. `CupertinoPicker.selectionOverlay` defaults to a widget,
      // so null is what a caller writes to remove the highlight — and
      // `UIPickerView` always draws its own, so that is the configuration the
      // system control cannot express.
      expect(pickerReason(selectionOverlay: null), isNotNull);
      expect(pickerReason(), isNull);
      // Which is the opposite shape from how the date picker asks the same
      // question: there, null is the default and non-null is the reason.
      expect(datePickerReason(selectionOverlayBuilder: null), isNull);
    });

    test('a custom selection overlay is refused, like a custom one on the date picker', () {
      // #63, un-skipped. `selectionOverlay == null` used to be the only thing
      // asked about, so a caller who passed their own overlay was accepted and
      // the overlay then dropped: `NativeMeasuredView` keeps the Flutter
      // subtree laid out at `Opacity(opacity: 0.0)` and never paints it, so
      // the only highlight on screen was UIKit's own.
      //
      // The sibling decides this the other way: `datePickerFallbackReason`
      // refuses any non-null `selectionOverlayBuilder` for exactly this
      // reason. The default must stay expressible, which is why this is not
      // simply "non-null is a reason" as it is there.
      expect(pickerReason(selectionOverlay: const SizedBox()), isNotNull);
      expect(pickerReason(), isNull);
    });

    test('a default overlay with any of its three arguments moved is custom too', () {
      // The judgment call #63 names. `CupertinoPickerDefaultSelectionOverlay`
      // is a widget with arguments, so the type alone does not say "the
      // standard highlight": a pink one, or either uncapped edge, is as custom
      // as a hand-written box, and `UIPickerView` can draw none of them. So
      // the expressible case is that class with all three defaults.
      //
      // Not hypothetical: `CupertinoDatePicker` builds its own columns with
      // three instances of this class whose cap edges are off, so that the
      // highlights join up across the columns. A bare type test would have
      // called all three of those the default one.
      expect(
        pickerReason(
          selectionOverlay: const CupertinoPickerDefaultSelectionOverlay(
            background: CupertinoColors.systemPink,
          ),
        ),
        isNotNull,
      );
      expect(
        pickerReason(
          selectionOverlay: const CupertinoPickerDefaultSelectionOverlay(capStartEdge: false),
        ),
        isNotNull,
      );
      expect(
        pickerReason(
          selectionOverlay: const CupertinoPickerDefaultSelectionOverlay(capEndEdge: false),
        ),
        isNotNull,
      );
      // Written out rather than left to the default, and with the default
      // colour named explicitly: the same three values are the same request.
      expect(
        pickerReason(
          selectionOverlay: const CupertinoPickerDefaultSelectionOverlay(
            background: CupertinoColors.tertiarySystemFill,
            capStartEdge: true,
            capEndEdge: true,
          ),
        ),
        isNull,
      );
    });

    test('an empty wheel is a reason, and names itself rather than its rows', () {
      // #68. `CupertinoPicker` asserts nothing about `children`, so a wheel
      // with no rows is reachable, and a `UIPickerView` with none has nothing
      // to select. `describeTitles` now refuses it, so `titlesDescribed` is
      // false for an empty list as well as for an unreadable row — and the two
      // are told apart, so the string a caller reads is about the right thing
      // and only one of the two fires.
      final String? empty = pickerReason(
        childDelegate: ListWheelChildListDelegate(children: const <Widget>[]),
        titlesDescribed: false,
      );
      expect(empty, isNotNull);
      expect(empty, 'there are no rows, and a UIPickerView with none has nothing to select');
      // An unreadable row in a wheel that does have rows still gets its own
      // reason, which is the entry the empty case must not borrow.
      expect(
        pickerReason(titlesDescribed: false),
        'a row holds a widget, and a UIPickerView row holds only a string',
      );
    });
  });

  group('the stepper', () {
    test('a stepper that cannot report continuously keeps the painter on macOS', () {
      // `NSStepper` always reports every value a held press passes through
      // and has no property to stop it, so `continuous: false` is a request
      // AppKit cannot honour. As with the date picker's minute interval, only
      // the host's own branch is reachable from `flutter test`.
      expect(
        NativeCupertinoStepper.fallbackReason(continuous: false),
        CupertinoNativeBackend.isAppKit ? isNotNull : isNull,
      );
      // The default is continuous, and `UIStepper.isContinuous` exists, so
      // this one is expressible on both platforms.
      expect(NativeCupertinoStepper.fallbackReason(continuous: true), isNull);
    });
  });

  group('the activity indicators', () {
    test('a partially revealed spinner keeps the painter', () {
      expect(NativeCupertinoActivityIndicator.fallbackReason(progress: 1.0), isNull);
      expect(NativeCupertinoActivityIndicator.fallbackReason(progress: 0.5), isNotNull);
      expect(NativeCupertinoActivityIndicator.fallbackReason(progress: 0.0), isNotNull);
      // Not a threshold: anything short of fully revealed is refused, because
      // `UIActivityIndicatorView` draws all of its ticks or none.
      expect(NativeCupertinoActivityIndicator.fallbackReason(progress: 0.999), isNotNull);
    });

    test('progress means something different to the linear indicator', () {
      // The same property name, decided the other way, and both are right:
      // the spinner's `progress` is `partiallyRevealed`, a fraction of its
      // ticks to draw, which has no native form; the bar's is how full it is,
      // which is what `UIProgressView.progress` means.
      expect(NativeCupertinoActivityIndicator.fallbackReason(progress: 0.5), isNotNull);
      expect(NativeCupertinoLinearActivityIndicator.fallbackReason(height: 4.5), isNull);
    });

    test('a bar is refused only above the fixed native height', () {
      // `>`, not `>=`: a bar at exactly the limit still renders natively.
      expect(
        NativeCupertinoLinearActivityIndicator.fallbackReason(
          height: NativeCupertinoLinearActivityIndicator.maxNativeHeight,
        ),
        isNull,
      );
      expect(
        NativeCupertinoLinearActivityIndicator.fallbackReason(
          height: NativeCupertinoLinearActivityIndicator.maxNativeHeight + 0.01,
        ),
        isNotNull,
      );
      // A bar thinner than the native one is accepted and drawn at the
      // system's own 4pt, which is the half-point difference the doc comment
      // calls invisible.
      expect(NativeCupertinoLinearActivityIndicator.fallbackReason(height: 1.0), isNull);
    });
  });

  group('the button', () {
    test('a child with no native form is a reason', () {
      expect(buttonReason(child: const Text('OK')), isNull);
      expect(buttonReason(child: _symbol), isNull);
      expect(buttonReason(child: Container()), isNotNull);
      expect(buttonReason(child: const Text.rich(TextSpan(text: 'OK'))), isNotNull);
    });

    test('a row of an icon and a label is expressible only if it hugs them', () {
      expect(
        buttonReason(
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[_symbol, SizedBox(width: 8), Text('Share')],
          ),
        ),
        isNull,
      );
      // The default `mainAxisSize` is max, which a system control cannot
      // reproduce because it sizes its own content.
      expect(
        buttonReason(
          child: const Row(children: <Widget>[_symbol, Text('Share')]),
        ),
        isNotNull,
      );
    });

    test('a border radius is a reason only when its corners differ', () {
      expect(buttonReason(borderRadius: null), isNull);
      expect(buttonReason(borderRadius: BorderRadius.circular(8)), isNull);
      expect(
        buttonReason(borderRadius: const BorderRadius.only(topLeft: Radius.circular(8))),
        isNotNull,
      );
      // Uniform across the four corners but not round: one `cornerRadius`
      // cannot describe an ellipse either, which the x/y comparison catches
      // and a naive four-corner equality check would not.
      expect(
        buttonReason(
          borderRadius: const BorderRadius.all(Radius.elliptical(8, 4)),
        ),
        isNotNull,
      );
    });

    test('the nine alignments map and nothing else does', () {
      for (final Alignment alignment in <Alignment>[
        Alignment.topLeft,
        Alignment.topCenter,
        Alignment.topRight,
        Alignment.centerLeft,
        Alignment.center,
        Alignment.centerRight,
        Alignment.bottomLeft,
        Alignment.bottomCenter,
        Alignment.bottomRight,
      ]) {
        expect(buttonReason(alignment: alignment), isNull, reason: '$alignment');
      }
      // Three stops per axis, so anything between them has no native form.
      expect(buttonReason(alignment: const Alignment(0.5, 0.0)), isNotNull);
      expect(buttonReason(alignment: const Alignment(0.0, -0.9)), isNotNull);
    });

    test('a directional alignment maps when it does not depend on the direction', () {
      // Surprising, and right, and what the function's own comment now says —
      // it used to claim that "an AlignmentDirectional or an off-grid
      // Alignment keeps the painter", wrong for three of the nine (#64).
      // `AlignmentGeometry` defines `==` and `hashCode` over the triple
      // (_x, _start, _y) and neither subclass overrides them, so
      // `AlignmentDirectional.center` is *equal* to `Alignment.center`, with
      // the same hash, and the map finds it — as it does for the other two
      // whose horizontal half is the middle, where start and end mean the same
      // place. Accepting those is correct: the encoding is the same map
      // lookup, so nothing is dropped.
      expect(buttonReason(alignment: AlignmentDirectional.center), isNull);
      expect(buttonReason(alignment: AlignmentDirectional.topCenter), isNull);
      expect(buttonReason(alignment: AlignmentDirectional.bottomCenter), isNull);
      // The six that do depend on the direction are refused, which is the
      // half that matters: `start` is not `left` until a text direction says
      // so, and this function is not given one.
      expect(buttonReason(alignment: AlignmentDirectional.topStart), isNotNull);
      expect(buttonReason(alignment: AlignmentDirectional.centerStart), isNotNull);
      expect(buttonReason(alignment: AlignmentDirectional.centerEnd), isNotNull);
      expect(buttonReason(alignment: AlignmentDirectional.bottomEnd), isNotNull);
    });

    test('a pressed opacity equal to the default is not a reason', () {
      // A default that is not null, so both directions matter: the native
      // button runs UIKit's own press feedback, which is what 0.4 asks for,
      // and anything else is a request to fade the platform view instead.
      expect(buttonReason(pressedOpacity: 0.4), isNull);
      expect(buttonReason(pressedOpacity: 0.3), isNotNull);
      expect(buttonReason(pressedOpacity: 1.0), isNotNull);
      expect(buttonReason(pressedOpacity: 0.0), isNotNull);
    });

    test('an explicitly null pressed opacity is a reason', () {
      // #63, un-skipped. `pressedOpacity` defaults to 0.4 in all three
      // `CupertinoButton` constructors, so null can only come from a caller
      // writing it, and upstream documents what it means: "If null, opacity
      // will not change on pressed if using your own custom effects is
      // desired" — `_opacityTween.end = widget.pressedOpacity ?? 1.0`, so the
      // painted button does not fade at all.
      //
      // The native button fades anyway, because it runs its own feedback. The
      // check used to carry a `pressedOpacity != null &&` guard, which read
      // null as the unset case — the opposite of what it means — so the one
      // configuration asking for *no* press feedback was accepted and then
      // ignored, while 0.3, a weaker version of the same request, was refused.
      expect(buttonReason(pressedOpacity: null), isNotNull);
      expect(buttonReason(pressedOpacity: 0.4), isNull);
    });

    test('two reasons fire together in the declared order', () {
      final String? joined = buttonReason(
        child: Container(),
        pressedOpacity: 0.3,
      );
      expect(
        joined,
        '${buttonReason(child: Container())}, '
        '${buttonReason(pressedOpacity: 0.3)}',
      );
    });
  });

  group('the tab bar', () {
    test('an icon with no SF Symbol is a reason', () {
      expect(tabBarReason(), isNull);
      expect(
        tabBarReason(
          items: <BottomNavigationBarItem>[
            BottomNavigationBarItem(icon: Container(), label: 'Custom'),
          ],
        ),
        isNotNull,
      );
      // One bad item in a bar of good ones is enough, because the bar is
      // described as a whole or not at all.
      expect(
        tabBarReason(
          items: <BottomNavigationBarItem>[
            const BottomNavigationBarItem(icon: _symbol, label: 'Share'),
            BottomNavigationBarItem(icon: Container(), label: 'Custom'),
          ],
        ),
        isNotNull,
      );
    });

    test('an icon from outside the Cupertino font has no symbol either', () {
      // `nameFor` checks the font family before the code point, so a glyph
      // that happens to share a code point with a mapped `CupertinoIcons` one
      // is still refused.
      expect(
        tabBarReason(
          items: const <BottomNavigationBarItem>[
            BottomNavigationBarItem(icon: Icon(IconData(0xf220)), label: 'Share'),
          ],
        ),
        isNotNull,
      );
    });

    test('the border is one argument now, and it is the one that decides', () {
      // #64, and the reverse of what this test used to assert. There was a
      // `required Border? border` the body never read, so the two could be
      // passed disagreeing — a bar with a custom border and a true
      // `borderIsDefault` rendered natively and lost it. It is dropped rather
      // than made the decision, unlike the date picker's `mode`: the value
      // the flag compares against is `_kDefaultTabBarBorder`, private to
      // `bottom_tab_bar.dart`, so this function cannot do the comparison and
      // a copy of that constant here would be a second one to keep in step.
      expect(tabBarReason(borderIsDefault: true), isNull);
      expect(tabBarReason(borderIsDefault: false), 'border is not the default');
    });

    test('a border that is not the default is a reason, including no border at all', () {
      // `UITabBar` draws its own hairline and offers no way to replace or
      // remove it, so `border: null` — which upstream reads as "no
      // separator" — is as unexpressible as a custom one. The call site
      // compares against upstream's own default `Border`, so this is the only
      // place the "null is not the default either" case is visible.
      expect(tabBarReason(borderIsDefault: false), isNotNull);
      expect(tabBarReason(borderIsDefault: true), isNull);
    });

    test('both of the bar reasons fire together, icons first', () {
      final String? joined = tabBarReason(
        items: <BottomNavigationBarItem>[
          BottomNavigationBarItem(icon: Container(), label: 'Custom'),
        ],
        borderIsDefault: false,
      );
      expect(joined!.split(', '), hasLength(2));
      expect(
        joined,
        '${tabBarReason(items: <BottomNavigationBarItem>[
              BottomNavigationBarItem(icon: Container(), label: 'Custom'),
            ])}, ${tabBarReason(borderIsDefault: false)}',
      );
    });
  });

  group('the segmented control', () {
    test('a segment that is neither text nor a symbol is a reason', () {
      expect(
        NativeCupertinoSegmentedControl.fallbackReason(
          children: const <Widget>[Text('A'), Text('B')],
        ),
        isNull,
      );
      expect(
        NativeCupertinoSegmentedControl.fallbackReason(
          children: const <Widget>[Text('A'), _symbol],
        ),
        isNull,
      );
      expect(
        NativeCupertinoSegmentedControl.fallbackReason(
          children: <Widget>[const Text('A'), Container()],
        ),
        isNotNull,
      );
    });

    test('the offending segment is named, and only the first of them', () {
      // This is the only one of the twelve that does not go through
      // `describeFallback`: it returns early with the runtimeType of the
      // first child it cannot describe, so a control with two bad segments
      // reports one. Useful — a caller reading this string learns which
      // widget to change — and different from how the tab bar answers the
      // same question, which is tested below.
      final String? reason = NativeCupertinoSegmentedControl.fallbackReason(
        children: <Widget>[const Text('A'), Container(), const Placeholder()],
      );
      expect(reason, contains('Container'));
      expect(reason, isNot(contains('Placeholder')));
    });

    test('the two bars of children answer the same question differently', () {
      // Both reduce a child to a string or a symbol and refuse anything else.
      // The segmented control names the type it could not describe; the tab
      // bar reports a fixed sentence and leaves the caller to find the item.
      // Neither is wrong, but a caller cannot treat the two strings alike.
      final String? segments = NativeCupertinoSegmentedControl.fallbackReason(
        children: <Widget>[Container()],
      );
      final String? tabs = tabBarReason(
        items: <BottomNavigationBarItem>[
          BottomNavigationBarItem(icon: Container(), label: 'Custom'),
        ],
      );
      expect(segments, contains('Container'));
      expect(tabs, isNotNull);
      expect(tabs, isNot(contains('Container')));
    });
  });

  group('these tests are not a ritual', () {
    test('describeFallback really does tell a reason from no reason', () {
      // Eleven of the twelve functions answer through this one, and most of
      // the assertions above are `isNull`. If `describeFallback` ever
      // returned null unconditionally, every one of those would still pass
      // while the package silently rendered every configuration natively.
      expect(CupertinoNativeBackend.describeFallback(<String, bool>{}), isNull);
      expect(CupertinoNativeBackend.describeFallback(<String, bool>{'a': false}), isNull);
      expect(CupertinoNativeBackend.describeFallback(<String, bool>{'a': true}), 'a');
      expect(
        CupertinoNativeBackend.describeFallback(<String, bool>{'a': true, 'b': true}),
        'a, b',
      );
      // Declaration order, not sort order: the same two reasons declared the
      // other way round read the other way round.
      expect(
        CupertinoNativeBackend.describeFallback(<String, bool>{'b': true, 'a': true}),
        'b, a',
      );
      expect(
        CupertinoNativeBackend.describeFallback(<String, bool>{'a': true, 'b': false}),
        'a',
      );
    });

    test('the describers behind these answers really do describe', () {
      // Three of the twelve ask a describer rather than a property, so their
      // "expressible" answers above depend on the SF Symbol table and on
      // `titleOf`. If `CupertinoIcons.share` lost its symbol, those tests
      // would flip to reasons for a reason that has nothing to do with the
      // decision being tested — and the per-flag tests would go on passing.
      expect(CupertinoSfSymbols.has(CupertinoIcons.share), isTrue);
      expect(CupertinoSfSymbols.has(CupertinoIcons.trash), isTrue);
      expect(NativeCupertinoTabBar.describe(const <BottomNavigationBarItem>[
        BottomNavigationBarItem(icon: _symbol, label: 'Share'),
      ]), isNotNull);
      expect(NativeCupertinoButton.describe(const Text('OK')), isNotNull);
      expect(NativeCupertinoButton.describe(Container()), isNull);
    });

    test('a platform-dependent reason reads the host, not the widget tree', () {
      // Why two branches in this file are untestable rather than untested.
      // `isAppKit` is `!kIsWeb && Platform.isMacOS`, captured in a
      // `static final`, so it is a property of the machine running the suite
      // — overriding the target platform the way a widget test would does not
      // move it, and neither does anything else available from Dart.
      final bool host = Platform.isMacOS;
      expect(CupertinoNativeBackend.isAppKit, host);
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      expect(CupertinoNativeBackend.isAppKit, host);
      expect(datePickerReason(minuteInterval: 5) != null, host);
      expect(NativeCupertinoStepper.fallbackReason(continuous: false) != null, host);
    });

    test('the backend is off here, which is why these functions are the only witness', () {
      // `shouldRenderNatively` is false for everything under `flutter test`,
      // so no assertion in this file could have been written against rendered
      // output instead.
      expect(CupertinoNativeBackend.isAvailable, isFalse);
      expect(CupertinoNativeBackend.isFlutterTest, isTrue);
    });
  });
}
