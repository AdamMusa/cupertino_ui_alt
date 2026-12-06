// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import 'tokens.dart';

/// A surface: the one container shape this app uses.
///
/// Hairline border rather than a shadow. A Mac's own grouped surfaces are
/// separated by a one-point separator and a fill step, not by elevation, and a
/// drop shadow here would read as a different operating system.
class ShowcaseCard extends StatelessWidget {
  /// Creates a surface holding [child].
  const ShowcaseCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(ShowcaseSpacing.lg),
    this.color,
    this.radius = ShowcaseRadius.mediumAll,
  });

  /// What the surface holds.
  final Widget child;

  /// The surface's inner padding.
  final EdgeInsetsGeometry padding;

  /// The fill, or null for the standard surface.
  final Color? color;

  /// The corner radius.
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? ShowcaseColors.surface(context),
        borderRadius: radius,
        border: Border.all(color: ShowcaseColors.hairline(context), width: 0.5),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// The well a live control sits in, one fill step behind the card around it.
class ShowcaseWell extends StatelessWidget {
  /// Creates a well holding [child].
  const ShowcaseWell({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(
      horizontal: ShowcaseSpacing.lg,
      vertical: ShowcaseSpacing.lg,
    ),
    this.alignment = Alignment.center,
    this.minHeight = 88.0,
  });

  /// The control being shown.
  final Widget child;

  /// Padding around it.
  final EdgeInsetsGeometry padding;

  /// Where it sits in the well. Centred, except where a demo is a column of
  /// rows and wants to start at the leading edge.
  final AlignmentGeometry alignment;

  /// The smallest a well gets, so a row of cards holding a switch and a date
  /// picker does not look ragged.
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ShowcaseColors.well(context),
        borderRadius: ShowcaseRadius.smallAll,
      ),
      child: Padding(
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight, minWidth: double.infinity),
          child: Align(alignment: alignment, child: child),
        ),
      ),
    );
  }
}

/// A pill naming the system class a component runs on, on one platform.
///
/// Muted when the platform has no such class, which is a fact worth showing
/// rather than hiding: there is no `UIComboBox`, no UIKit token field and no
/// iOS path control, and a showcase that quietly omitted the row would be
/// overstating the package.
class NativeClassBadge extends StatelessWidget {
  /// Creates a badge for [className] on the platform called [platform].
  const NativeClassBadge({super.key, required this.platform, required this.className});

  /// `iOS` or `macOS`.
  final String platform;

  /// The class, or null where the platform has none.
  final String? className;

  @override
  Widget build(BuildContext context) {
    final bool native = className != null;
    final Color tint = native
        ? ShowcaseColors.accent(context)
        : ShowcaseColors.tertiaryLabel(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: native
            ? ShowcaseColors.accentWash(context)
            : ShowcaseColors.muted(context).withValues(alpha: 0.5),
        borderRadius: ShowcaseRadius.smallAll,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ShowcaseSpacing.sm,
          vertical: ShowcaseSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              platform,
              style: ShowcaseText.caption(context).copyWith(
                color: tint,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: ShowcaseSpacing.sm),
            Text(
              className ?? 'composed',
              style: ShowcaseText.mono(context, color: tint, size: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// A heading with a rule under it, used once per section of a page.
class SectionHeading extends StatelessWidget {
  /// Creates a heading reading [title], with [subtitle] under it.
  const SectionHeading({super.key, required this.title, this.subtitle, this.trailing});

  /// The heading.
  final String title;

  /// One line under it, or null.
  final String? subtitle;

  /// Something on the far side, such as a count.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Expanded(child: Text(title, style: ShowcaseText.title(context))),
            ?trailing,
          ],
        ),
        if (subtitle != null) ...<Widget>[
          const SizedBox(height: ShowcaseSpacing.sm),
          Text(subtitle!, style: ShowcaseText.body(context)),
        ],
        const SizedBox(height: ShowcaseSpacing.lg),
        Container(height: 0.5, color: ShowcaseColors.hairline(context)),
      ],
    );
  }
}

/// A number and what it counts, for the hero's row of facts.
class StatTile extends StatelessWidget {
  /// Creates a stat reading [value] over [label].
  const StatTile({super.key, required this.value, required this.label});

  /// The number, already formatted.
  final String value;

  /// What it counts.
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          value,
          style: ShowcaseText.title(context).copyWith(
            fontSize: 24.0,
            color: ShowcaseColors.accent(context),
          ),
        ),
        const SizedBox(height: ShowcaseSpacing.xs),
        Text(label, style: ShowcaseText.caption(context)),
      ],
    );
  }
}

/// A block of Dart, with a button that copies it.
///
/// The button is a real one — `CupertinoButton` on iOS is a `UIButton` and on
/// macOS an `NSButton` — because every affordance in this app that can be the
/// system's is.
class CodeBlock extends StatefulWidget {
  /// Creates a block showing [code].
  const CodeBlock({super.key, required this.code});

  /// The source, already laid out with the line breaks it should keep.
  final String code;

  @override
  State<CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<CodeBlock> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) {
      return;
    }
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) {
      setState(() => _copied = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ShowcaseColors.well(context),
        borderRadius: ShowcaseRadius.smallAll,
        border: Border.all(color: ShowcaseColors.hairline(context), width: 0.5),
      ),
      child: Stack(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ShowcaseSpacing.md,
              ShowcaseSpacing.md,
              // Room for the copy button, so a long line runs under it rather
              // than through it.
              72.0,
              ShowcaseSpacing.md,
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text(widget.code, style: ShowcaseText.mono(context)),
            ),
          ),
          Positioned(
            top: ShowcaseSpacing.xs,
            right: ShowcaseSpacing.xs,
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(
                horizontal: ShowcaseSpacing.sm,
                vertical: ShowcaseSpacing.xs,
              ),
              minimumSize: Size.zero,
              onPressed: _copy,
              child: Text(
                _copied ? 'Copied' : 'Copy',
                style: ShowcaseText.caption(context).copyWith(
                  color: ShowcaseColors.accent(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
