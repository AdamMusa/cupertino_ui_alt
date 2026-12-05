// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_disclosure_button.dart';
library;

import 'package:flutter/widgets.dart';

import '../cupertino_disclosure_button.dart';
import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoDisclosureButton] as a real `NSButton` at one of the
/// two disclosure bezels.
///
/// Not a public widget: [CupertinoDisclosureButton] builds it on macOS and
/// draws the chevron itself everywhere else.
///
/// There is no `fallbackReason`: every property of the widget lands on a real
/// `NSButton`, and a non-macOS platform gets the painted chevron because
/// `CupertinoNativeBackend.shouldRenderNatively` already answers false for
/// [CupertinoNativeControl.disclosureButton] there.
///
/// ## The control turns before Dart hears about it
///
/// The `NSButton` is a `pushOnPushOff`, so AppKit flips the state on the click
/// itself. By the time [onChanged] reaches the parent and the new value comes
/// back down, the chevron has already turned — and the push that follows finds
/// the control already in the state it carries and leaves it alone. That is
/// deliberate: a chevron that waited a frame for Flutter would feel like a
/// slow control rather than a system one.
///
/// The cost is that a parent which *refuses* the change has to be handled, and
/// it is: the push still arrives with the old value, and the Swift side writes
/// it back, which sends no action and so cannot loop.
class NativeCupertinoDisclosureButton extends StatefulWidget {
  /// Creates the native backing for a [CupertinoDisclosureButton].
  const NativeCupertinoDisclosureButton({
    super.key,
    required this.label,
    required this.style,
    required this.expanded,
    required this.onChanged,
    required this.enabled,
  });

  /// What the button announces itself as.
  final String label;

  /// Which bezel to wear.
  final CupertinoDisclosureButtonStyle style;

  /// Whether the section this opens is open.
  final bool expanded;

  /// Called with the state the chevron moved to.
  final ValueChanged<bool>? onChanged;

  /// Whether the button can be pressed at all.
  final bool enabled;

  @override
  State<NativeCupertinoDisclosureButton> createState() =>
      _NativeCupertinoDisclosureButtonState();
}

class _NativeCupertinoDisclosureButtonState extends State<NativeCupertinoDisclosureButton>
    implements DisclosureButtonEvents {
  NativePropertyPush<DisclosureButtonProperties> _bind(String suffix) {
    DisclosureButtonEvents.setUp(this, messageChannelSuffix: suffix);
    return DisclosureButtonApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    DisclosureButtonEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onChanged(bool expanded) {
    widget.onChanged?.call(expanded);
  }

  @override
  Widget build(BuildContext context) {
    final DisclosureButtonProperties properties = DisclosureButtonProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      label: widget.label,
      style: switch (widget.style) {
        CupertinoDisclosureButtonStyle.plain => NativeDisclosureStyle.plain,
        CupertinoDisclosureButtonStyle.bezeled => NativeDisclosureStyle.bezeled,
      },
      expanded: widget.expanded,
      enabled: widget.enabled && widget.onChanged != null,
    );

    return NativeControlView<DisclosureButtonProperties>(
      control: CupertinoNativeControl.disclosureButton,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
