// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'cupertino_color_well.dart';
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../button.dart';
import '../icons.dart';
import '../localizations.dart';
import 'backends/native_paste_control.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';

/// The word on the fallback button, where there are no localizations to ask.
///
/// `UIPasteControl` draws the system's own localised string, and UIKit
/// publishes neither that string nor the table it comes from. The nearest
/// thing this package has is [CupertinoLocalizations.pasteButtonLabel] — the
/// word on the text-selection toolbar's own Paste button, translated into
/// every locale this package ships — so the fallback uses that, and this is
/// only what it says when no [Localizations] has been installed above it,
/// which is `DefaultCupertinoLocalizations`' own value.
///
/// Neither path takes a label parameter: the native control has nowhere to put
/// one, so a label here would be a knob that works on exactly the path this
/// widget does not exist for.
const String _kPasteLabelFallback = 'Paste';

/// The gap between the symbol and the label in the fallback.
///
/// The fallback's own, matching the gap `CupertinoPopUpButton` puts between an
/// icon and its title. UIKit publishes no metric for a `UIPasteControl`'s
/// image padding, and the native path never reads this: the system control
/// spaces its own content.
const double _kSymbolGap = 6.0;

/// What a [CupertinoPasteButton] shows.
///
/// `UIPasteControl.DisplayMode`.
enum CupertinoPasteButtonDisplayMode {
  /// The paste glyph and the word.
  ///
  /// `UIPasteControlDisplayModeIconAndLabel`, which is the first case of the
  /// enum in `UIPasteControl.h` and so the value a `UIPasteControlConfiguration`
  /// starts at.
  iconAndLabel,

  /// The paste glyph alone. `UIPasteControlDisplayModeIconOnly`.
  iconOnly,

  /// The word alone. `UIPasteControlDisplayModeLabelOnly`.
  labelOnly,

  /// An upward arrow and the word. `UIPasteControlDisplayModeArrowAndLabel`.
  arrowAndLabel,
}

/// A button that pastes the clipboard **without the system's "Allow Paste?"
/// banner**.
///
/// On iOS 16 and later this is a real `UIPasteControl`, and that is the whole
/// of why this widget exists. Reading `UIPasteboard.general` from an app puts
/// the system's paste banner in front of the user — *"App would like to paste
/// from Other App"*, with Allow and Don't Allow — every time, and no entitlement,
/// setting or API waives it. A `UIPasteControl` is the one exception: tapping
/// it *is* the user's consent, so the pasteboard arrives with no banner at all.
///
/// ```dart
/// CupertinoPasteButton(
///   onPasted: (List<String> text) => setState(() => _pasted = text.join('\n')),
/// )
/// ```
///
/// Text only. The control hands its target whatever the pasteboard holds and
/// this reports the strings among it, in pasteboard order; [onPasted] receives
/// an empty list when the paste carried nothing textual, so a call always means
/// a paste happened. An app that needs images or files has to read the
/// pasteboard itself, and it then gets the banner — which is the thing this
/// control exists to avoid.
///
/// There is no equivalent in `package:cupertino_ui`, so this API is this
/// package's own.
///
/// ## The fallback takes the banner
///
/// Below iOS 16, on macOS, on every non-Apple platform, under `flutter test`,
/// and wherever [CupertinoNativeBackend] is turned off, this is an ordinary
/// [CupertinoButton] with the same label and symbol, whose tap reads
/// `Clipboard.getData(Clipboard.kTextPlain)` and reports through [onPasted] the
/// same way.
///
/// **That is a behavioural difference, not a cosmetic one.** The fallback is a
/// Flutter button reading the pasteboard, which is exactly the thing the system
/// shows the banner for: on an iPhone running iOS 15 the user is asked to allow
/// the paste, and they can refuse, in which case [onPasted] is called with an
/// empty list. Nothing this package could draw has `UIPasteControl`'s property,
/// because the property is not in the drawing — it is iOS trusting a tap on a
/// control iOS itself drew. This is stated here rather than left in a release
/// note because an app whose paste flow depends on the banner never appearing
/// has no silent degradation available to it: it has a different flow below
/// iOS 16.
///
/// Macs have no banner of their own to begin with, so the fallback there reads
/// the clipboard with nothing in the way; the difference is an iOS one.
///
/// See also:
///
///  * [CupertinoNativeControl.pasteControl], the backend this renders through,
///    and the version gate that decides which path runs.
///  * [CupertinoColorWell], the other control here whose fallback cannot do
///    what the system one does.
///  * <https://developer.apple.com/documentation/uikit/uipastecontrol>
class CupertinoPasteButton extends StatelessWidget {
  /// Creates a button that pastes the clipboard's text.
  const CupertinoPasteButton({
    super.key,
    required this.onPasted,
    this.displayMode = CupertinoPasteButtonDisplayMode.iconAndLabel,
    this.symbolLeading,
    this.cornerRadius,
    this.foregroundColor,
    this.backgroundColor,
    this.enabled = true,
  });

  /// Called with the text the paste carried, in pasteboard order.
  ///
  /// Empty when the paste carried nothing this widget can read as text, so a
  /// call always means the user pasted. Required: a paste button with nobody
  /// listening has nothing to do, and unlike every other control here it cannot
  /// usefully stand in as an indicator — use [enabled] to turn one off.
  final ValueChanged<List<String>> onPasted;

  /// Whether the button shows the glyph, the word, or both.
  ///
  /// Defaults to [CupertinoPasteButtonDisplayMode.iconAndLabel], which is
  /// what a fresh `UIPasteControlConfiguration` carries: `displayMode` is an
  /// `NSUInteger` property that `init` leaves at 0, and
  /// `UIPasteControlDisplayModeIconAndLabel` is the zero case. So this is the
  /// system's default rather than a choice made here.
  final CupertinoPasteButtonDisplayMode displayMode;

  /// Whether the symbol goes before the label rather than after it.
  ///
  /// `UIPasteControlConfiguration.imagePlacement`, which is an
  /// `NSDirectionalRectEdge`: this is `.leading` when true and `.trailing` when
  /// false, both resolved against the reading direction, so the symbol of a
  /// leading right-to-left button is drawn on the right.
  ///
  /// Null leaves the configuration's own placement alone rather than forcing
  /// one, because `UIPasteControl.h` does not say what that is. The fallback
  /// treats null as leading, which is where the system control shows it.
  final bool? symbolLeading;

  /// The radius of the button's corners, in logical pixels.
  ///
  /// `UIPasteControlConfiguration.cornerRadius`, which UIKit reads only
  /// alongside a fixed corner style — every other
  /// `UIButtonConfigurationCornerStyle` either substitutes a radius of the
  /// system's own or scales this one with Dynamic Type. So giving a radius here
  /// also sets `cornerStyle` to `.fixed`, and the radius is the radius drawn.
  ///
  /// Null leaves both alone, which is how a paste button keeps UIKit's own
  /// Dynamic-Type-aware corners.
  final double? cornerRadius;

  /// The colour of the glyph and the label.
  /// `UIPasteControlConfiguration.baseForegroundColor`.
  ///
  /// Null cedes the choice to the configuration, which is UIKit's own documented
  /// meaning for a nil base colour.
  final Color? foregroundColor;

  /// The colour behind them.
  /// `UIPasteControlConfiguration.baseBackgroundColor`.
  ///
  /// Null cedes the choice to the configuration. On the fallback path this is
  /// [CupertinoButton.color], so a button given no background is borderless
  /// there — the fallback is an ordinary button and does not imitate the system
  /// control's fill.
  final Color? backgroundColor;

  /// Whether the button can be used. `UIControl.isEnabled`.
  ///
  /// Defaults to true, which is every `UIControl`'s own default.
  ///
  /// This only takes the control out of service; it cannot force it into one.
  /// A `UIPasteControl` disables *itself* whenever the pasteboard holds nothing
  /// it can accept, so a paste button with `enabled: true` is still dimmed and
  /// unresponsive while there is no text to paste. That is UIKit's behaviour
  /// and this widget does not override it — nor does the fallback imitate it,
  /// which would mean polling the clipboard, and reading the clipboard is the
  /// thing the banner is for.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    _PasteFallbackButton fallback({required bool measuring}) {
      return _PasteFallbackButton(
        displayMode: displayMode,
        symbolLeading: symbolLeading ?? true,
        cornerRadius: cornerRadius,
        foregroundColor: foregroundColor,
        backgroundColor: backgroundColor,
        enabled: enabled,
        onPasted: onPasted,
        measuring: measuring,
      );
    }

    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.pasteControl,
    )) {
      return fallback(measuring: false);
    }
    // The fallback button is also the measure: it lays out, it is never
    // painted, and the system control sits at its own size in the middle of
    // the box it produced. A platform view has no intrinsic size and UIKit
    // publishes none for a `UIPasteControl`, so there is no metric to borrow
    // here — but both paths then occupy the same space, so whether a phone is
    // new enough for the real control never moves anything else on screen.
    return NativeMeasuredView(
      sizedBy: fallback(measuring: true),
      child: NativeCupertinoPasteButton(
        displayMode: displayMode,
        symbolLeading: symbolLeading,
        cornerRadius: cornerRadius,
        foregroundColor: foregroundColor,
        backgroundColor: backgroundColor,
        enabled: enabled,
        onPasted: onPasted,
      ),
    );
  }
}

/// The ordinary button this package shows where there is no `UIPasteControl`.
///
/// Not a painted `UIPasteControl`: it is a [CupertinoButton] that reads the
/// clipboard, and it takes the system's paste banner for doing so. See the
/// class doc on [CupertinoPasteButton] — that difference is the reason this
/// widget is named for what it is rather than for the control it stands in
/// for.
class _PasteFallbackButton extends StatelessWidget {
  const _PasteFallbackButton({
    required this.displayMode,
    required this.symbolLeading,
    required this.cornerRadius,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.enabled,
    required this.onPasted,
    required this.measuring,
  });

  final CupertinoPasteButtonDisplayMode displayMode;
  final bool symbolLeading;
  final double? cornerRadius;
  final Color? foregroundColor;
  final Color? backgroundColor;
  final bool enabled;
  final ValueChanged<List<String>> onPasted;

  /// Whether this tree exists only to be laid out.
  ///
  /// The measuring copy is never painted or hit-tested, so it is built without
  /// an `onPressed` and never touches the clipboard. The geometry is identical
  /// either way: a [CupertinoButton]'s box is its content, its padding and its
  /// minimum size, none of which depend on whether it is pressable.
  final bool measuring;

  /// The glyph each display mode asks for, or null for the ones that ask for
  /// none.
  ///
  /// UIKit does not publish the symbols a `UIPasteControl` draws, so these are
  /// the nearest [CupertinoIcons] glyphs rather than the system's own — which
  /// is of a piece with the rest of this widget: the fallback is an ordinary
  /// button and says so.
  IconData? get _glyph {
    return switch (displayMode) {
      CupertinoPasteButtonDisplayMode.iconAndLabel ||
      CupertinoPasteButtonDisplayMode.iconOnly => CupertinoIcons.doc_on_clipboard,
      CupertinoPasteButtonDisplayMode.arrowAndLabel => CupertinoIcons.arrow_up_doc,
      CupertinoPasteButtonDisplayMode.labelOnly => null,
    };
  }

  /// Whether this display mode shows the word.
  bool get _showsLabel => displayMode != CupertinoPasteButtonDisplayMode.iconOnly;

  /// The word, translated if there is anything above this widget to translate
  /// it.
  ///
  /// Read through [Localizations.of] rather than
  /// [CupertinoLocalizations.of], which asserts a delegate is installed: this
  /// is the measure of a native control as well as a fallback, so it has to
  /// lay out in whatever tree a caller puts it in.
  String _label(BuildContext context) {
    final CupertinoLocalizations? localizations = Localizations.of<CupertinoLocalizations>(
      context,
      CupertinoLocalizations,
    );
    return localizations?.pasteButtonLabel ?? _kPasteLabelFallback;
  }

  Future<void> _paste() async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    // Null is "the clipboard holds no plain text", which the native path
    // reports as an empty list too: an item provider that cannot be read as a
    // string is skipped rather than reported as an empty one. An empty string
    // that really is on the clipboard is reported, on both paths.
    onPasted(<String>[if (data?.text case final String text) text]);
  }

  @override
  Widget build(BuildContext context) {
    // Bare, so CupertinoButton's own IconTheme and DefaultTextStyle give the
    // glyph and the word the button's foreground colour and a size that tracks
    // the text — which is what the system control's symbol does under Dynamic
    // Type.
    final List<Widget> content = <Widget>[
      if (_glyph case final IconData glyph) Icon(glyph),
      if (_glyph != null && _showsLabel) const SizedBox(width: _kSymbolGap),
      if (_showsLabel) Text(_label(context)),
    ];

    return CupertinoButton(
      color: backgroundColor,
      foregroundColor: foregroundColor,
      borderRadius: cornerRadius == null ? null : BorderRadius.circular(cornerRadius!),
      onPressed: measuring || !enabled ? null : _paste,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        // The symbol's side, as `imagePlacement` decides it natively. Reversing
        // the children rather than mirroring the row: leading and trailing are
        // already resolved by the Row's own directionality.
        children: symbolLeading ? content : content.reversed.toList(),
      ),
    );
  }
}
