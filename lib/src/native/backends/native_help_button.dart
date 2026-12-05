// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_help_button.dart';
library;

import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoHelpButton] as a real `NSButton` at
/// `NSBezelStyleHelpButton`.
///
/// Not a public widget: [CupertinoHelpButton] builds it on macOS and draws the
/// circle itself everywhere else.
///
/// There is no `fallbackReason`, and nothing for one to say: the widget has
/// three properties and every one of them lands on a real `NSButton`. A
/// non-macOS platform gets the painted circle because
/// `CupertinoNativeBackend.shouldRenderNatively` already answers false for
/// [CupertinoNativeControl.helpButton] there.
class NativeCupertinoHelpButton extends StatefulWidget {
  /// Creates the native backing for a [CupertinoHelpButton].
  const NativeCupertinoHelpButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.enabled,
  });

  /// What the button announces itself as.
  final String label;

  /// Called when the button is pressed.
  final VoidCallback? onPressed;

  /// Whether the button can be pressed at all.
  final bool enabled;

  @override
  State<NativeCupertinoHelpButton> createState() => _NativeCupertinoHelpButtonState();
}

class _NativeCupertinoHelpButtonState extends State<NativeCupertinoHelpButton>
    implements HelpButtonEvents {
  NativePropertyPush<HelpButtonProperties> _bind(String suffix) {
    HelpButtonEvents.setUp(this, messageChannelSuffix: suffix);
    return HelpButtonApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    HelpButtonEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onPressed() {
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final HelpButtonProperties properties = HelpButtonProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      label: widget.label,
      // A button with no callback is a disabled button, which is this
      // package's rule everywhere a system control has `isEnabled` and the
      // Flutter widget says what it does with a null callback.
      enabled: widget.enabled && widget.onPressed != null,
    );

    return NativeControlView<HelpButtonProperties>(
      control: CupertinoNativeControl.helpButton,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
