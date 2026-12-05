// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_stepper.dart';
library;

import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoStepper] as a real `UIStepper` (iOS) or `NSStepper`
/// (macOS).
///
/// Not a public widget: [CupertinoStepper] builds it when the system control
/// can express the configuration, and paints the two halves itself otherwise.
class NativeCupertinoStepper extends StatefulWidget {
  /// Creates the native backing for a [CupertinoStepper].
  const NativeCupertinoStepper({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.wraps,
    required this.autorepeat,
    required this.continuous,
    required this.onChanged,
  });

  /// The value the control sits at. `UIStepper.value`, `NSStepper`'s
  /// `doubleValue`.
  final double value;

  /// The lowest value a press can reach. `UIStepper.minimumValue`,
  /// `NSStepper.minValue`.
  final double min;

  /// The highest value a press can reach. `UIStepper.maximumValue`,
  /// `NSStepper.maxValue`.
  final double max;

  /// How far one press moves the value. `UIStepper.stepValue`,
  /// `NSStepper.increment`.
  final double step;

  /// Whether a press past an end lands on the other one. `UIStepper.wraps`,
  /// `NSStepper.valueWraps`.
  final bool wraps;

  /// Whether holding a half down keeps changing the value.
  /// `UIStepper.autorepeat`, `NSStepper.autorepeat`.
  final bool autorepeat;

  /// Whether a held press reports every value it passes through.
  /// `UIStepper.isContinuous`, and nothing on AppKit — see [fallbackReason].
  final bool continuous;

  /// Called with the value the control moved to. Null disables it, which is
  /// `isEnabled = false` on both platforms.
  final ValueChanged<double>? onChanged;

  /// Why this configuration cannot be rendered by a system stepper, or null if
  /// it can.
  ///
  /// `UIStepper` carries all seven properties. `NSStepper` carries six: an
  /// AppKit stepper always reports every value a held press passes through,
  /// and there is no property — on `NSStepper`, on `NSStepperCell` or on
  /// `NSControl` — documented to stop it. So a stepper asked for
  /// `continuous: false` on macOS keeps the Flutter-painted halves, which do
  /// honour it, rather than reaching a real `NSStepper` that would quietly
  /// report every intermediate value.
  static String? fallbackReason({required bool continuous}) {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'continuous: false has no NSStepper equivalent':
          CupertinoNativeBackend.isAppKit && !continuous,
    });
  }

  @override
  State<NativeCupertinoStepper> createState() => _NativeCupertinoStepperState();
}

class _NativeCupertinoStepperState extends State<NativeCupertinoStepper> implements StepperEvents {
  NativePropertyPush<StepperProperties> _bind(String suffix) {
    StepperEvents.setUp(this, messageChannelSuffix: suffix);
    return StepperApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    StepperEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onChanged(double value) {
    // The system control has already moved. Report where it moved to; the
    // parent decides whether the change sticks, and the rebuild pushes the
    // authoritative value back down. Writing `value` natively fires no action
    // on either platform, so that echo cannot come back around.
    widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final StepperProperties properties = StepperProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      value: widget.value,
      minimumValue: widget.min,
      maximumValue: widget.max,
      stepValue: widget.step,
      wraps: widget.wraps,
      autorepeat: widget.autorepeat,
      continuous: widget.continuous,
      enabled: widget.onChanged != null,
    );

    return NativeControlView<StepperProperties>(
      control: CupertinoNativeControl.stepper,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
