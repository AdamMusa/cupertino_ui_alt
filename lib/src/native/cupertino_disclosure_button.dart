// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../switch.dart';
library;

import 'package:flutter/widgets.dart';

import '../colors.dart';
import '../icons.dart';
import 'backends/native_disclosure_button.dart';
import 'cupertino_icon.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';

/// Which of `NSButton`'s two disclosure bezels a [CupertinoDisclosureButton]
/// wears.
///
/// Both draw the same chevron and carry the same state. They differ in whether
/// there is a button around it, and in size.
enum CupertinoDisclosureButtonStyle {
  /// `NSBezelStyleDisclosure`: the bare chevron, and nothing else.
  ///
  /// A flat 13 by 13 at every `controlSize` — measured, and the one bezel in
  /// AppKit that does not scale. This is the chevron beside a section heading.
  plain,

  /// `NSBezelStylePushDisclosure`: the same chevron inside a push button.
  ///
  /// 24 by 24 at the regular control size, on the usual 16/20/24/28 ladder.
  bezeled,
}

/// The box each style occupies, measured off `NSButton.intrinsicContentSize`
/// on macOS 27, with a title of 0, 1, 8 and 40 characters — all four report
/// the same number, because neither bezel draws a title.
const double kCupertinoDisclosureButtonPlainSize = 13.0;

/// The bezeled style's box. See [kCupertinoDisclosureButtonPlainSize].
const double kCupertinoDisclosureButtonBezeledSize = 24.0;

/// How large the painted chevron is inside each box, and how round the painted
/// bezel is.
///
/// This package's own, chosen against a real button: AppKit publishes neither.
const double _kPlainGlyphSize = 11.0;
const double _kBezeledGlyphSize = 12.0;
const double _kBezelRadius = 5.0;
const double _kBorderWidth = 0.5;

/// How much a disabled button is dimmed by, following AppKit's own convention
/// of drawing a disabled cell at half strength. The real button does its own
/// dimming and never sees this.
const double _kDisabledOpacity = 0.5;

/// The Mac's disclosure control: the chevron that opens a section.
///
/// On macOS this is a real `NSButton` at `NSBezelStyleDisclosure` or
/// `NSBezelStylePushDisclosure`. As with [CupertinoHelpButton], there is no
/// disclosure class in AppKit — it is a bezel style — which is why this is an
/// ordinary platform view and needs no SwiftUI host.
///
/// ```dart
/// CupertinoDisclosureButton(
///   expanded: _showAdvanced,
///   onChanged: (bool open) => setState(() => _showAdvanced = open),
/// )
/// ```
///
/// The button holds no state: it shows [expanded] and reports the state the
/// user moved it to, for the parent to accept and pass back down. That is how
/// [CupertinoSwitch] works, and it is what lets a parent refuse the change.
///
/// **On macOS the chevron turns before Dart hears about it.** The `NSButton`
/// is a `pushOnPushOff`, so AppKit flips the state on the click itself rather
/// than waiting a frame for Flutter — and a parent that refuses the change
/// pushes the old value back, which the Swift side writes without sending an
/// action, so it cannot loop.
///
/// Like the help button, this carries no title: measured, both bezels report
/// the same size for a title of 0, 1, 8 and 40 characters. [semanticsLabel]
/// goes to the accessibility tree, nowhere else — through
/// `setAccessibilityLabel` and not `NSButton.title`, because the size
/// ignoring the title does not mean the bezel refuses to draw it, and this
/// one draws it (#118).
///
/// ## Where there is no `NSButton`
///
/// On iOS, on every non-Apple platform and under `flutter test`, this package
/// draws the chevron itself, in the direction the real control draws it — and
/// the two styles do not agree, which is the thing to know about them.
/// Measured on macOS 27, pixel by pixel from a button in a real window:
///
/// | style | collapsed | expanded |
/// |---|---|---|
/// | [CupertinoDisclosureButtonStyle.plain] | right | down |
/// | [CupertinoDisclosureButtonStyle.bezeled] | down | up |
///
/// The plain one is the outline triangle's successor — a **chevron and not the
/// old triangle** on this release — and turns the way a sidebar's does. The
/// bezeled one is the "show more / show less" button, which points down at
/// what it would reveal and up at what it would fold away. So the two are not
/// the same control at two sizes, and the painted versions follow each.
///
/// The painted chevrons are [CupertinoIcons.chevron_right],
/// [CupertinoIcons.chevron_down] and [CupertinoIcons.chevron_up], which on iOS
/// are the real SF Symbols through [CupertinoIcon].
///
/// UIKit has no disclosure control, so on iOS this is the painted one always —
/// which makes it the control rather than a fallback.
///
/// See also:
///
///  * [CupertinoNativeControl.disclosureButton], the backend this renders
///    through.
///  * <https://developer.apple.com/design/human-interface-guidelines/disclosure-controls>
class CupertinoDisclosureButton extends StatelessWidget {
  /// Creates a disclosure control.
  const CupertinoDisclosureButton({
    super.key,
    required this.expanded,
    this.onChanged,
    this.style = CupertinoDisclosureButtonStyle.plain,
    this.semanticsLabel = 'Show more',
    this.enabled = true,
  });

  /// Whether the section this opens is open. `NSButton.state`.
  final bool expanded;

  /// Called with the state the chevron moved to.
  ///
  /// Null disables the button.
  final ValueChanged<bool>? onChanged;

  /// Which bezel to wear.
  ///
  /// [CupertinoDisclosureButtonStyle.plain] by default: the bare chevron is
  /// what a Mac puts beside a section heading, and the bezeled one is the
  /// exception.
  final CupertinoDisclosureButtonStyle style;

  /// What the button announces itself as.
  ///
  /// Set on the system button with `setAccessibilityLabel`, which draws
  /// nothing. Not `NSButton.title`: `NSBezelStyleDisclosure` draws its title
  /// in place of the chevron, so a label sent that way shows up on screen as
  /// its own first letter (#118).
  ///
  /// Defaults to `'Show more'`; pass a translated string in a localised app.
  final String semanticsLabel;

  /// Whether the button can be pressed at all. `NSControl.isEnabled`.
  final bool enabled;

  /// The box this control occupies, which is the style's and not the caller's.
  double get _size => switch (style) {
    CupertinoDisclosureButtonStyle.plain => kCupertinoDisclosureButtonPlainSize,
    CupertinoDisclosureButtonStyle.bezeled => kCupertinoDisclosureButtonBezeledSize,
  };

  bool get _live => enabled && onChanged != null;

  @override
  Widget build(BuildContext context) {
    final Widget painted = _PaintedDisclosureButton(
      expanded: expanded,
      style: style,
      size: _size,
      semanticsLabel: semanticsLabel,
      onPressed: _live ? () => onChanged!(!expanded) : null,
    );

    // No fallbackReason: every property lands on a real NSButton, and anything
    // that is not macOS gets the painted chevron because shouldRenderNatively
    // already answers false there.
    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.disclosureButton,
    )) {
      return painted;
    }
    return NativeMeasuredView(
      sizedBy: painted,
      child: NativeCupertinoDisclosureButton(
        label: semanticsLabel,
        style: style,
        expanded: expanded,
        onChanged: onChanged,
        enabled: enabled,
      ),
    );
  }
}

/// The chevron, where there is no `NSButton` to draw it.
class _PaintedDisclosureButton extends StatelessWidget {
  const _PaintedDisclosureButton({
    required this.expanded,
    required this.style,
    required this.size,
    required this.semanticsLabel,
    required this.onPressed,
  });

  final bool expanded;
  final CupertinoDisclosureButtonStyle style;
  final double size;
  final String semanticsLabel;
  final VoidCallback? onPressed;

  /// Which way the chevron points, which is not the same question for the two
  /// styles. See the table in [CupertinoDisclosureButton]'s doc.
  IconData get _chevron {
    return switch (style) {
      CupertinoDisclosureButtonStyle.plain =>
        expanded ? CupertinoIcons.chevron_down : CupertinoIcons.chevron_right,
      CupertinoDisclosureButtonStyle.bezeled =>
        expanded ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down,
    };
  }

  @override
  Widget build(BuildContext context) {
    final bool bezeled = style == CupertinoDisclosureButtonStyle.bezeled;
    Widget chevron = Center(
      child: CupertinoIcon(
        // The direction is the control's whole meaning, so it is the measured
        // one and not a guess -- and the two styles really do differ. See the
        // table in CupertinoDisclosureButton's doc.
        _chevron,
        size: bezeled ? _kBezeledGlyphSize : _kPlainGlyphSize,
        color: CupertinoDynamicColor.resolve(CupertinoColors.secondaryLabel, context),
      ),
    );
    if (bezeled) {
      chevron = DecoratedBox(
        decoration: BoxDecoration(
          color: CupertinoDynamicColor.resolve(CupertinoColors.tertiarySystemFill, context),
          borderRadius: BorderRadius.circular(_kBezelRadius),
          border: Border.all(
            color: CupertinoDynamicColor.resolve(CupertinoColors.separator, context),
            width: _kBorderWidth,
          ),
        ),
        child: chevron,
      );
    }

    return Semantics(
      label: semanticsLabel,
      button: true,
      expanded: expanded,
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
          width: size,
          height: size,
          child: onPressed == null
              ? Opacity(opacity: _kDisabledOpacity, child: chevron)
              : chevron,
        ),
      ),
    );
  }
}
