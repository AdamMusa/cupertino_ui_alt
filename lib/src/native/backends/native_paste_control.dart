// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_paste_button.dart';
library;

import 'package:flutter/widgets.dart';

import '../cupertino_paste_button.dart';
import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoPasteButton] as a real `UIPasteControl`.
///
/// Not a public widget: [CupertinoPasteButton] builds it on iOS 16 and later
/// and shows an ordinary clipboard-reading button everywhere else. There is no
/// `fallbackReason` here, and there is nothing to put in one: every field the
/// widget has lands on `UIPasteControl` or on its configuration, so this
/// control falls back on version, platform or test mode and never on how it
/// was configured.
class NativeCupertinoPasteButton extends StatefulWidget {
  /// Creates the native backing for a [CupertinoPasteButton].
  const NativeCupertinoPasteButton({
    super.key,
    required this.displayMode,
    required this.symbolLeading,
    required this.cornerRadius,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.enabled,
    required this.onPasted,
  });

  /// What the control shows. `UIPasteControlConfiguration.displayMode`.
  final CupertinoPasteButtonDisplayMode displayMode;

  /// Whether the symbol leads the label, or null to leave
  /// `UIPasteControlConfiguration.imagePlacement` alone.
  final bool? symbolLeading;

  /// The corner radius, or null to leave UIKit's own corner treatment alone.
  /// `UIPasteControlConfiguration.cornerRadius`.
  final double? cornerRadius;

  /// The glyph and label colour.
  /// `UIPasteControlConfiguration.baseForegroundColor`.
  final Color? foregroundColor;

  /// The colour behind them.
  /// `UIPasteControlConfiguration.baseBackgroundColor`.
  final Color? backgroundColor;

  /// Whether the control can be used. `UIControl.isEnabled`, which UIKit also
  /// clears on its own while the pasteboard has nothing to offer.
  final bool enabled;

  /// Called with the text the paste carried, in pasteboard order.
  final ValueChanged<List<String>> onPasted;

  @override
  State<NativeCupertinoPasteButton> createState() => _NativeCupertinoPasteButtonState();
}

class _NativeCupertinoPasteButtonState extends State<NativeCupertinoPasteButton>
    implements PasteControlEvents {
  NativePropertyPush<PasteControlProperties> _bind(String suffix) {
    PasteControlEvents.setUp(this, messageChannelSuffix: suffix);
    return PasteControlApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    PasteControlEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onPasted(List<String> text) {
    // The paste has already happened — UIKit handed the item providers over
    // without asking anybody, which is the whole point of this control — so
    // there is nothing here for the parent to accept or refuse. It is a report
    // of a completed action, not a proposed value like a stepper's.
    widget.onPasted(text);
  }

  @override
  Widget build(BuildContext context) {
    final PasteControlProperties properties = PasteControlProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      displayMode: switch (widget.displayMode) {
        CupertinoPasteButtonDisplayMode.iconAndLabel =>
          NativePasteControlDisplayMode.iconAndLabel,
        CupertinoPasteButtonDisplayMode.iconOnly => NativePasteControlDisplayMode.iconOnly,
        CupertinoPasteButtonDisplayMode.labelOnly => NativePasteControlDisplayMode.labelOnly,
        CupertinoPasteButtonDisplayMode.arrowAndLabel =>
          NativePasteControlDisplayMode.arrowAndLabel,
      },
      symbolLeading: widget.symbolLeading,
      cornerRadius: widget.cornerRadius,
      foregroundColor: NativeCodec.encodeColor(widget.foregroundColor, context),
      backgroundColor: NativeCodec.encodeColor(widget.backgroundColor, context),
      enabled: widget.enabled,
    );

    // No `semanticsLabel`: `UIPasteControl` publishes the system's own
    // localised label, which is better than the English word the fallback has
    // to make do with, and this widget knows nothing the control does not.
    return NativeControlView<PasteControlProperties>(
      control: CupertinoNativeControl.pasteControl,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
