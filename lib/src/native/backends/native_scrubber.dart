// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_scrubber.dart';
library;

import 'package:flutter/widgets.dart';

import '../cupertino_scrubber.dart';
import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoScrubber] as a real `NSScrubber`.
///
/// Not a public widget: [CupertinoScrubber] builds it on macOS and composes the
/// row out of this package's own widgets everywhere else.
///
/// There is no `fallbackReason` here, and nothing for one to say. Every field
/// of `ScrubberProperties` lands on a documented `NSScrubber` property, and the
/// one thing a caller might want that the control cannot do -- an arbitrary
/// widget inside an item -- is not expressible in [CupertinoScrubberItem] in
/// the first place, so there is no configuration of this widget that the system
/// control would have to refuse. A non-macOS platform gets the composed row
/// because `CupertinoNativeBackend.shouldRenderNatively` already answers false
/// for [CupertinoNativeControl.scrubber] there.
class NativeCupertinoScrubber extends StatefulWidget {
  /// Creates the native backing for a [CupertinoScrubber].
  const NativeCupertinoScrubber({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.layout,
    required this.itemWidth,
    required this.itemHeight,
    required this.itemSpacing,
    required this.visibleItems,
    required this.mode,
    required this.selectionBackgroundStyle,
    required this.selectionOverlayStyle,
    required this.itemAlignment,
    required this.showsArrowButtons,
    required this.showsAdditionalContentIndicators,
    required this.floatsSelectionViews,
    required this.continuous,
    required this.backgroundColor,
    required this.onSelectedIndexChanged,
    required this.enabled,
  });

  /// The row's items, in order.
  final List<CupertinoScrubberItem> items;

  /// The selected item, or null for none.
  final int? selectedIndex;

  /// Which `NSScrubberLayout` to install.
  final CupertinoScrubberLayout layout;

  /// The flow layout's item width, height and gap.
  final double itemWidth;

  /// The item height, which is also the control's own height.
  final double itemHeight;

  /// The gap between items under the flow layout.
  final double itemSpacing;

  /// How many items the proportional layout fits across the row.
  final int visibleItems;

  /// Whether the items hold still or scroll under the pointer.
  final CupertinoScrubberMode mode;

  /// What fills behind the selected item.
  final CupertinoScrubberSelectionStyle selectionBackgroundStyle;

  /// What is drawn over the selected item.
  final CupertinoScrubberSelectionStyle selectionOverlayStyle;

  /// Where the selection comes to rest.
  final CupertinoScrubberItemAlignment itemAlignment;

  /// Whether the arrow buttons at each end are shown.
  final bool showsArrowButtons;

  /// Whether the row hints that there is more beyond its edges.
  final bool showsAdditionalContentIndicators;

  /// Whether the selection marker floats over the items rather than scrolling
  /// with them.
  final bool floatsSelectionViews;

  /// Whether every item the pointer crosses is reported, not only the one it
  /// stops on.
  final bool continuous;

  /// The row's background, or null to keep AppKit's own.
  final Color? backgroundColor;

  /// Called with the index of the item the user picked.
  final ValueChanged<int>? onSelectedIndexChanged;

  /// Whether the row responds to the pointer.
  final bool enabled;

  /// [items] as the native side reads them.
  ///
  /// Static and public to this library so the widget test can check the
  /// mapping without a platform view: the order is the row's order, and an
  /// item carrying a symbol sends the symbol whatever else it carries, because
  /// the two AppKit item views are different classes and one item is one view.
  static List<NativeScrubberItem> wireItems(List<CupertinoScrubberItem> items) {
    return <NativeScrubberItem>[
      for (final CupertinoScrubberItem item in items)
        NativeScrubberItem(title: item.title, symbol: item.symbol),
    ];
  }

  /// [layout] as the native side reads it.
  static NativeScrubberLayout wireLayout(CupertinoScrubberLayout layout) {
    return switch (layout) {
      CupertinoScrubberLayout.flow => NativeScrubberLayout.flow,
      CupertinoScrubberLayout.proportional => NativeScrubberLayout.proportional,
    };
  }

  /// [style] as the native side reads it.
  static NativeScrubberSelectionStyle wireSelectionStyle(
    CupertinoScrubberSelectionStyle style,
  ) {
    return switch (style) {
      CupertinoScrubberSelectionStyle.hidden => NativeScrubberSelectionStyle.hidden,
      CupertinoScrubberSelectionStyle.roundedBackground =>
        NativeScrubberSelectionStyle.roundedBackground,
      CupertinoScrubberSelectionStyle.outlineOverlay =>
        NativeScrubberSelectionStyle.outlineOverlay,
    };
  }

  /// [alignment] as the native side reads it.
  static NativeScrubberItemAlignment wireItemAlignment(
    CupertinoScrubberItemAlignment alignment,
  ) {
    return switch (alignment) {
      CupertinoScrubberItemAlignment.unaligned => NativeScrubberItemAlignment.unaligned,
      CupertinoScrubberItemAlignment.leading => NativeScrubberItemAlignment.leading,
      CupertinoScrubberItemAlignment.center => NativeScrubberItemAlignment.center,
      CupertinoScrubberItemAlignment.trailing => NativeScrubberItemAlignment.trailing,
    };
  }

  /// [index] as `NSScrubber.selectedIndex` spells it.
  ///
  /// -1 for nothing selected, which is the control's own value -- measured --
  /// and not null, because a null field in the properties struct means "this
  /// widget has no value here" and would leave the previous selection
  /// standing.
  static int wireSelectedIndex(int? index) => index ?? -1;

  @override
  State<NativeCupertinoScrubber> createState() => _NativeCupertinoScrubberState();
}

class _NativeCupertinoScrubberState extends State<NativeCupertinoScrubber>
    implements ScrubberEvents {
  NativePropertyPush<ScrubberProperties> _bind(String suffix) {
    ScrubberEvents.setUp(this, messageChannelSuffix: suffix);
    return ScrubberApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    ScrubberEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onSelectedIndexChanged(int index) {
    // The row has already moved. Report where it moved to; the parent decides
    // whether the change sticks, and the rebuild pushes the authoritative
    // index back down. Writing `selectedIndex` natively sends no delegate
    // message -- measured -- so that echo cannot come back around.
    widget.onSelectedIndexChanged?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    final ScrubberProperties properties = ScrubberProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      items: NativeCupertinoScrubber.wireItems(widget.items),
      selectedIndex: NativeCupertinoScrubber.wireSelectedIndex(widget.selectedIndex),
      layout: NativeCupertinoScrubber.wireLayout(widget.layout),
      itemWidth: widget.itemWidth,
      itemHeight: widget.itemHeight,
      itemSpacing: widget.itemSpacing,
      visibleItems: widget.visibleItems,
      mode: switch (widget.mode) {
        CupertinoScrubberMode.fixed => NativeScrubberMode.fixed,
        CupertinoScrubberMode.free => NativeScrubberMode.free,
      },
      selectionBackgroundStyle: NativeCupertinoScrubber.wireSelectionStyle(
        widget.selectionBackgroundStyle,
      ),
      selectionOverlayStyle: NativeCupertinoScrubber.wireSelectionStyle(
        widget.selectionOverlayStyle,
      ),
      itemAlignment: NativeCupertinoScrubber.wireItemAlignment(widget.itemAlignment),
      showsArrowButtons: widget.showsArrowButtons,
      showsAdditionalContentIndicators: widget.showsAdditionalContentIndicators,
      floatsSelectionViews: widget.floatsSelectionViews,
      continuous: widget.continuous,
      backgroundColor: NativeCodec.encodeColor(widget.backgroundColor, context),
      // A row with nowhere to send its choice is a row the user cannot use, so
      // it stops responding -- the same reading of `enabled` the rest of this
      // package uses, and not the level indicator's, where a gauge with no
      // callback is still a live gauge.
      enabled: widget.enabled && widget.onSelectedIndexChanged != null,
    );

    return NativeControlView<ScrubberProperties>(
      control: CupertinoNativeControl.scrubber,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
