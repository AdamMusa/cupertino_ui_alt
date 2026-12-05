// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_path_control.dart';
/// @docImport '../native_backend.dart';
library;

import 'package:flutter/widgets.dart';

import '../cupertino_path_control.dart';
import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoPathControl] as a real `NSPathControl`.
///
/// Not a public widget: [CupertinoPathControl] builds it on macOS and composes
/// a row of components itself everywhere else. There is no `fallbackReason`
/// here, because there is nothing in this control's schema that `NSPathControl`
/// cannot express — every field is a property on the class, and the only gate
/// is the platform one [CupertinoNativeBackend.supportedControls] already
/// applies.
class NativeCupertinoPathControl extends StatefulWidget {
  /// Creates the native backing for a [CupertinoPathControl].
  const NativeCupertinoPathControl({
    super.key,
    required this.path,
    required this.placeholder,
    required this.style,
    required this.backgroundColor,
    required this.editable,
    required this.enabled,
    required this.onClicked,
    required this.onChanged,
  });

  /// The path the control shows. `NSPathControl.url`, built with
  /// `URL(fileURLWithPath:)` on the other side.
  final String? path;

  /// What the control shows when there is no path.
  /// `NSPathControl.placeholderString`.
  final String? placeholder;

  /// Whether the whole path is drawn or only its last component.
  /// `NSPathControl.pathStyle`.
  final CupertinoPathControlStyle style;

  /// The colour behind the components. `NSPathControl.backgroundColor`.
  ///
  /// Null leaves AppKit's own, which it picks per style.
  final Color? backgroundColor;

  /// Whether the user may put another path on the control.
  /// `NSPathControl.isEditable`.
  final bool editable;

  /// Whether the control can be used. `NSControl.isEnabled`.
  final bool enabled;

  /// Called with the component a click landed on.
  final CupertinoPathComponentCallback? onClicked;

  /// Called with the path the control moved to on its own.
  final ValueChanged<String>? onChanged;

  @override
  State<NativeCupertinoPathControl> createState() => _NativeCupertinoPathControlState();
}

class _NativeCupertinoPathControlState extends State<NativeCupertinoPathControl>
    implements PathControlEvents {
  NativePropertyPush<PathControlProperties> _bind(String suffix) {
    PathControlEvents.setUp(this, messageChannelSuffix: suffix);
    return PathControlApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    PathControlEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onClicked(int index, String path) {
    widget.onClicked?.call(index, path);
  }

  @override
  void onChanged(String path) {
    // The control has already moved — a drop, or the path the "Choose…" row's
    // open panel came back with. Report where it moved to; the parent decides
    // whether the change sticks, and the rebuild pushes the authoritative path
    // back down. A parent that ignores this leaves the control showing a path
    // this widget was never told about, which is why the native side keeps the
    // path it last displayed rather than trusting the push to be current.
    widget.onChanged?.call(path);
  }

  @override
  Widget build(BuildContext context) {
    final PathControlProperties properties = PathControlProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      path: widget.path,
      placeholder: widget.placeholder,
      pathStyle: switch (widget.style) {
        CupertinoPathControlStyle.standard => NativePathStyle.standard,
        CupertinoPathControlStyle.popUp => NativePathStyle.popUp,
      },
      backgroundColor: NativeCodec.encodeColor(widget.backgroundColor, context),
      editable: widget.editable,
      enabled: widget.enabled,
    );

    return NativeControlView<PathControlProperties>(
      control: CupertinoNativeControl.pathControl,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
