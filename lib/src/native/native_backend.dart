// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../switch.dart';
/// @docImport '../slider.dart';
library;

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'ffi/native_bindings.dart';
import 'native_control.dart';

/// How a Cupertino widget that has a native backend should render.
enum CupertinoNativeRenderingMode {
  /// Render the real system control wherever one is available, and fall back
  /// to the Flutter-painted implementation everywhere else.
  ///
  /// This is the default. "Available" means all of:
  ///
  ///  * the platform is iOS or macOS,
  ///  * the control has a backend on that platform
  ///    (see [CupertinoNativeControl]),
  ///  * the widget's configuration is expressible by the system control
  ///    (see [CupertinoNativeBackend.describeFallback]),
  ///  * the process is not a `flutter test` run — platform views do not
  ///    composite under [WidgetTester], so tests see the Flutter-painted
  ///    implementation and therefore behave exactly as upstream's do.
  auto,

  /// Never render natively; always use the Flutter-painted implementation.
  ///
  /// This makes the widget behave identically to `package:cupertino_ui`, which
  /// is useful for golden tests, for screenshots that must match a design, and
  /// to work around a platform-view compositing cost in a specific subtree.
  never,
}

/// Decides whether Cupertino widgets in a subtree render as real system
/// controls.
///
/// Without one of these in the tree, [CupertinoNativeRenderingMode.auto]
/// applies. Insert one to pin a subtree:
///
/// ```dart
/// CupertinoNativeRendering(
///   mode: CupertinoNativeRenderingMode.never,
///   child: RepaintBoundary(child: SettingsPanel()),
/// )
/// ```
///
/// A single control can be pinned independently of the rest with [disabled]:
///
/// ```dart
/// CupertinoNativeRendering(
///   disabled: <CupertinoNativeControl>{CupertinoNativeControl.textField},
///   child: SignUpForm(),
/// )
/// ```
class CupertinoNativeRendering extends InheritedWidget {
  /// Creates a scope that controls native rendering for its descendants.
  const CupertinoNativeRendering({
    super.key,
    this.mode = CupertinoNativeRenderingMode.auto,
    this.disabled = const <CupertinoNativeControl>{},
    required super.child,
  });

  /// How descendants should render.
  final CupertinoNativeRenderingMode mode;

  /// Controls that must use the Flutter-painted implementation even when [mode]
  /// is [CupertinoNativeRenderingMode.auto].
  final Set<CupertinoNativeControl> disabled;

  /// The rendering scope that applies at [context], if any.
  static CupertinoNativeRendering? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<CupertinoNativeRendering>();
  }

  @override
  bool updateShouldNotify(CupertinoNativeRendering oldWidget) {
    return mode != oldWidget.mode || !setEquals(disabled, oldWidget.disabled);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(EnumProperty<CupertinoNativeRenderingMode>('mode', mode));
    properties.add(
      IterableProperty<CupertinoNativeControl>(
        'disabled',
        disabled,
        ifEmpty: null,
      ),
    );
  }
}

/// Entry point for the native rendering decision.
abstract final class CupertinoNativeBackend {
  /// Whether this process can embed native controls at all.
  ///
  /// False on web and on every non-Apple platform, and false under
  /// `flutter test`: the widget tester has no platform-view compositor, so a
  /// [UiKitView] there renders nothing and reports no size. Falling back in
  /// tests is what lets this package run `package:cupertino_ui`'s own test
  /// suite unmodified.
  static bool get isAvailable => _isAvailable;
  static final bool _isAvailable = _computeIsAvailable();

  static bool _computeIsAvailable() {
    if (kIsWeb) {
      return false;
    }
    if (!Platform.isIOS && !Platform.isMacOS) {
      return false;
    }
    return !isFlutterTest;
  }

  /// Whether a native control here would be an AppKit one.
  ///
  /// A few fallback reasons are platform-specific in a way
  /// [supportedControls] cannot express, because they depend on the widget's
  /// configuration as well as on the platform: `NSDatePicker` has no minute
  /// granularity, so a picker that asked for one keeps the painter on macOS
  /// and renders natively on iOS.
  static bool get isAppKit => _isAppKit;
  static final bool _isAppKit = !kIsWeb && Platform.isMacOS;

  /// Whether the process is a `flutter test` run.
  ///
  /// `flutter test` sets `FLUTTER_TEST=true` in the child environment. This is
  /// the same signal the Flutter tool itself documents for test-only branches.
  static bool get isFlutterTest => _isFlutterTest;
  static final bool _isFlutterTest =
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// Which controls have a backend on the current platform.
  ///
  /// The two platforms do not offer the same controls, and this is where that
  /// is recorded.
  ///
  /// AppKit has no wheel picker and no countdown-timer control, so
  /// [CupertinoNativeControl.picker] and
  /// [CupertinoNativeControl.timerPicker] are iOS-only. UIKit has neither a
  /// checkbox nor a radio button — iOS expresses both as list-row checkmarks —
  /// so [CupertinoNativeControl.checkbox] and [CupertinoNativeControl.radio]
  /// are macOS-only, and those widgets keep their Flutter-painted look on iOS.
  /// That is the right answer rather than a gap: there is no system control
  /// there to be more faithful to. [CupertinoNativeControl.tabBar] is iOS-only
  /// for the same reason in the other direction: a Mac app puts that navigation
  /// in a toolbar or a sidebar, and AppKit has no bottom tab bar.
  /// Some entries also need a system newer than the plugin's own deployment
  /// floor — `NSComboButton` is macOS 13 — and those are filtered out here on
  /// a machine that cannot run them. The
  /// version comes from [NativeBindings.osVersion], a synchronous FFI read,
  /// because this is consulted inside `build`. When that read is unavailable
  /// the version-gated controls are left out: an absent backend falls back to
  /// the Flutter painter, while a promised one that is not there renders an
  /// empty platform view.
  static Set<CupertinoNativeControl> get supportedControls => _supportedControls;
  static final Set<CupertinoNativeControl> _supportedControls =
      _computeSupportedControls();

  static Set<CupertinoNativeControl> _computeSupportedControls() {
    if (kIsWeb) {
      return const <CupertinoNativeControl>{};
    }
    final Set<CupertinoNativeControl> base;
    if (Platform.isIOS) {
      base = _iosControls;
    } else if (Platform.isMacOS) {
      base = _macOSControls;
    } else {
      return const <CupertinoNativeControl>{};
    }
    final CupertinoOSVersion? running = NativeBindings.osVersion;
    return Set<CupertinoNativeControl>.unmodifiable(
      base.where((CupertinoNativeControl control) {
        final CupertinoOSVersion? minimum = Platform.isMacOS
            ? control.minimumMacOS
            : control.minimumIOS;
        if (minimum == null) {
          return true;
        }
        // A null reading is the FFI bridge not answering, and a control that
        // needs a version it cannot confirm falls back rather than guesses: an
        // embedded view of a class the running system has never heard of is a
        // blank box, where the fallback is the widget working.
        return running != null && running >= minimum;
      }),
    );
  }

  static const Set<CupertinoNativeControl> _iosControls = <CupertinoNativeControl>{
    CupertinoNativeControl.switchControl,
    CupertinoNativeControl.slider,
    CupertinoNativeControl.activityIndicator,
    CupertinoNativeControl.linearActivityIndicator,
    CupertinoNativeControl.button,
    CupertinoNativeControl.icon,
    CupertinoNativeControl.tabBar,
    CupertinoNativeControl.barMaterial,
    CupertinoNativeControl.glassContainer,
    CupertinoNativeControl.datePicker,
    CupertinoNativeControl.timerPicker,
    CupertinoNativeControl.picker,
    CupertinoNativeControl.segmentedControl,
    CupertinoNativeControl.slidingSegmentedControl,
    CupertinoNativeControl.textField,
    CupertinoNativeControl.searchTextField,
    CupertinoNativeControl.stepper,
    CupertinoNativeControl.pageControl,
    CupertinoNativeControl.colorWell,
    CupertinoNativeControl.popUpButton,
    CupertinoNativeControl.toolbar,
    CupertinoNativeControl.searchBar,
    CupertinoNativeControl.pasteControl,
    CupertinoNativeControl.contentUnavailableView,
    CupertinoNativeControl.webView,
    CupertinoNativeControl.mapView,
    CupertinoNativeControl.textView,
    CupertinoNativeControl.calendarView,
  };

  static const Set<CupertinoNativeControl> _macOSControls = <CupertinoNativeControl>{
    CupertinoNativeControl.switchControl,
    CupertinoNativeControl.checkbox,
    CupertinoNativeControl.radio,
    CupertinoNativeControl.slider,
    CupertinoNativeControl.activityIndicator,
    CupertinoNativeControl.linearActivityIndicator,
    CupertinoNativeControl.button,
    CupertinoNativeControl.icon,
    CupertinoNativeControl.barMaterial,
    CupertinoNativeControl.datePicker,
    CupertinoNativeControl.segmentedControl,
    CupertinoNativeControl.slidingSegmentedControl,
    CupertinoNativeControl.textField,
    CupertinoNativeControl.searchTextField,
    CupertinoNativeControl.comboButton,
    CupertinoNativeControl.comboBox,
    CupertinoNativeControl.tokenField,
    CupertinoNativeControl.pathControl,
    CupertinoNativeControl.levelIndicator,
    CupertinoNativeControl.box,
    CupertinoNativeControl.helpButton,
    CupertinoNativeControl.disclosureButton,
    CupertinoNativeControl.scrubber,
    CupertinoNativeControl.glassContainer,
    CupertinoNativeControl.stepper,
    CupertinoNativeControl.colorWell,
    CupertinoNativeControl.popUpButton,
    CupertinoNativeControl.webView,
    CupertinoNativeControl.mapView,
    CupertinoNativeControl.textView,
    CupertinoNativeControl.calendarView,
  };

  /// Whether [control] should render natively at [context].
  ///
  /// Call this from a widget's `build`, and pass [fallback] to describe any
  /// part of that widget's configuration the system control cannot express.
  /// When [fallback] is non-null the Flutter-painted implementation is used for
  /// that instance, so a property is never silently dropped: a
  /// `CupertinoSwitch` with a `thumbIcon` keeps painting its thumb icon rather
  /// than losing it to a `UISwitch`.
  static bool shouldRenderNatively(
    BuildContext context,
    CupertinoNativeControl control, {
    String? fallback,
  }) {
    if (!isAvailable) {
      return false;
    }
    if (!supportedControls.contains(control)) {
      return false;
    }
    if (fallback != null) {
      return false;
    }
    final CupertinoNativeRendering? scope = CupertinoNativeRendering.maybeOf(context);
    if (scope == null) {
      return true;
    }
    if (scope.mode == CupertinoNativeRenderingMode.never) {
      return false;
    }
    return !scope.disabled.contains(control);
  }

  /// Joins the reasons a widget instance cannot be rendered natively into a
  /// single description, or returns null when every reason is absent.
  ///
  /// Each entry maps the text describing an unsupported configuration to
  /// whether that configuration is present.
  ///
  /// ```dart
  /// CupertinoNativeBackend.describeFallback(<String, bool>{
  ///   'thumbIcon is set': widget.thumbIcon != null,
  ///   'activeThumbImage is set': widget.activeThumbImage != null,
  /// })
  /// ```
  ///
  /// **The result cannot be parsed back.** It is for a human to read and for
  /// [shouldRenderNatively]'s null test, and nothing else. The join is
  /// `', '`, and individual reasons contain `', '` themselves — `'prefix is a
  /// widget, and leftView cannot hold one'`, `'the rows are built lazily, and
  /// a UIPickerView needs them all up front'` — so `split(', ')` yields more
  /// pieces than there were reasons. Nothing consumes it that way today, and
  /// nothing should start: a caller who needs the reasons apart should be
  /// given the map, not the string. Pinned by the test 'a joined wheel reason
  /// cannot be split back apart'.
  static String? describeFallback(Map<String, bool> reasons) {
    List<String>? present;
    for (final MapEntry<String, bool> reason in reasons.entries) {
      if (reason.value) {
        (present ??= <String>[]).add(reason.key);
      }
    }
    return present?.join(', ');
  }
}
