// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart';

import '../colors.dart';
import '../icons.dart';
import 'backends/native_help_button.dart';
import 'cupertino_icon.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';

/// The size a help button occupies, measured off
/// `NSButton.intrinsicContentSize` at `NSBezelStyleHelpButton` on macOS 27.
///
/// A flat 24 by 24 whatever the title is — 0, 1, 8 and 40 characters all
/// report the same box, where a push button goes from 34 points to 475 over
/// the same four. It does move with `controlSize`: 16, 20, 24 and 28 for mini,
/// small, regular and large. Nothing here sets `controlSize`, so this is the
/// regular one.
const double kCupertinoHelpButtonSize = 24.0;

/// How large the question mark is inside that circle, and how far the painted
/// circle's border is from its edge.
///
/// This package's own, chosen against a real button: AppKit publishes neither.
const double _kGlyphSize = 14.0;
const double _kBorderWidth = 0.5;

/// How much a disabled help button is dimmed by, following AppKit's own
/// convention of drawing a disabled cell at half strength. The real button
/// does its own dimming and never sees this.
const double _kDisabledOpacity = 0.5;

/// The Mac's help button: the circled question mark in the corner of a sheet.
///
/// On macOS this is a real `NSButton` at `NSBezelStyleHelpButton`. There is no
/// help-button class in AppKit — it is a bezel style, which is why this needs
/// no SwiftUI host and why it is an ordinary platform view like every other
/// control here.
///
/// ```dart
/// CupertinoHelpButton(onPressed: () => openHelp('export'))
/// ```
///
/// The button carries **no title**. That is the control and not an omission:
/// measured, the bezel reports the same 24 by 24 for a title of 0, 1, 8 and 40
/// characters. [semanticsLabel] is sent as `NSButton.title` anyway, because
/// that is what reaches the accessibility tree — so it is a label rather than
/// a caption, and it is named one.
///
/// A null [onPressed] disables the button, which is what every other control
/// in this package does with a null callback.
///
/// ## Where there is no `NSButton`
///
/// On iOS, on every non-Apple platform and under `flutter test`, this package
/// draws the circle itself: a [kCupertinoHelpButtonSize]-point disc in
/// [CupertinoColors.tertiarySystemFill] with a hairline border and a
/// [CupertinoIcons.question] glyph, which on iOS is the real SF Symbol through
/// [CupertinoIcon]. The box is the same either way, because [NativeMeasuredView]
/// takes it from the painted implementation and lets the system button fill it.
///
/// **The painted colours approximate AppKit's rather than matching them.** A
/// real help button's bezel is a catalog colour whose components Apple does not
/// publish.
///
/// There is no UIKit help button at all, so on iOS this is the painted one
/// always — which makes it the control rather than a fallback.
///
/// See also:
///
///  * [CupertinoNativeControl.helpButton], the backend this renders through.
///  * <https://developer.apple.com/design/human-interface-guidelines/buttons>
class CupertinoHelpButton extends StatelessWidget {
  /// Creates a help button.
  const CupertinoHelpButton({
    super.key,
    this.onPressed,
    this.semanticsLabel = 'Help',
    this.enabled = true,
  });

  /// Called when the button is pressed.
  ///
  /// Null disables the button.
  final VoidCallback? onPressed;

  /// What the button announces itself as.
  ///
  /// Sent to the system button as `NSButton.title`, which this bezel style
  /// never draws, and used as the painted button's semantics label. Defaults
  /// to `'Help'`; pass a translated string in a localised app.
  final String semanticsLabel;

  /// Whether the button can be pressed at all. `NSControl.isEnabled`.
  final bool enabled;

  bool get _live => enabled && onPressed != null;

  @override
  Widget build(BuildContext context) {
    final Widget painted = _PaintedHelpButton(
      semanticsLabel: semanticsLabel,
      onPressed: _live ? onPressed : null,
    );

    // No fallbackReason: three properties, and every one of them lands on a
    // real NSButton. Anything that is not macOS gets the painted circle
    // because shouldRenderNatively already answers false there.
    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.helpButton,
    )) {
      return painted;
    }
    return NativeMeasuredView(
      sizedBy: painted,
      child: NativeCupertinoHelpButton(
        label: semanticsLabel,
        onPressed: onPressed,
        enabled: enabled,
      ),
    );
  }
}

/// The help button, where there is no `NSButton` to be one.
class _PaintedHelpButton extends StatelessWidget {
  const _PaintedHelpButton({required this.semanticsLabel, required this.onPressed});

  final String semanticsLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final Widget circle = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: CupertinoDynamicColor.resolve(CupertinoColors.tertiarySystemFill, context),
        border: Border.all(
          color: CupertinoDynamicColor.resolve(CupertinoColors.separator, context),
          width: _kBorderWidth,
        ),
      ),
      child: Center(
        child: CupertinoIcon(
          CupertinoIcons.question,
          size: _kGlyphSize,
          color: CupertinoDynamicColor.resolve(CupertinoColors.label, context),
        ),
      ),
    );

    return Semantics(
      label: semanticsLabel,
      button: true,
      enabled: onPressed != null,
      // The action as well as the flag, because `excludeSemantics` drops the
      // gesture detector's own node -- which is the point, since a button
      // should be one element and not two.
      onTap: onPressed,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: SizedBox(
          width: kCupertinoHelpButtonSize,
          height: kCupertinoHelpButtonSize,
          child: onPressed == null
              ? Opacity(opacity: _kDisabledOpacity, child: circle)
              : circle,
        ),
      ),
    );
  }
}
