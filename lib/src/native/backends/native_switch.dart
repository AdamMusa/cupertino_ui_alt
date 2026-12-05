// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../../switch.dart';
library;

import 'package:flutter/widgets.dart';

import '../generated/cupertino_native.g.dart';
import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoSwitch] as a real `UISwitch` (iOS) or `NSSwitch`
/// (macOS).
///
/// This is not a public widget. [CupertinoSwitch] builds it in place of its own
/// painter when [CupertinoNativeBackend.shouldRenderNatively] says so, and
/// falls back to painting itself whenever [fallbackReason] returns non-null.
class NativeCupertinoSwitch extends StatefulWidget {
  /// Creates the native backing for a [CupertinoSwitch].
  const NativeCupertinoSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.size,
    this.activeTrackColor,
    this.inactiveTrackColor,
    this.thumbColor,
    this.focusNode,
    this.onFocusChange,
    this.autofocus = false,
  });

  /// Whether the switch is on.
  final bool value;

  /// Called when the user toggles the switch, with the value the control moved
  /// to. Null disables the control.
  final ValueChanged<bool>? onChanged;

  /// The box the switch must occupy.
  ///
  /// Passed in from [CupertinoSwitch] rather than hard-coded here so the native
  /// path keeps using upstream's metric. `UISwitch` and `NSSwitch` have smaller
  /// intrinsic sizes than this box, and centre themselves inside it, which is
  /// how the Flutter-painted version lays out too.
  final Size size;

  /// The track colour when on. Maps to `UISwitch.onTintColor`.
  final Color? activeTrackColor;

  /// The track colour when off. Maps to `UISwitch.tintColor`.
  final Color? inactiveTrackColor;

  /// The thumb colour. Maps to `UISwitch.thumbTintColor`.
  final Color? thumbColor;

  /// {@macro flutter.widgets.Focus.focusNode}
  final FocusNode? focusNode;

  /// Called when the switch gains or loses focus.
  final ValueChanged<bool>? onFocusChange;

  /// {@macro flutter.widgets.Focus.autofocus}
  final bool autofocus;

  /// Why this configuration cannot be rendered by a system switch, or null if
  /// it can.
  ///
  /// `UISwitch` exposes exactly three colours — on-track, off-track outline and
  /// thumb — and `NSSwitch` exposes none. Everything else a [CupertinoSwitch]
  /// can paint has no native equivalent, so rather than silently dropping the
  /// property, those instances keep the Flutter-painted implementation and look
  /// exactly as they do upstream.
  ///
  /// "`NSSwitch` exposes none" is the reason the last three arguments exist,
  /// and they are the *effective* colours rather than the caller's own: an app
  /// with `applyThemeToAll` set gets its `primaryColor` as the track colour
  /// without naming one, and that is just as lost on a Mac as an explicit one
  /// would be. Those three are the only reasons here that depend on the
  /// platform.
  static String? fallbackReason({
    required Object? thumbIcon,
    required Object? activeThumbImage,
    required Object? inactiveThumbImage,
    required Object? trackOutlineColor,
    required Object? trackOutlineWidth,
    required Color? inactiveThumbColor,
    required Color? onLabelColor,
    required Color? offLabelColor,
    required Color? focusColor,
    required Color? effectiveActiveTrackColor,
    required Color? effectiveInactiveTrackColor,
    required Color? effectiveThumbColor,
  }) {
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'thumbIcon has no UISwitch/NSSwitch equivalent': thumbIcon != null,
      'activeThumbImage has no UISwitch/NSSwitch equivalent': activeThumbImage != null,
      'inactiveThumbImage has no UISwitch/NSSwitch equivalent': inactiveThumbImage != null,
      'trackOutlineColor has no UISwitch/NSSwitch equivalent': trackOutlineColor != null,
      'trackOutlineWidth has no UISwitch/NSSwitch equivalent': trackOutlineWidth != null,
      // UISwitch has a single thumbTintColor for both states.
      'inactiveThumbColor has no UISwitch/NSSwitch equivalent': inactiveThumbColor != null,
      // The native on/off labels appear automatically when the accessibility
      // setting is on, but their colour is not settable.
      'onLabelColor has no UISwitch/NSSwitch equivalent': onLabelColor != null,
      'offLabelColor has no UISwitch/NSSwitch equivalent': offLabelColor != null,
      'focusColor has no UISwitch/NSSwitch equivalent': focusColor != null,
      // NSSwitch draws in the user's system accent colour and takes no colour
      // of its own -- there is no AppKit counterpart to onTintColor, tintColor
      // or thumbTintColor, and the macOS view reads none of the three. Which
      // is the correct macOS behaviour and most of the reason a native switch
      // is worth having there, but a caller who asked for a colour has to be
      // told no rather than ignored. UIKit has all three, so this is the one
      // group of reasons here that consults the platform, the way
      // NativeCupertinoStepper and the date picker do.
      'NSSwitch draws in the system accent colour and takes no colour of its own':
          CupertinoNativeBackend.isAppKit &&
          (effectiveActiveTrackColor != null ||
              effectiveInactiveTrackColor != null ||
              effectiveThumbColor != null),
    });
  }

  @override
  State<NativeCupertinoSwitch> createState() => _NativeCupertinoSwitchState();
}

class _NativeCupertinoSwitchState extends State<NativeCupertinoSwitch>
    implements SwitchEvents {
  bool _focused = false;

  NativePropertyPush<SwitchProperties> _bind(String suffix) {
    SwitchEvents.setUp(this, messageChannelSuffix: suffix);
    return SwitchApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    SwitchEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onChanged(bool value) {
    // The native control has already moved its own thumb. Report the value it
    // moved to; CupertinoSwitch's contract is that the parent decides whether
    // the change sticks, and the rebuild pushes the authoritative value back
    // down.
    widget.onChanged?.call(value);
  }

  void _handleFlutterFocusChange(bool focused) {
    if (_focused == focused) {
      return;
    }
    setState(() => _focused = focused);
    widget.onFocusChange?.call(focused);
  }

  @override
  Widget build(BuildContext context) {
    final SwitchProperties properties = SwitchProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      value: widget.value,
      enabled: widget.onChanged != null,
      focused: _focused,
      activeTrackColor: NativeCodec.encodeColor(widget.activeTrackColor, context),
      inactiveTrackColor: NativeCodec.encodeColor(widget.inactiveTrackColor, context),
      thumbColor: NativeCodec.encodeColor(widget.thumbColor, context),
    );

    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      canRequestFocus: widget.onChanged != null,
      onFocusChange: _handleFlutterFocusChange,
      child: Semantics(
        toggled: widget.value,
        enabled: widget.onChanged != null,
        child: SizedBox.fromSize(
          size: widget.size,
          child: NativeControlView<SwitchProperties>(
            control: CupertinoNativeControl.switchControl,
            properties: properties,
            bind: _bind,
            unbind: _unbind,
          ),
        ),
      ),
    );
  }
}
