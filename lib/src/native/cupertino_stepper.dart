// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../slider.dart';
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../colors.dart';
import '../icons.dart';
import 'backends/native_stepper.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';

/// The box a stepper occupies, on both platforms.
///
/// `UIStepper`'s intrinsic content size is 94x32, and it is 94x32 at every
/// Dynamic Type size and whatever space it is offered — it has no label to
/// grow around. `NSStepper` is 20x24 and centres its own cell inside a larger
/// frame, so it sits in the middle of this box rather than being stretched
/// across it: two arrow glyphs pulled to 94 points wide would be AppKit's
/// stepper in name only.
///
/// One box for both platforms, rather than each platform's own, because this
/// is what decides where the widgets *around* the stepper land. A Mac that
/// renders natively, a `flutter test` run that cannot, and an iPhone must all
/// lay out the same, which is the same contract [NativeMeasuredView] keeps
/// everywhere else in this package.
const Size _kStepperSize = Size(94.0, 32.0);

/// The painted stepper's metrics, measured off a `UIStepper`'s own view
/// hierarchy at 94x32: an 8-point rounded background, two 46.5-point halves
/// and the 1-point divider between them.
const double _kStepperRadius = 8.0;
const double _kStepperDividerWidth = 1.0;

/// UIKit draws each glyph 18 points wide inside its half. A Cupertino glyph
/// reads at about that width when its box is a little larger.
const double _kStepperGlyphSize = 21.0;

/// How long a held half waits before it starts repeating, and how fast it
/// repeats once it has.
///
/// `UIStepper.autorepeat` is the real thing and UIKit does not publish its
/// timing, so these are an approximation and only the painted halves use
/// them. A native stepper keeps UIKit's own rate.
const Duration _kAutorepeatDelay = Duration(milliseconds: 500);
const Duration _kAutorepeatInterval = Duration(milliseconds: 100);

/// An iOS-style stepper: a minus half and a plus half that move a value by a
/// fixed amount.
///
/// On iOS this is a real `UIStepper` and on macOS a real `NSStepper`. UIKit
/// and AppKit both own the press-and-hold repeat, the disabled ends and the
/// pressed state of each half, which is the whole of this control's
/// behaviour.
///
/// There is no `CupertinoStepper` in `package:cupertino_ui`, so this widget's
/// API is this package's own. It is shaped like [CupertinoSlider]: the stepper
/// holds no state, and [onChanged] reports the value the control moved to for
/// the parent to accept and pass back down.
///
/// ```dart
/// CupertinoStepper(
///   value: _quantity,
///   min: 1,
///   max: 10,
///   onChanged: (double value) => setState(() => _quantity = value),
/// )
/// ```
///
/// Every default here is the system control's own, from `UIStepper.h`: a 0 to
/// 100 range, a step of 1, no wrapping, and autorepeat and continuous
/// reporting both on. `NSStepper` disagrees about two of them — it starts at a
/// 0 to 59 range with `valueWraps` on — but this widget always sends all seven
/// values down, so an AppKit stepper is never left on its own defaults.
///
/// ## Where there is no system stepper
///
/// Under `flutter test`, on every non-Apple platform, and on macOS when
/// [continuous] is false (AppKit cannot express that — see
/// [NativeCupertinoStepper.fallbackReason]), the two halves are painted and
/// driven by this package: they step, they repeat while held, they dim at an
/// end they cannot pass, and they honour [continuous] by reporting only the
/// value a hold settles on.
///
/// See also:
///
///  * [CupertinoNativeControl.stepper], the backend this widget renders
///    through.
///  * <https://developer.apple.com/design/human-interface-guidelines/steppers/>
class CupertinoStepper extends StatelessWidget {
  /// Creates an iOS-style stepper.
  ///
  /// The stepper keeps no state of its own: [onChanged] fires with the value
  /// the control moved to, and the parent is expected to rebuild this widget
  /// with it.
  const CupertinoStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0.0,
    this.max = 100.0,
    this.step = 1.0,
    this.wraps = false,
    this.autorepeat = true,
    this.continuous = true,
  }) : assert(min < max, 'UIStepper requires minimumValue < maximumValue.'),
       assert(step > 0.0, 'UIStepper requires stepValue > 0.'),
       assert(value >= min && value <= max, 'Both system steppers clamp value to the range.');

  /// The currently selected value.
  ///
  /// Both system controls clamp this to [min] and [max], so it is asserted to
  /// be inside the range rather than silently moved.
  final double value;

  /// Called with the value the stepper moved to.
  ///
  /// If null, the stepper is disabled: `isEnabled` goes to false on the system
  /// control, and the painted halves stop responding.
  ///
  /// ```dart
  /// CupertinoStepper(
  ///   value: _value,
  ///   onChanged: (double value) {
  ///     setState(() {
  ///       _value = value;
  ///     });
  ///   },
  /// )
  /// ```
  final ValueChanged<double>? onChanged;

  /// The lowest value a press can reach.
  ///
  /// Defaults to 0.0, which is `UIStepper.minimumValue`'s default.
  final double min;

  /// The highest value a press can reach.
  ///
  /// Defaults to 100.0, which is `UIStepper.maximumValue`'s default.
  final double max;

  /// How far one press moves [value].
  ///
  /// Defaults to 1.0, which is `UIStepper.stepValue`'s default.
  final double step;

  /// Whether a press past one end lands on the other.
  ///
  /// Defaults to false, which is `UIStepper.wraps`' default. `NSStepper`
  /// starts this on, so the two system controls disagree and this follows
  /// UIKit; the value is always sent down explicitly either way.
  final bool wraps;

  /// Whether holding a half down keeps moving [value].
  ///
  /// Defaults to true, which is `UIStepper.autorepeat`'s default. With it off,
  /// a hold moves the value exactly once.
  final bool autorepeat;

  /// Whether a held press reports every value it passes through, or only the
  /// one it settles on.
  ///
  /// Defaults to true, which is `UIStepper.isContinuous`'s default.
  ///
  /// AppKit has nothing that expresses this: an `NSStepper` being held always
  /// reports every step. Rather than drop the property, a macOS stepper asked
  /// for false renders the painted halves instead, which do honour it.
  final bool continuous;

  @override
  Widget build(BuildContext context) {
    _PaintedStepper painted({required bool measuring}) {
      return _PaintedStepper(
        value: value,
        min: min,
        max: max,
        step: step,
        wraps: wraps,
        autorepeat: autorepeat,
        continuous: continuous,
        onChanged: onChanged,
        measuring: measuring,
      );
    }

    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.stepper,
      fallback: NativeCupertinoStepper.fallbackReason(continuous: continuous),
    )) {
      return painted(measuring: false);
    }
    // The painted halves are also the measure: they lay out, they are never
    // painted, and the system control fills the box they produced. See
    // _kStepperSize for why that box is the same on both platforms.
    return NativeMeasuredView(
      sizedBy: painted(measuring: true),
      child: NativeCupertinoStepper(
        value: value,
        min: min,
        max: max,
        step: step,
        wraps: wraps,
        autorepeat: autorepeat,
        continuous: continuous,
        onChanged: onChanged,
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('value', value));
    properties.add(DoubleProperty('min', min));
    properties.add(DoubleProperty('max', max));
    properties.add(DoubleProperty('step', step));
    properties.add(FlagProperty('wraps', value: wraps, ifTrue: 'wraps'));
  }
}

/// The two halves, painted by this package where there is no system stepper.
///
/// This is the whole control and not a sketch of one: a half steps on a tap,
/// repeats while held when [autorepeat] is on, refuses to pass an end it
/// cannot wrap around, and withholds the intermediate values of a hold when
/// [continuous] is off. It runs under `flutter test` and anywhere a platform
/// view cannot, so it has to work.
class _PaintedStepper extends StatefulWidget {
  const _PaintedStepper({
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.wraps,
    required this.autorepeat,
    required this.continuous,
    required this.onChanged,
    required this.measuring,
  });

  final double value;
  final double min;
  final double max;
  final double step;
  final bool wraps;
  final bool autorepeat;
  final bool continuous;
  final ValueChanged<double>? onChanged;

  /// Whether this tree exists only to be laid out.
  ///
  /// The measuring copy is never painted or hit-tested, so it is built without
  /// the gesture recognisers, the semantics actions and the repeat timer. The
  /// geometry is identical either way: [_kStepperSize] does not depend on any
  /// of them.
  final bool measuring;

  @override
  State<_PaintedStepper> createState() => _PaintedStepperState();
}

class _PaintedStepperState extends State<_PaintedStepper> {
  Timer? _repeat;

  /// The value a hold has reached and not yet reported, while the stepper is
  /// not continuous.
  ///
  /// Null whenever the parent's value is authoritative, which is every other
  /// moment.
  double? _held;

  double get _value => _held ?? widget.value;

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  /// Where one press in [direction] lands, or null when it cannot move.
  ///
  /// A partial step at an end is clamped rather than refused — both system
  /// controls clamp the value to the range — so a half is dead only once the
  /// value is already sitting on the end it would pass.
  double? _stepped(double direction) {
    final double from = _value;
    final double raw = from + direction * widget.step;
    if (raw > widget.max) {
      if (widget.wraps) {
        return widget.min;
      }
      return from < widget.max ? widget.max : null;
    }
    if (raw < widget.min) {
      if (widget.wraps) {
        return widget.max;
      }
      return from > widget.min ? widget.min : null;
    }
    return raw;
  }

  void _press(double direction) {
    _step(direction);
    if (!widget.autorepeat) {
      return;
    }
    _repeat = Timer(_kAutorepeatDelay, () {
      _repeat = Timer.periodic(_kAutorepeatInterval, (Timer _) => _step(direction));
    });
  }

  void _step(double direction) {
    final double? next = _stepped(direction);
    if (next == null) {
      // Nowhere left to go. Stop repeating rather than spin a timer that can
      // only report the same value again.
      _release();
      return;
    }
    if (widget.continuous) {
      widget.onChanged?.call(next);
      return;
    }
    setState(() => _held = next);
  }

  /// One step, reported straight away.
  ///
  /// This is the accessibility increment, which is a settled change rather
  /// than a moment inside a hold, so [_PaintedStepper.continuous] has nothing
  /// to withhold here.
  void _stepOnce(double direction) {
    if (_stepped(direction) case final double next) {
      widget.onChanged?.call(next);
    }
  }

  void _release() {
    _repeat?.cancel();
    _repeat = null;
    if (_held case final double held) {
      // A non-continuous stepper reports once, with the value the hold
      // settled on.
      setState(() => _held = null);
      widget.onChanged?.call(held);
    }
  }

  Widget _half({required IconData glyph, required double direction}) {
    final bool enabled = widget.onChanged != null && _stepped(direction) != null;
    // UIKit dims the half that cannot move and leaves the other one alone,
    // which is the only feedback a stepper gives about its range.
    final Widget icon = Icon(
      glyph,
      size: _kStepperGlyphSize,
      color: enabled
          ? CupertinoColors.label.resolveFrom(context)
          : CupertinoColors.quaternaryLabel.resolveFrom(context),
    );
    if (widget.measuring || !enabled) {
      // No recogniser at all, so a press on a half that cannot move reaches
      // whatever is behind it. That is what a disabled `UIControl` does: it
      // returns nil from `hitTest` and the touch goes to its superview.
      return Expanded(child: Center(child: icon));
    }
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (TapDownDetails _) => _press(direction),
        onTapUp: (TapUpDetails _) => _release(),
        onTapCancel: _release,
        child: Center(child: icon),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // A Row, so the minus half leads in LTR and trails in RTL, which is how
    // UIKit mirrors a UIStepper. Stretched, because UIKit's divider runs the
    // whole height of the control.
    final Widget halves = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _half(glyph: CupertinoIcons.minus, direction: -1.0),
        SizedBox(
          width: _kStepperDividerWidth,
          child: ColoredBox(color: CupertinoColors.separator.resolveFrom(context)),
        ),
        _half(glyph: CupertinoIcons.plus, direction: 1.0),
      ],
    );

    final Widget box = SizedBox.fromSize(
      size: _kStepperSize,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_kStepperRadius),
          color: CupertinoColors.tertiarySystemFill.resolveFrom(context),
        ),
        child: halves,
      ),
    );

    if (widget.measuring) {
      return box;
    }
    return Semantics(
      container: true,
      enabled: widget.onChanged != null,
      // A stepper displays no number of its own, so the value and the two it
      // can move to are the only thing to announce. All three go together:
      // Semantics asserts that an increase action comes with both a value and
      // the value it increases to.
      value: _value.toString(),
      increasedValue: (_stepped(1.0) ?? _value).toString(),
      decreasedValue: (_stepped(-1.0) ?? _value).toString(),
      onIncrease: _stepped(1.0) == null ? null : () => _stepOnce(1.0),
      onDecrease: _stepped(-1.0) == null ? null : () => _stepOnce(-1.0),
      child: box,
    );
  }
}
