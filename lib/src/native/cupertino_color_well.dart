// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../button.dart';
/// @docImport '../slider.dart';
/// @docImport '../switch.dart';
library;

import 'package:flutter/widgets.dart';

import '../colors.dart';
import 'backends/native_color_well.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';

/// The opacity a disabled control fades to, as [CupertinoSwitch] and
/// [CupertinoSlider] already use it.
const double _kDisabledOpacity = 0.5;

/// The opacity the swatch fades to while held, as [CupertinoButton] uses it.
const double _kPressedOpacity = 0.4;

/// The box a colour well occupies, native or painted.
///
/// A platform view has no intrinsic size and there is no upstream widget to
/// borrow a metric from, so this box is this package's own. `UIColorWell` is a
/// fixed-size circular control that does not stretch, so it sits at its own
/// intrinsic size in the middle of this box; `NSColorWell` takes the size it is
/// given and fills it. Either way the box is the same, which is what keeps the
/// native and painted paths from laying out differently.
const Size _kColorWellSize = Size(28.0, 28.0);

/// A well showing one colour, which opens the system's colour picker.
///
/// On iOS this is a real `UIColorWell` and on macOS a real `NSColorWell`. The
/// well is the whole of this control: the picker it opens is the system's own
/// — `UIColorPickerViewController` on iOS, the shared `NSColorPanel` on macOS —
/// and this package neither draws it nor configures anything in it that the
/// well does not already own. There is no equivalent in
/// `package:cupertino_ui`.
///
/// ```dart
/// CupertinoColorWell(
///   color: _strokeColor,
///   title: 'Stroke Color',
///   onChanged: (Color color) => setState(() => _strokeColor = color),
/// )
/// ```
///
/// [onChanged] is called as the user moves through the picker, not only when
/// they dismiss it, which is what both system pickers report and what makes a
/// live preview possible.
///
/// ## Where there is no system well
///
/// Off iOS and macOS, and wherever [CupertinoNativeBackend] is turned off, this
/// paints a tappable swatch of [color] instead: the right size, the enabled and
/// pressed states, and the colour itself.
///
/// **That swatch cannot open a picker.** Choosing a colour means a colour
/// picker, and a colour picker is a system control — reimplementing
/// `UIColorPickerViewController`'s wheel, grid, sliders and eyedropper in
/// Flutter would be exactly the imitation this package exists to avoid. So the
/// fallback shows the colour and reports nothing: [onChanged] is never called
/// there. An app that must let the user pick a colour on a third platform
/// needs a picker of its own; this widget does not pretend to be one.
///
/// See also:
///
///  * [CupertinoNativeControl.colorWell], which records what this embeds.
class CupertinoColorWell extends StatelessWidget {
  /// Creates a well showing [color].
  const CupertinoColorWell({
    super.key,
    required this.color,
    required this.onChanged,
    this.supportsAlpha,
    this.title,
  });

  /// The colour the well shows.
  ///
  /// Required: a colour well always shows a colour, and the painted fallback
  /// has nothing to paint without one. `UIColorWell.selectedColor` and
  /// `NSColorWell.color` are both set from this.
  final Color color;

  /// Called with the colour the user picked, while they are picking it.
  ///
  /// Null disables the well — the system control stops responding and the
  /// painted fallback dims — which is what a nil action means for any other
  /// control here.
  ///
  /// The well does not keep the colour it reports: like every other control in
  /// this package, the parent decides whether the change sticks and the
  /// rebuild pushes the authoritative [color] back down.
  final ValueChanged<Color>? onChanged;

  /// Whether the picker offers an opacity slider.
  ///
  /// Null leaves it at the system's own setting rather than forcing one, so a
  /// well that says nothing about alpha gets whatever the platform's picker
  /// does by default. Maps to `UIColorWell.supportsAlpha`, and on macOS to
  /// `NSColorWell.supportsAlpha` from 14 and the shared `NSColorPanel`'s own
  /// alpha slider below it.
  final bool? supportsAlpha;

  /// What the picker is picking a colour *for* — "Stroke Color", "Fill Color".
  ///
  /// `UIColorWell.title`. `NSColorWell` has no title of its own, so on macOS
  /// this becomes the shared `NSColorPanel`'s window title while this well is
  /// the one driving it.
  final String? title;

  @override
  Widget build(BuildContext context) {
    _PaintedColorWell painted({required bool measuring}) {
      return _PaintedColorWell(color: color, enabled: onChanged != null, measuring: measuring);
    }

    if (!CupertinoNativeBackend.shouldRenderNatively(context, CupertinoNativeControl.colorWell)) {
      return Semantics(
        button: true,
        enabled: onChanged != null,
        label: title,
        child: painted(measuring: false),
      );
    }
    // The painted swatch is the measure: it lays out, it is never painted, and
    // the system well fills the box it produced. Whether a machine can supply
    // the well therefore never moves anything else on screen.
    return NativeMeasuredView(
      sizedBy: painted(measuring: true),
      child: NativeCupertinoColorWell(
        color: color,
        onChanged: onChanged,
        supportsAlpha: supportsAlpha,
        title: title,
      ),
    );
  }
}

/// The swatch this package paints where there is no system well to embed.
///
/// Also the thing that sizes the platform view, which is why its geometry is
/// fixed rather than derived from anything interactive.
class _PaintedColorWell extends StatefulWidget {
  const _PaintedColorWell({required this.color, required this.enabled, required this.measuring});

  /// The colour to show.
  final Color color;

  /// Whether the well has an `onChanged` to report to.
  final bool enabled;

  /// Whether this tree exists only to be laid out.
  ///
  /// The measuring copy is never painted or hit-tested, so it is built without
  /// the gesture recognizer. The geometry is identical either way: the swatch
  /// is a fixed box.
  final bool measuring;

  @override
  State<_PaintedColorWell> createState() => _PaintedColorWellState();
}

class _PaintedColorWellState extends State<_PaintedColorWell> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (_pressed == pressed) {
      return;
    }
    setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final double opacity = widget.enabled ? (_pressed ? _kPressedOpacity : 1.0) : _kDisabledOpacity;
    final Widget swatch = SizedBox.fromSize(
      size: _kColorWellSize,
      child: Opacity(
        opacity: opacity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color,
            // A ring, because a swatch the same colour as what is behind it is
            // not visibly a control at all — which is why both system wells
            // draw one too.
            border: Border.all(color: CupertinoColors.separator.resolveFrom(context)),
          ),
        ),
      ),
    );
    if (widget.measuring || !widget.enabled) {
      return swatch;
    }
    // The tap has nowhere to go — see the class doc on CupertinoColorWell —
    // but it is still acknowledged, so the swatch reads as the control it is
    // standing in for rather than as decoration.
    return GestureDetector(
      onTapDown: (TapDownDetails _) => _setPressed(true),
      onTapUp: (TapUpDetails _) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: swatch,
    );
  }
}
