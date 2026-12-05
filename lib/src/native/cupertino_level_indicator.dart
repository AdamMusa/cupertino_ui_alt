// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../slider.dart';
library;

import 'package:flutter/foundation.dart';
// For OverflowBoxFit, which widgets.dart does not re-export. See _stars.
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/widgets.dart';

import '../colors.dart';
import '../icons.dart';
import 'backends/native_level_indicator.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';

/// Which of AppKit's four indicators a [CupertinoLevelIndicator] draws.
///
/// `NSLevelIndicatorStyle`, declared in `NSLevelIndicatorCell.h`. The four
/// cases are genuinely four different controls — they share a class, a range
/// and a value, and nothing else — which is why
/// [CupertinoLevelIndicator.style] is required rather than defaulted.
enum CupertinoLevelIndicatorStyle {
  /// A plain proportional bar in a label colour, square-cornered and the full
  /// height of the control. This is the relevance meter a Mac draws beside a
  /// search result.
  ///
  /// Ignores [CupertinoLevelIndicator.warningValue] and
  /// [CupertinoLevelIndicator.criticalValue].
  relevancy,

  /// One continuous bar that fills with the value and recolours as it passes
  /// [CupertinoLevelIndicator.warningValue] and then
  /// [CupertinoLevelIndicator.criticalValue].
  continuousCapacity,

  /// The capacity bar cut into one block per whole step of the range — the
  /// shape a battery or a disk gauge uses. Recolours exactly as
  /// [continuousCapacity] does.
  discreteCapacity,

  /// The Mac's own row of stars, one per whole step of the range.
  ///
  /// Ignores [CupertinoLevelIndicator.warningValue] and
  /// [CupertinoLevelIndicator.criticalValue].
  rating,
}

/// Which side of a [CupertinoLevelIndicator] its tick marks sit on.
///
/// `NSTickMarkPosition`, declared in `NSSliderCell.h`. That header gives four
/// names for two values — `Leading` is `Above` and `Trailing` is `Below` — so
/// there are two cases here, under the names that say where the marks are
/// drawn on a horizontal control.
enum CupertinoLevelIndicatorTickMarkPosition {
  /// Below the indicator. `NSTickMarkPosition.below`, which is the position an
  /// `NSLevelIndicator` starts at.
  below,

  /// Above the indicator. `NSTickMarkPosition.above`.
  above,
}

/// The height each style occupies, and the width a rating star takes.
///
/// Measured off `NSLevelIndicator.intrinsicContentSize` on macOS 26, because
/// `NSLevelIndicator.h` publishes no metrics at all: 12 points for relevancy
/// and rating, 16 for both capacity styles, and 12 points of width per step of
/// the range for rating — a 0-to-5 rating indicator asks for exactly 60
/// points. None of the four moves with `controlSize`.
///
/// The capacity styles and relevancy report `NSView.noIntrinsicMetric` for
/// width, so they take whatever width they are offered; this widget does the
/// same.
const double _kRelevancyHeight = 12.0;
const double _kCapacityHeight = 16.0;
const double _kRatingHeight = 12.0;
const double _kRatingStepWidth = 12.0;

/// How much height tick marks add.
///
/// Measured the same way: a non-zero `numberOfTickMarks` raises every style's
/// intrinsic height by exactly 7 points, whatever the count and whatever
/// `numberOfMajorTickMarks` says.
const double _kTickMarkStripHeight = 7.0;

/// The capacity bar inside the 16-point box, and its rounding.
///
/// A continuous capacity indicator in a 16-point frame draws 14 points of bar,
/// measured off its own rendering. The radius is this package's
/// approximation — AppKit does not publish it.
const double _kCapacityBarHeight = 14.0;
const double _kCapacityBarRadius = 3.0;

/// The gap AppKit leaves between two blocks of a discrete capacity bar, about
/// two points at the 12-point pitch its own rendering uses.
const double _kDiscreteGap = 2.0;

/// A tick mark's width, and the two lengths inside the 7-point strip.
///
/// AppKit draws a major tick longer than a minor one and publishes neither
/// length, so these are this package's own, chosen to fit the measured strip.
const double _kTickMarkWidth = 1.0;
const double _kMinorTickMarkLength = 3.0;
const double _kMajorTickMarkLength = 5.0;

/// The most blocks or stars the composed fallback will build.
///
/// Not a property of the control: `NSLevelIndicator` really does draw one
/// block per step, so a 0-to-100 discrete indicator really is a hundred
/// blocks, and the fallback matches it. The cap only stops a nonsensical range
/// turning into a nonsensical number of widgets; the native path never sees
/// it.
const int _kMaxSteps = 100;

/// How much a disabled indicator is dimmed by, following AppKit's own
/// convention of drawing a disabled cell at half strength. The real control
/// does its own dimming and never sees this.
const double _kDisabledOpacity = 0.5;

/// A macOS level indicator: a rating, a capacity gauge or a relevance meter.
///
/// On macOS this is a real `NSLevelIndicator`. [style] picks which of its four
/// indicators you get, and they are four different controls: a row of stars, a
/// bar that fills, that bar cut into blocks, and the thin proportional meter a
/// search result carries.
///
/// The capacity styles colour themselves. Past [warningValue] the whole fill
/// turns yellow, and past [criticalValue] it turns red — `fillColor`,
/// `warningFillColor` and `criticalFillColor` default to `systemGreenColor`,
/// `systemYellowColor` and `systemRedColor`, and this widget leaves all three
/// alone. Those are the system's colours for a threshold crossing, not a
/// palette a caller should be choosing or a package should be guessing at.
///
/// There is no level indicator anywhere in `package:cupertino_ui`, and no
/// UIKit class to render one, so this widget's API is this package's own. It
/// is shaped like [CupertinoSlider]: the indicator holds no state, and
/// [onChanged] reports the value the control moved to for the parent to accept
/// and pass back down.
///
/// ```dart
/// CupertinoLevelIndicator(
///   style: CupertinoLevelIndicatorStyle.continuousCapacity,
///   value: _diskUsed,
///   warningValue: 70,
///   criticalValue: 90,
/// )
/// ```
///
/// An indicator shows rather than asks: with [onChanged] null it reports
/// nothing and the user cannot move it, which is `NSLevelIndicator.isEditable`
/// at its own default of false.
///
/// ## Where there is no `NSLevelIndicator`
///
/// On iOS, on every non-Apple platform and under `flutter test`, this package
/// composes the indicator out of its own widgets: a continuous bar, a bar cut
/// into blocks, a relevance meter and a row of [CupertinoIcons.star_fill]
/// glyphs, each with the tick marks [tickMarkCount] asks for, and each
/// recolouring at the thresholds where a capacity indicator does.
///
/// **The fallback's colours approximate AppKit's rather than matching them.**
/// It draws with [CupertinoColors.systemGreen], [CupertinoColors.systemYellow]
/// and [CupertinoColors.systemRed], which are UIKit's values for those names;
/// the AppKit colours an `NSLevelIndicator` actually fills with are catalog
/// colours whose components Apple does not publish, so the two agree on the
/// hue and not on the exact value. Relevancy and rating fill with
/// [CupertinoColors.secondaryLabel], which is the colour those two styles
/// report as their `fillColor` default.
///
/// The box is the same either way, because [NativeMeasuredView] takes it from
/// the composed implementation and lets the system control fill it. See
/// [_kRelevancyHeight] for where those metrics come from.
///
/// See also:
///
///  * [CupertinoNativeControl.levelIndicator], the backend this widget renders
///    through.
///  * <https://developer.apple.com/design/human-interface-guidelines/rating-indicators/>
class CupertinoLevelIndicator extends StatelessWidget {
  /// Creates a macOS level indicator.
  ///
  /// [style] is required: the four `NSLevelIndicatorStyle` cases are four
  /// different controls, and a default would be picking one of them for the
  /// caller. (`NSLevelIndicator`'s own is
  /// [CupertinoLevelIndicatorStyle.discreteCapacity], which only makes sense
  /// alongside the small range it also starts with.)
  const CupertinoLevelIndicator({
    super.key,
    required this.style,
    required this.value,
    this.min = 0.0,
    this.max = 5.0,
    this.warningValue,
    this.criticalValue,
    this.tickMarkCount = 0,
    this.majorTickMarkCount = 0,
    this.tickMarkPosition = CupertinoLevelIndicatorTickMarkPosition.below,
    this.onChanged,
    this.enabled = true,
  }) : assert(min < max, 'NSLevelIndicator needs minValue < maxValue.'),
       assert(tickMarkCount >= 0, 'numberOfTickMarks cannot be negative.'),
       assert(majorTickMarkCount >= 0, 'numberOfMajorTickMarks cannot be negative.'),
       assert(
         majorTickMarkCount <= tickMarkCount,
         'A major tick mark is one of the tick marks, so there cannot be more '
         'of them than there are tick marks.',
       );

  /// Which of the four indicators to draw.
  ///
  /// `NSLevelIndicator.levelIndicatorStyle`.
  final CupertinoLevelIndicatorStyle style;

  /// The level shown. `NSLevelIndicator.doubleValue`.
  ///
  /// Clamped to [min] and [max] by the system control, and by the composed
  /// implementation, rather than asserted: a gauge handed a reading past the
  /// end of its scale should read full, not throw.
  final double value;

  /// The bottom of the scale. `NSLevelIndicator.minValue`, which defaults to
  /// 0.
  final double min;

  /// The top of the scale. `NSLevelIndicator.maxValue`, which defaults to 5.
  ///
  /// Five rather than a rounder number because that is what the system class
  /// starts with, and because for
  /// [CupertinoLevelIndicatorStyle.discreteCapacity] and
  /// [CupertinoLevelIndicatorStyle.rating] this is also the count — one block
  /// or one star per whole step from [min]. A percentage gauge says
  /// `max: 100`; a rating out of five needs nothing.
  final double max;

  /// Where the fill turns yellow. `NSLevelIndicator.warningValue`.
  ///
  /// Only the two capacity styles read this;
  /// [CupertinoLevelIndicatorStyle.relevancy] and
  /// [CupertinoLevelIndicatorStyle.rating] ignore it, and report the same
  /// `fillColor` for all three states. Null leaves `warningValue` at
  /// AppKit's own 0, which is no threshold at all.
  final double? warningValue;

  /// Where the fill turns red. `NSLevelIndicator.criticalValue`.
  ///
  /// Read by the same two styles as [warningValue], under the same terms.
  final double? criticalValue;

  /// How many tick marks to draw along the indicator.
  ///
  /// `NSLevelIndicator.numberOfTickMarks`, 0 by default. Non-zero tick marks
  /// raise the control's height by 7 points.
  final int tickMarkCount;

  /// How many of those tick marks are drawn long.
  ///
  /// `NSLevelIndicator.numberOfMajorTickMarks`, 0 by default. The system
  /// spreads them evenly through [tickMarkCount] and does not say how; the
  /// composed implementation marks every `(tickMarkCount - 1) /
  /// (majorTickMarkCount - 1)`-th tick, so 2 of 5 are the first and the last.
  final int majorTickMarkCount;

  /// Which side the tick marks sit on. `NSLevelIndicator.tickMarkPosition`.
  final CupertinoLevelIndicatorTickMarkPosition tickMarkPosition;

  /// Called with the value the user dragged the indicator to.
  ///
  /// Null — the default — makes the indicator read-only:
  /// `NSLevelIndicator.isEditable` stays at its own default of false, the
  /// control reports nothing, and the composed implementation takes no
  /// gestures. An indicator shows rather than asks, so this is the ordinary
  /// case and an editable one is the exception.
  final ValueChanged<double>? onChanged;

  /// Whether the control can be used at all. `NSControl.isEnabled`.
  ///
  /// Separate from [onChanged], because the two say different things here: a
  /// read-only indicator is still a live, fully drawn gauge, while a disabled
  /// one is dimmed. An indicator that neither reports nor responds is the
  /// default, not a disabled control.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    _ComposedLevelIndicator composed({required bool measuring}) {
      return _ComposedLevelIndicator(
        style: style,
        value: value,
        min: min,
        max: max,
        warningValue: warningValue,
        criticalValue: criticalValue,
        tickMarkCount: tickMarkCount,
        majorTickMarkCount: majorTickMarkCount,
        tickMarkPosition: tickMarkPosition,
        onChanged: onChanged,
        enabled: enabled,
        measuring: measuring,
      );
    }

    // No fallbackReason: every field of LevelIndicatorProperties lands on a
    // real NSLevelIndicator property, so there is no configuration a Mac has
    // to decline. Anything that is not macOS gets the composed version
    // because shouldRenderNatively already answers false there.
    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.levelIndicator,
    )) {
      return composed(measuring: false);
    }
    // The composed indicator is also the measure: it lays out, it is never
    // painted, and the system control fills the box it produced.
    return NativeMeasuredView(
      sizedBy: composed(measuring: true),
      child: NativeCupertinoLevelIndicator(
        style: style,
        value: value,
        min: min,
        max: max,
        warningValue: warningValue,
        criticalValue: criticalValue,
        tickMarkCount: tickMarkCount,
        majorTickMarkCount: majorTickMarkCount,
        tickMarkPosition: tickMarkPosition,
        onChanged: onChanged,
        enabled: enabled,
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(EnumProperty<CupertinoLevelIndicatorStyle>('style', style));
    properties.add(DoubleProperty('value', value));
    properties.add(DoubleProperty('min', min));
    properties.add(DoubleProperty('max', max));
    properties.add(DoubleProperty('warningValue', warningValue, defaultValue: null));
    properties.add(DoubleProperty('criticalValue', criticalValue, defaultValue: null));
    properties.add(IntProperty('tickMarkCount', tickMarkCount, defaultValue: 0));
    properties.add(
      FlagProperty('editable', value: onChanged != null, ifTrue: 'editable'),
    );
  }
}

/// The four indicators, composed by this package where there is no
/// `NSLevelIndicator`.
///
/// This is the whole control and not a sketch of one: it draws all four
/// styles, recolours the two capacity styles at their thresholds, draws the
/// tick marks on the side they were asked for, and moves under a drag when the
/// indicator is editable. It runs under `flutter test` and on every non-Apple
/// platform, so it has to work.
class _ComposedLevelIndicator extends StatelessWidget {
  const _ComposedLevelIndicator({
    required this.style,
    required this.value,
    required this.min,
    required this.max,
    required this.warningValue,
    required this.criticalValue,
    required this.tickMarkCount,
    required this.majorTickMarkCount,
    required this.tickMarkPosition,
    required this.onChanged,
    required this.enabled,
    required this.measuring,
  });

  final CupertinoLevelIndicatorStyle style;
  final double value;
  final double min;
  final double max;
  final double? warningValue;
  final double? criticalValue;
  final int tickMarkCount;
  final int majorTickMarkCount;
  final CupertinoLevelIndicatorTickMarkPosition tickMarkPosition;
  final ValueChanged<double>? onChanged;
  final bool enabled;

  /// Whether this tree exists only to be laid out.
  ///
  /// The measuring copy is never painted or hit-tested, so it is built without
  /// the gesture recogniser and the semantics. The geometry is identical
  /// either way: none of the metrics depends on them.
  final bool measuring;

  /// Whether a drag can move this indicator.
  bool get _editable => enabled && onChanged != null;

  /// How far along the scale [value] sits, from 0 to 1.
  double get _fraction => ((value - min) / (max - min)).clamp(0.0, 1.0);

  /// How many whole steps of the range there are — one block, or one star.
  ///
  /// At least one, so a fractional range still draws something. See
  /// [_kMaxSteps] for the ceiling.
  int get _steps => (max - min).round().clamp(1, _kMaxSteps);

  /// How many of those steps the value covers.
  int get _filledSteps => (_fraction * _steps).floor().clamp(0, _steps);

  /// The height of the indicator itself, before any tick marks.
  double get _indicatorHeight {
    return switch (style) {
      CupertinoLevelIndicatorStyle.relevancy => _kRelevancyHeight,
      CupertinoLevelIndicatorStyle.continuousCapacity => _kCapacityHeight,
      CupertinoLevelIndicatorStyle.discreteCapacity => _kCapacityHeight,
      CupertinoLevelIndicatorStyle.rating => _kRatingHeight,
    };
  }

  /// The colour the fill takes.
  ///
  /// The *whole* fill recolours rather than only the part past the threshold,
  /// which is what an `NSLevelIndicator` does: a capacity bar at 95 with a
  /// critical value of 85 is red end to end.
  ///
  /// A threshold at or below [min] is no threshold — that is AppKit's own 0
  /// arriving on a 0-based scale — so it is skipped rather than treated as
  /// permanently crossed.
  Color _fillColor(BuildContext context) {
    switch (style) {
      case CupertinoLevelIndicatorStyle.relevancy:
      case CupertinoLevelIndicatorStyle.rating:
        // Both report secondaryLabelColor as their fillColor, for all three
        // states, which is how AppKit says the thresholds do not apply.
        return CupertinoColors.secondaryLabel.resolveFrom(context);
      case CupertinoLevelIndicatorStyle.continuousCapacity:
      case CupertinoLevelIndicatorStyle.discreteCapacity:
        if (criticalValue case final double critical when critical > min && value >= critical) {
          return CupertinoColors.systemRed.resolveFrom(context);
        }
        if (warningValue case final double warning when warning > min && value >= warning) {
          return CupertinoColors.systemYellow.resolveFrom(context);
        }
        return CupertinoColors.systemGreen.resolveFrom(context);
    }
  }

  /// The colour of the part the value has not reached.
  Color _trackColor(BuildContext context) {
    return switch (style) {
      // A faded copy of the fill, which is how AppKit draws both an unfilled
      // relevance meter and a rating placeholder star.
      CupertinoLevelIndicatorStyle.relevancy ||
      CupertinoLevelIndicatorStyle.rating => CupertinoColors.quaternaryLabel.resolveFrom(context),
      CupertinoLevelIndicatorStyle.continuousCapacity ||
      CupertinoLevelIndicatorStyle.discreteCapacity =>
        CupertinoColors.tertiarySystemFill.resolveFrom(context),
    };
  }

  /// The vertical inset that centres a [height]-tall drawing in the box this
  /// style occupies.
  ///
  /// A [Padding] rather than a [Center], because the bar has to keep the full
  /// width it was offered and a loose constraint would collapse it to nothing.
  EdgeInsets _inset(double height) {
    return EdgeInsets.symmetric(vertical: (_indicatorHeight - height) / 2.0);
  }

  /// A bar that fills from the leading edge, used by relevancy and by the
  /// continuous capacity style.
  ///
  /// `AlignmentDirectional.centerStart` is what mirrors it in RTL, which is
  /// the same thing `userInterfaceLayoutDirection` does to the real control.
  Widget _bar(BuildContext context, {required double radius, required double height}) {
    return Padding(
      padding: _inset(height),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          fit: StackFit.passthrough,
          children: <Widget>[
            ColoredBox(color: _trackColor(context)),
            FractionallySizedBox(
              widthFactor: _fraction,
              alignment: AlignmentDirectional.centerStart,
              child: ColoredBox(color: _fillColor(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// The capacity bar cut into one block per step.
  Widget _blocks(BuildContext context) {
    final Color fill = _fillColor(context);
    final Color track = _trackColor(context);
    final int filled = _filledSteps;
    return Padding(
      padding: _inset(_kCapacityBarHeight),
      child: Row(
        children: <Widget>[
          // The gap rides inside each block's own slot rather than sitting
          // between the slots as a box of its own: a hundred blocks -- which
          // is what a 0-to-100 discrete indicator really is, on both paths --
          // would otherwise ask for 198 points of gap before the blocks got
          // any width at all, and overflow a narrower box. Inside the slot it
          // just squeezes the block.
          for (int i = 0; i < _steps; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.only(start: i == 0 ? 0.0 : _kDiscreteGap),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(_kCapacityBarRadius),
                    color: i < filled ? fill : track,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// One star per step, filled up to the value.
  ///
  /// The placeholders are the same glyph in the faded colour, which is how
  /// AppKit draws them — its `ratingPlaceholderImage` default is nil and the
  /// star it falls back to is the filled one, dimmed.
  Widget _stars(BuildContext context) {
    final Color fill = _fillColor(context);
    final Color track = _trackColor(context);
    final int filled = _filledSteps;
    // Clipped, not wrapped and not shrunk. The number of stars is the scale:
    // `max` of 5 is five stars and `max` of 100 is a hundred of them, which is
    // what `NSLevelIndicator` draws too -- its rating control's intrinsic
    // width grows with `maxValue` and a box too narrow for it cuts the row
    // off. A row that overflowed instead would be a Flutter error for a
    // configuration the real control merely finds too wide, and one that
    // wrapped or resized the star would be a different control.
    return ClipRect(
      child: OverflowBox(
        alignment: AlignmentDirectional.centerStart,
        maxWidth: double.infinity,
        fit: OverflowBoxFit.deferToChild,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int i = 0; i < _steps; i++)
              SizedBox(
                width: _kRatingStepWidth,
                height: _kRatingHeight,
                child: Icon(
                  CupertinoIcons.star_fill,
                  size: _kRatingHeight,
                  color: i < filled ? fill : track,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The strip of tick marks, drawn against the indicator's edge.
  ///
  /// `MainAxisAlignment.spaceBetween` puts the first mark on the leading edge
  /// and the last on the trailing one, which is where a system control's
  /// marks for the two ends of the scale go.
  Widget _tickMarks(BuildContext context) {
    final Color color = CupertinoColors.tertiaryLabel.resolveFrom(context);
    final bool above = tickMarkPosition == CupertinoLevelIndicatorTickMarkPosition.above;
    return SizedBox(
      height: _kTickMarkStripHeight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        // The marks hang off the edge the indicator is on.
        crossAxisAlignment: above ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: <Widget>[
          for (int i = 0; i < tickMarkCount; i++)
            SizedBox(
              width: _kTickMarkWidth,
              height: _isMajorTickMark(i) ? _kMajorTickMarkLength : _kMinorTickMarkLength,
              child: ColoredBox(color: color),
            ),
        ],
      ),
    );
  }

  /// Whether the tick mark at [index] is one of the long ones.
  ///
  /// Evenly spread through the marks, starting and ending on one: 2 major
  /// marks out of 5 are the first and the last, 3 are the first, the middle
  /// and the last. AppKit spreads them too and does not say how.
  bool _isMajorTickMark(int index) {
    if (majorTickMarkCount <= 0 || tickMarkCount <= 1) {
      return false;
    }
    if (majorTickMarkCount == 1) {
      return index == 0;
    }
    return (index * (majorTickMarkCount - 1)) % (tickMarkCount - 1) == 0;
  }

  /// Where a touch at [dx] across a [width]-wide indicator lands on the scale.
  ///
  /// The two stepped styles snap to a whole step, because a block and a star
  /// are the unit the user is pointing at. Mirrored in RTL, since the fill is.
  double _valueAt(double dx, double width, TextDirection direction) {
    if (width <= 0.0) {
      return value;
    }
    double fraction = (dx / width).clamp(0.0, 1.0);
    if (direction == TextDirection.rtl) {
      fraction = 1.0 - fraction;
    }
    final double raw = min + fraction * (max - min);
    return switch (style) {
      CupertinoLevelIndicatorStyle.discreteCapacity ||
      CupertinoLevelIndicatorStyle.rating => min + (raw - min).ceilToDouble().clamp(0.0, max - min),
      CupertinoLevelIndicatorStyle.relevancy ||
      CupertinoLevelIndicatorStyle.continuousCapacity => raw,
    };
  }

  void _report(BuildContext context, Offset local) {
    final Size? size = context.size;
    if (size == null) {
      return;
    }
    final double next = _valueAt(local.dx, size.width, Directionality.of(context));
    if (next != value) {
      onChanged?.call(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget indicator = switch (style) {
      CupertinoLevelIndicatorStyle.relevancy => _bar(
        context,
        radius: 0.0,
        height: _kRelevancyHeight,
      ),
      CupertinoLevelIndicatorStyle.continuousCapacity => _bar(
        context,
        radius: _kCapacityBarRadius,
        height: _kCapacityBarHeight,
      ),
      CupertinoLevelIndicatorStyle.discreteCapacity => _blocks(context),
      CupertinoLevelIndicatorStyle.rating => _stars(context),
    };

    // A disabled control is dimmed, which is the only thing isEnabled changes
    // about an indicator that was already reporting nothing.
    final Widget dimmed = enabled
        ? indicator
        : Opacity(opacity: _kDisabledOpacity, child: indicator);
    final Widget sized = SizedBox(height: _indicatorHeight, child: dimmed);

    Widget box = sized;
    if (tickMarkCount > 0) {
      final bool above = tickMarkPosition == CupertinoLevelIndicatorTickMarkPosition.above;
      box = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: above
            ? <Widget>[_tickMarks(context), sized]
            : <Widget>[sized, _tickMarks(context)],
      );
    }
    if (style == CupertinoLevelIndicatorStyle.rating) {
      // The only style with a width of its own: 12 points a star, which is
      // what the real control's intrinsicContentSize asks for. The other three
      // report noIntrinsicMetric and take the width they are offered.
      box = SizedBox(width: _kRatingStepWidth * _steps, child: box);
    }

    if (measuring) {
      return box;
    }
    final Widget announced = Semantics(
      container: true,
      enabled: enabled,
      // The value and nothing else: a level indicator has no documented step,
      // so there is no increment to offer that would not be invented here.
      value: value.toString(),
      child: box,
    );
    if (!_editable) {
      return announced;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (TapDownDetails details) => _report(context, details.localPosition),
      onHorizontalDragStart: (DragStartDetails details) => _report(context, details.localPosition),
      onHorizontalDragUpdate: (DragUpdateDetails details) =>
          _report(context, details.localPosition),
      child: announced,
    );
  }
}
