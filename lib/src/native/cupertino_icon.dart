// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../icons.dart';
/// @docImport '../icon_theme_data.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'backends/native_icon.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'sf_symbols.dart';

/// An icon drawn by the system as a real SF Symbol.
///
/// Takes the same arguments as [Icon] and lays out identically, so it is a
/// drop-in replacement:
///
/// ```dart
/// CupertinoIcon(CupertinoIcons.share)
/// ```
///
/// The difference is what draws the glyph. [Icon] draws from a font bundled
/// inside `package:cupertino_icons`, whose artwork was traced from SF Symbols
/// 1.0 in 2019. This asks iOS or macOS to draw the symbol, which means the
/// current artwork, the real optical sizing at the weight asked for, and the
/// localised and mirrored variants the system has — none of which a static
/// font can offer.
///
/// The system draws it once, into pixels, and Flutter blits those from then
/// on; this is not a platform view. It was one until #44 measured what a view
/// per icon costs — a list showing 90 icons carried 90 embedded views and 367
/// views in all, against 7 now — and an icon is a still picture, so a live
/// view bought nothing. Everything that decides the picture is part of the
/// cache key: the name, the point size, the weight, the scale, the device
/// pixel ratio and the layout direction. Colour is not, because the raster is
/// tinted as it is drawn.
///
/// The first icon of a given configuration draws as an [Icon] for one frame
/// while the system rasterises it. Every icon after that — the rest of the
/// screen, and every later screen — draws in the frame it is built in.
///
/// Where the system cannot help, this falls back to [Icon] and looks exactly as
/// it does in `package:cupertino_ui`. That happens when:
///
///  * the platform is not iOS or macOS, or the process is a `flutter test` run,
///  * the [IconData] is not a [CupertinoIcons] constant — an app's own icon
///    font has no symbol to map to,
///  * the glyph is one of the 16 [CupertinoIcons] names
///    [CupertinoSfSymbols.nameFor] cannot resolve — see below,
///  * [shadows] is set, which has no symbol-configuration equivalent,
///  * the running OS turns out not to have the symbol. The table of names is
///    built from the SF Symbols catalogue on the machine that built this
///    package, so a device on an older OS can lack one. The system says so when
///    asked to draw it, and this widget rebuilds as an [Icon].
///
/// ## 1306 of the 1322 names draw as real symbols
///
/// The other 16 are not a gap in this package: **Apple ships no symbol that
/// draws those things**, checked against the whole catalogue on a Mac — 9524
/// symbols in `CoreGlyphs.bundle` — by what each glyph draws rather than by
/// its name.
///
/// | names | why there is no symbol |
/// | ----- | ---------------------- |
/// | `bluetooth` | no symbol anywhere contains "bluetooth" |
/// | `rocket`, `rocket_fill` | no symbol contains "rocket" |
/// | `floppy_disk` | no symbol contains "floppy" |
/// | `chart_bar_circle`, `chart_bar_square` and their fills | the bar-chart family has no `.circle` or `.square` member |
/// | `graph_square`, `graph_square_fill` | no symbol has both "square" and "chart" in its name |
/// | `doc_checkmark`, `doc_person` and their fills | no symbol has both "doc" and "checkmark", or "doc" and "person" |
/// | `location_solid`, `placemark_fill` | there is no `mappin.fill`; `mappin` is already solid and is what the unfilled twin uses |
///
/// Something close would be a different picture, and drawing a different
/// picture is the imitation this package exists to avoid — so these keep the
/// bundled font glyph, which is what `package:cupertino_ui` draws for every
/// icon. 1234 distinct glyphs carry those 1322 names, and 1219 of them map.
///
/// `test/native/sf_symbol_coverage_test.dart` holds that list and the count,
/// so coverage cannot quietly go down, and a symbol Apple adds later shows up
/// as a failing test rather than as nothing.
///
/// To reach a symbol the icon font never had — anything Apple added after SF
/// Symbols 1.0 — name it directly with [CupertinoIcon.symbol], and give a
/// [fallback] for the platforms that cannot draw it:
///
/// ```dart
/// CupertinoIcon.symbol(
///   'rectangle.on.rectangle.badge.gearshape',
///   fallback: CupertinoIcons.settings,
/// )
/// ```
///
/// See also:
///
///  * [Icon], which this falls back to and whose API this mirrors.
///  * [CupertinoSfSymbols], for asking which symbol an [IconData] maps to.
class CupertinoIcon extends StatefulWidget implements CupertinoIconLabel {
  /// Creates an icon for a [CupertinoIcons] constant.
  ///
  /// Every argument means what it means on [Icon].
  const CupertinoIcon(
    this.icon, {
    super.key,
    this.size,
    this.fill,
    this.weight,
    this.grade,
    this.opticalSize,
    this.color,
    this.shadows,
    this.semanticLabel,
    this.textDirection,
    this.applyTextScaling,
    this.blendMode,
  }) : symbol = null,
       fallback = null;

  /// Creates an icon for an SF Symbol named directly.
  ///
  /// Use this for a symbol [CupertinoIcons] does not have. [fallback] is drawn
  /// wherever the symbol cannot be: on Android and the web, under
  /// `flutter test`, and on an OS older than the symbol. Without a [fallback]
  /// those builds draw nothing, which is almost never what you want — pass the
  /// nearest [CupertinoIcons] constant.
  const CupertinoIcon.symbol(
    String this.symbol, {
    super.key,
    this.fallback,
    this.size,
    this.fill,
    this.weight,
    this.grade,
    this.opticalSize,
    this.color,
    this.shadows,
    this.semanticLabel,
    this.textDirection,
    this.applyTextScaling,
    this.blendMode,
  }) : icon = null;

  /// The icon to draw, if this was built from a [CupertinoIcons] constant.
  final IconData? icon;

  /// The SF Symbol to draw, if this was built with [CupertinoIcon.symbol].
  final String? symbol;

  /// What to draw where [symbol] cannot be drawn. Only used by
  /// [CupertinoIcon.symbol].
  final IconData? fallback;

  /// {@macro flutter.widgets.Icon.size}
  final double? size;

  /// The fill axis. SF Symbols express fill as a separate symbol rather than as
  /// an axis, so a non-null value here means the icon is drawn by [Icon].
  final double? fill;

  /// {@macro flutter.widgets.Icon.weight}
  ///
  /// Translated to the matching `UIImage.SymbolWeight` by
  /// [CupertinoSymbolWeight.fromFontWeight].
  final double? weight;

  /// The grade axis, which SF Symbols has no equivalent for. A non-null value
  /// means the icon is drawn by [Icon].
  final double? grade;

  /// The optical-size axis. SF Symbols sizes optically from the point size
  /// itself, so a non-null value means the icon is drawn by [Icon].
  final double? opticalSize;

  /// {@macro flutter.widgets.Icon.color}
  final Color? color;

  /// Shadows to paint below the icon. A symbol configuration cannot express
  /// these, so a non-null value means the icon is drawn by [Icon].
  final List<Shadow>? shadows;

  /// {@macro flutter.widgets.Icon.semanticLabel}
  final String? semanticLabel;

  /// {@macro flutter.widgets.Icon.textDirection}
  final TextDirection? textDirection;

  /// {@macro flutter.widgets.Icon.applyTextScaling}
  final bool? applyTextScaling;

  /// The blend mode used to paint the icon. Has no symbol-configuration
  /// equivalent, so a non-null value means the icon is drawn by [Icon].
  final BlendMode? blendMode;

  /// The SF Symbol this icon would ask the system for, or null if there is
  /// none.
  @override
  String? get symbolName => symbol ?? CupertinoSfSymbols.nameFor(icon);

  /// Why this configuration cannot be drawn as a symbol, or null if it can.
  String? get nativeFallbackReason {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'no SF Symbol draws this glyph': symbolName == null,
      'shadows has no symbol-configuration equivalent': shadows != null,
      'blendMode has no symbol-configuration equivalent': blendMode != null,
      'the fill axis is a separate symbol, not a configuration': fill != null,
      'the grade axis has no symbol-configuration equivalent': grade != null,
      'optical size is implied by a symbol\'s point size': opticalSize != null,
    });
  }

  @override
  State<CupertinoIcon> createState() => _CupertinoIconState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IconDataProperty('icon', icon));
    properties.add(StringProperty('symbol', symbolName, defaultValue: null));
    properties.add(DoubleProperty('size', size, defaultValue: null));
    properties.add(ColorProperty('color', color, defaultValue: null));
  }
}

class _CupertinoIconState extends State<CupertinoIcon> {
  /// Symbols this OS turned out not to have.
  ///
  /// Static because the answer is a property of the running OS, not of one
  /// widget: once a symbol is known to be missing, every other icon asking for
  /// it should go straight to the font instead of flashing an empty box first.
  static final Set<String> _unavailable = <String>{};

  void _handleSymbolUnavailable() {
    final String? symbol = widget.symbolName;
    if (symbol == null || !_unavailable.add(symbol)) {
      return;
    }
    if (mounted) {
      setState(() {});
    }
  }

  /// The [Icon] this falls back to, which is exactly what
  /// `package:cupertino_ui` would have built.
  Widget _buildFallback() {
    return Icon(
      widget.icon ?? widget.fallback,
      size: widget.size,
      fill: widget.fill,
      weight: widget.weight,
      grade: widget.grade,
      opticalSize: widget.opticalSize,
      color: widget.color,
      shadows: widget.shadows,
      semanticLabel: widget.semanticLabel,
      textDirection: widget.textDirection,
      applyTextScaling: widget.applyTextScaling,
      blendMode: widget.blendMode,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? symbol = widget.symbolName;
    if (symbol == null ||
        _unavailable.contains(symbol) ||
        !CupertinoNativeBackend.shouldRenderNatively(
          context,
          CupertinoNativeControl.icon,
          fallback: widget.nativeFallbackReason,
        )) {
      return _buildFallback();
    }

    // Resolved here rather than natively so the symbol picks up exactly the
    // size and colour an Icon in this position would have had, including the
    // IconTheme and the text scaler.
    final IconThemeData iconTheme = IconTheme.of(context);
    final double unscaledSize = widget.size ?? iconTheme.size ?? kDefaultFontSize;
    final bool scaleWithText = widget.applyTextScaling ?? iconTheme.applyTextScaling ?? false;
    final double size = scaleWithText
        ? MediaQuery.textScalerOf(context).scale(unscaledSize)
        : unscaledSize;
    final Color color =
        widget.color ?? iconTheme.color ?? const Color(0xFF000000);
    final double opacity = iconTheme.opacity ?? 1.0;

    return NativeCupertinoIcon(
      symbol: symbol,
      // Drawn until the system has rasterised the symbol, which is one frame
      // the first time this configuration is asked for and never again.
      pending: (BuildContext context) => _buildFallback(),
      size: size,
      color: opacity == 1.0 ? color : color.withValues(alpha: color.a * opacity),
      weight: CupertinoSymbolWeight.fromFontWeight(
        _fontWeightFor(widget.weight ?? iconTheme.weight),
      ),
      scale: CupertinoSymbolScale.medium,
      semanticsLabel: widget.semanticLabel,
      onSymbolUnavailable: _handleSymbolUnavailable,
    );
  }

  /// Snaps a variable-font weight onto the nearest of [FontWeight]'s nine
  /// stops, which is as fine as `UIImage.SymbolWeight` goes.
  static FontWeight _fontWeightFor(double? weight) {
    if (weight == null) {
      return FontWeight.w400;
    }
    final int index = ((weight / 100.0).round() - 1).clamp(0, 8);
    return FontWeight.values[index];
  }
}
