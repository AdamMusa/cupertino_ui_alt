// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'backends/native_material.dart';
library;

import 'package:flutter/widgets.dart';

import 'backends/native_page_control.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';

/// The diameter of one dot.
///
/// This and the three metrics below were measured off a live `UIPageControl`,
/// by rendering one and reading the pixels back: an 8-point circle every 18
/// points, in a box 26 points tall (25.67, a pixel short of it at 3x) whose
/// first dot starts 14.5 points in. They are here because the painted dots are
/// this widget's measure — see [CupertinoPageControl.build] — and nowhere else
/// in the package has them.
const double _kDotDiameter = 8.0;

/// The gap between two dots. 18 points of pitch, less the dot itself.
const double _kDotSpacing = 10.0;

/// The height of the whole control, dots centred in it.
const double _kControlHeight = 26.0;

/// How far the first and last dot sit from the control's own edge.
///
/// `UIPageControl` reserves this much: `sizeForNumberOfPages:` answers 73
/// points for three dots, which is 44 points of dots and 29 of margin.
const double _kEndPadding = 14.5;

/// The colour `UIPageControl` draws a dot in when no tint was set.
///
/// White at 45%, and the same in light and dark: these dots are made to sit
/// over imagery, which is also why [CupertinoPageControlBackgroundStyle] has a
/// background to put behind them. An app that shows them over its own
/// background sets [CupertinoPageControl.dotColor] — UIKit's defaults are kept
/// here rather than improved on, so the two paths look alike.
const Color _kDefaultDotColor = Color(0x73FFFFFF);

/// The same, for the current page's dot. White at full opacity.
const Color _kDefaultCurrentDotColor = Color(0xFFFFFFFF);

/// How a [CupertinoPageControl] draws the background behind its dots.
///
/// `UIPageControl.BackgroundStyle`.
enum CupertinoPageControlBackgroundStyle {
  /// The background follows the interaction: absent until the user touches the
  /// control, then there for as long as they are scrubbing. `UIPageControl`'s
  /// own default.
  automatic,

  /// The background is always drawn.
  prominent,

  /// The background is never drawn.
  minimal,
}

/// The row of dots that says which page of a [PageView] is showing.
///
/// On iOS this is a real `UIPageControl`, so the dot that grows under a
/// touch, the scrub that runs through the pages while a finger drags across
/// them, and the background that fades in behind the dots while it happens are
/// all UIKit's, as is the accessibility rotor. There is no
/// `CupertinoPageControl` in `package:cupertino_ui` — iOS has the control and
/// upstream has no widget for it — so this is the only place in this package
/// where the public API is this package's own design rather than upstream's.
///
/// ```dart
/// CupertinoPageControl(
///   count: 4,
///   page: _page,
///   onPageChanged: (int page) => _controller.animateToPage(
///     page,
///     duration: const Duration(milliseconds: 300),
///     curve: Curves.easeInOut,
///   ),
/// )
/// ```
///
/// The widget is controlled, the way [PageView] and every other Cupertino
/// control in this package are: the native control reports the page the user
/// asked for through [onPageChanged], and [page] is what is actually shown.
///
/// ## The default dots are white
///
/// [dotColor] and [currentDotColor] default to UIKit's own, which are white
/// at 45% and opaque white, in both light and dark appearance. A page control
/// is meant to sit *over* content — a photo, a card, a coloured panel — so on
/// a plain white background the system control is very nearly invisible, and
/// so are the dots this package paints in its place. That is faithful rather
/// than broken, and it is called out here because the first time it happens it
/// reads as a control that failed to render. Pass the two colours to put the
/// dots on a light surface.
///
/// ## On macOS
///
/// AppKit has no page control, and that is not work left undone: a Mac does
/// not page through content with dots, so there is nothing to embed. There the
/// dots are painted by this package, at the metrics above, and they work —
/// tapping either side of the current dot moves one page, and dragging across
/// them scrubs when [allowsContinuousInteraction] is set. `flutter test` gets
/// the same painted dots, for the same reason every other control in this
/// package falls back there.
///
/// The one thing the painted dots do not have is [backgroundStyle]'s
/// background. That background is a `UIVisualEffectView` — a system blur — and
/// this package does not imitate those; where one is wanted deliberately,
/// [CupertinoNativeMaterial] is the real thing. So [backgroundStyle] reaches
/// `UIPageControl` and is otherwise inert, which is stated here rather than
/// left to be discovered.
///
/// See also:
///
///  * [CupertinoNativeControl.pageControl], which records that this is
///    iOS-only.
///  * [PageView], whose page this normally reports.
class CupertinoPageControl extends StatelessWidget {
  /// Creates a page control for [count] pages, showing [page].
  const CupertinoPageControl({
    super.key,
    required this.count,
    required this.page,
    this.onPageChanged,
    this.dotColor,
    this.currentDotColor,
    this.hidesForSinglePage = false,
    this.backgroundStyle = CupertinoPageControlBackgroundStyle.automatic,
    this.allowsContinuousInteraction = true,
  }) : assert(count >= 0, 'A page control cannot have a negative number of pages.');

  /// How many pages there are. `UIPageControl.numberOfPages`.
  final int count;

  /// Which page is showing. `UIPageControl.currentPage`.
  ///
  /// Pinned to `0..count - 1`, as UIKit pins its own.
  final int page;

  /// Called with the page the user asked for.
  ///
  /// Null makes the control non-interactive: `UIPageControl.isEnabled` goes
  /// false, the platform view stops taking hit tests at all so a swipe meant
  /// for the [PageView] underneath still reaches it, and the painted dots drop
  /// their gestures. The dots look the same either way, which is what UIKit
  /// does with a disabled page control.
  final ValueChanged<int>? onPageChanged;

  /// The colour of the dots that are not the current page.
  ///
  /// `UIPageControl.pageIndicatorTintColor`. Null is UIKit's own default,
  /// white at 45%.
  final Color? dotColor;

  /// The colour of the current page's dot.
  ///
  /// `UIPageControl.currentPageIndicatorTintColor`. Null is UIKit's own
  /// default, opaque white.
  final Color? currentDotColor;

  /// Whether a control with one page draws nothing.
  ///
  /// `UIPageControl.hidesForSinglePage`, whose default is false, so this one's
  /// is too. The control keeps its box either way — UIKit hides the
  /// indicators, not the view — so turning this on does not move the content
  /// around it.
  final bool hidesForSinglePage;

  /// Whether the background is drawn behind the dots, and when.
  ///
  /// `UIPageControl.backgroundStyle`, whose default is
  /// `UIPageControlBackgroundStyleAutomatic` on iOS, so this one's is too.
  /// Has no effect on the painted dots; see the class documentation.
  final CupertinoPageControlBackgroundStyle backgroundStyle;

  /// Whether a drag across the dots scrubs through the pages.
  ///
  /// `UIPageControl.allowsContinuousInteraction`, whose default is true on
  /// every platform that supports it, so this one's is too. With it off, a
  /// touch moves one page at a time.
  final bool allowsContinuousInteraction;

  @override
  Widget build(BuildContext context) {
    _PaintedPageDots dots({required ValueChanged<int>? onPageChanged}) {
      return _PaintedPageDots(
        count: count,
        page: page,
        onPageChanged: onPageChanged,
        dotColor: dotColor ?? _kDefaultDotColor,
        currentDotColor: currentDotColor ?? _kDefaultCurrentDotColor,
        hidesForSinglePage: hidesForSinglePage,
        allowsContinuousInteraction: allowsContinuousInteraction,
      );
    }

    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.pageControl,
    )) {
      return dots(onPageChanged: onPageChanged);
    }
    // `UIPageControl` does have an intrinsic size, and it is the one thing
    // here that cannot be borrowed: it depends on the page count, and the
    // arithmetic has moved between releases — `sizeForNumberOfPages:` answers
    // 73 points for three dots on iOS 18 and iOS 26, and something wider on
    // iOS 17. Spelling that out in Dart would be re-implementing a system
    // metric that is free to change again, and the box would then disagree
    // with the control on whichever release got it wrong.
    //
    // So the painted dots are the measure, as they are for every widget
    // upstream does not have, and the control fills the box they produced
    // rather than being centred at its own size inside it: `UIPageControl`
    // centres its dots in whatever frame it is given, so the dots land where
    // the painted ones would have, and nothing can overhang the box on a
    // release whose intrinsic width is larger. The measuring copy is the
    // non-interactive form — the geometry is the same, and it is never
    // painted or hit-tested.
    return NativeMeasuredView(
      sizedBy: dots(onPageChanged: null),
      child: NativeCupertinoPageControl(
        count: count,
        page: page,
        onPageChanged: onPageChanged,
        dotColor: dotColor,
        currentDotColor: currentDotColor,
        hidesForSinglePage: hidesForSinglePage,
        backgroundStyle: backgroundStyle,
        allowsContinuousInteraction: allowsContinuousInteraction,
      ),
    );
  }
}

/// The dots, drawn by this package where there is no `UIPageControl` to lend
/// them.
class _PaintedPageDots extends StatelessWidget {
  const _PaintedPageDots({
    required this.count,
    required this.page,
    required this.onPageChanged,
    required this.dotColor,
    required this.currentDotColor,
    required this.hidesForSinglePage,
    required this.allowsContinuousInteraction,
  });

  final int count;
  final int page;
  final ValueChanged<int>? onPageChanged;
  final Color dotColor;
  final Color currentDotColor;
  final bool hidesForSinglePage;
  final bool allowsContinuousInteraction;

  /// The page [local] falls on, or null if the geometry is not known yet.
  ///
  /// The dots are centred in the box, so the first one starts wherever the
  /// slack leaves it rather than at [_kEndPadding]; that is also how
  /// `UIPageControl` lays itself out in a frame wider than it needs.
  int? _pageAt(BuildContext context, Offset local) {
    final Size? size = context.size;
    if (size == null) {
      return null;
    }
    final double contentWidth = count * _kDotDiameter + (count - 1) * _kDotSpacing;
    final double left = (size.width - contentWidth) / 2.0;
    final double pitch = _kDotDiameter + _kDotSpacing;
    final int index = ((local.dx - left) / pitch).floor().clamp(0, count - 1);
    if (Directionality.of(context) == TextDirection.rtl) {
      return count - 1 - index;
    }
    return index;
  }

  void _report(int target) {
    final int clamped = target.clamp(0, count - 1);
    if (clamped != page) {
      onPageChanged!(clamped);
    }
  }

  /// A tap moves one page towards the side of the current dot it landed on,
  /// which is what `UIPageControl` does with one: the dots are an indicator
  /// with two large hit regions, not a row of buttons that jump.
  void _handleTapUp(BuildContext context, TapUpDetails details) {
    final int? tapped = _pageAt(context, details.localPosition);
    if (tapped == null || tapped == page) {
      return;
    }
    _report(tapped > page ? page + 1 : page - 1);
  }

  void _handleDrag(BuildContext context, Offset local) {
    final int? dragged = _pageAt(context, local);
    if (dragged != null) {
      _report(dragged);
    }
  }

  @override
  Widget build(BuildContext context) {
    final int current = page.clamp(0, count == 0 ? 0 : count - 1);
    // `hidesForSinglePage` hides the indicators and keeps the view, so the
    // dots go and the box they produced stays: whatever is laid out around a
    // page control does not move when its page count drops to one.
    final bool drawsDots = !(hidesForSinglePage && count == 1);
    Widget dots = Row(
      mainAxisSize: MainAxisSize.min,
      // Centred rather than packed to the start, so a control given more room
      // than it needs puts its dots where `UIPageControl` puts them.
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int index = 0; index < count; index += 1) ...<Widget>[
          if (index > 0) const SizedBox(width: _kDotSpacing),
          SizedBox.square(
            dimension: _kDotDiameter,
            child: drawsDots
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: index == current ? currentDotColor : dotColor,
                    ),
                  )
                : null,
          ),
        ],
      ],
    );
    dots = SizedBox(
      height: _kControlHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _kEndPadding),
        child: dots,
      ),
    );
    // No semantics node of this widget's own. `UIPageControl` publishes a
    // localised "page 2 of 4" on the native path, and there is no page-control
    // string in CupertinoLocalizations to say the same thing here —
    // `tabSemanticsLabel` is the wrong noun, and an English sentence written
    // into this file would be a string this package cannot translate. The
    // dots stay what they are: an indicator beside a scrollable that
    // publishes its own position.
    if (onPageChanged == null || count < 2) {
      return dots;
    }
    // The Builder is what gives the handlers a context whose render object is
    // the detector's own box, so a touch's local position can be read against
    // the box the dots were laid out in.
    return Builder(
      builder: (BuildContext context) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (TapUpDetails details) => _handleTapUp(context, details),
          onHorizontalDragUpdate: allowsContinuousInteraction
              ? (DragUpdateDetails details) => _handleDrag(context, details.localPosition)
              : null,
          child: dots,
        );
      },
    );
  }
}
