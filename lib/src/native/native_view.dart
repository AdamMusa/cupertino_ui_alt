// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'generated/cupertino_native.g.dart';
library;

import 'dart:io' show Platform;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'generated/cupertino_native.g.dart';
import 'native_control.dart';

/// Pushes a control's whole property struct to the native side.
///
/// This is the generated `setProperties` of one control's `@HostApi`, already
/// bound to one platform view.
typedef NativePropertyPush<P extends Object> = Future<void> Function(P properties);

/// Binds a control's typed channels to the platform view identified by
/// [suffix], and returns the function that pushes properties to it.
///
/// Implementations create the generated host API with
/// `messageChannelSuffix: suffix` and register themselves as the receiver of
/// the generated `@FlutterApi` under the same suffix:
///
/// ```dart
/// NativePropertyPush<SwitchProperties> _bind(String suffix) {
///   SwitchEvents.setUp(this, messageChannelSuffix: suffix);
///   return SwitchApi(messageChannelSuffix: suffix).setProperties;
/// }
/// ```
typedef NativeChannelBind<P extends Object> = NativePropertyPush<P> Function(String suffix);

/// Releases what [NativeChannelBind] registered for [suffix].
typedef NativeChannelUnbind = void Function(String suffix);

/// Embeds the real system control backing [control] and keeps its properties
/// in step with the Flutter widget that owns it.
///
/// The control is created with [properties] as its creation parameters, so the
/// system control is configured before it is first composited — there is no
/// frame in which it shows a default it was never asked for.
///
/// On every rebuild the new [properties] are compared against the struct the
/// native side already has, using the `==` Pigeon generates over the whole
/// struct, and pushed only if something moved. That comparison matters: these
/// pushes happen on every animation frame for a dragged slider.
///
/// ## Why this is generic
///
/// [P] is the control's generated properties struct — [SwitchProperties],
/// [TextFieldProperties], and so on. Before the channel was typed this widget
/// took a `Map<String, Object?>` and the native side read it back out by
/// string key, which is the arrangement that let the two sides disagree
/// silently. Now the struct this widget carries is the struct the native side
/// receives, the codec is the one Pigeon generated for it, and a control that
/// sent the wrong struct would not compile.
///
/// Events travel the other way through the control's generated `@FlutterApi`,
/// which [bind] registers. They are typed too: a switch's `onChanged` takes a
/// `bool`, not an `Object?` that has to be pattern-matched.
///
/// This widget renders nothing of its own: it is purely the platform-view
/// embedder, and it takes whatever size its parent gives it. Callers are
/// responsible for constraining it to the metrics the Flutter-painted
/// implementation would have used, so that swapping to a native backend never
/// changes layout. See `native_metrics.dart`.
class NativeControlView<P extends Object> extends StatefulWidget {
  /// Creates an embedder for [control].
  const NativeControlView({
    super.key,
    required this.control,
    required this.properties,
    required this.bind,
    required this.unbind,
    this.hitTestBehavior = PlatformViewHitTestBehavior.opaque,
    this.semanticsLabel,
  });

  /// Which control to embed. Its [CupertinoNativeControl.viewType] is the
  /// platform-view type the plugin registered on the native side.
  final CupertinoNativeControl control;

  /// The control's whole configuration.
  ///
  /// Every field is nullable and null means "this widget has no value here",
  /// which the native side answers by leaving the system default alone. See
  /// `pigeons/cupertino_native.dart` for why.
  final P properties;

  /// Binds the typed channels once the native view exists.
  final NativeChannelBind<P> bind;

  /// Releases those channels when this widget leaves the tree.
  final NativeChannelUnbind unbind;

  /// How the embedded view takes part in hit testing.
  ///
  /// Defaults to [PlatformViewHitTestBehavior.opaque] so the system control
  /// receives touches and runs its own gesture handling, which is the point of
  /// rendering natively.
  final PlatformViewHitTestBehavior hitTestBehavior;

  /// An accessibility label for the embedded view.
  ///
  /// Native controls publish their own accessibility tree, which is normally
  /// what you want. This is here for the cases where the Flutter widget knows a
  /// better label than the control does.
  final String? semanticsLabel;

  /// The codec that encodes every properties struct, nested class and enum in
  /// the generated schema.
  ///
  /// Pigeon emits one codec per schema file and hangs an identical reference
  /// off each generated API, so taking it from [SwitchApi] is not a switch-
  /// specific choice; it is the only codec there is.
  static const MessageCodec<Object?> codec = SwitchApi.pigeonChannelCodec;

  @override
  State<NativeControlView<P>> createState() => _NativeControlViewState<P>();
}

class _NativeControlViewState<P extends Object> extends State<NativeControlView<P>> {
  /// The push function for the live platform view, or null before it exists.
  NativePropertyPush<P>? _push;

  /// The platform view id, as the channel suffix it is used as.
  String? _suffix;

  /// The struct the native side has. Starts as the creation parameters, which
  /// the factory applies before the view is first composited.
  late P _pushed = widget.properties;

  @override
  void didUpdateWidget(NativeControlView<P> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.control != oldWidget.control) {
      // A different control means a different platform view, which the rebuild
      // below recreates from scratch; the old one's channels go with it.
      _unbind();
      _pushed = widget.properties;
      return;
    }
    _pushIfChanged();
  }

  void _pushIfChanged() {
    final NativePropertyPush<P>? push = _push;
    if (push == null) {
      // Not created yet. These values go down as creation parameters.
      _pushed = widget.properties;
      return;
    }
    // Pigeon generates a deep `==` over the struct, so this is one comparison
    // over everything the control has, nested segment lists included.
    if (widget.properties == _pushed) {
      return;
    }
    _pushed = widget.properties;
    push(widget.properties);
  }

  void _onPlatformViewCreated(int id) {
    final String suffix = '$id';
    _suffix = suffix;
    _push = widget.bind(suffix);
    // The widget may have rebuilt between creation being requested and the
    // native view existing, so reconcile once now.
    _pushIfChanged();
  }

  void _unbind() {
    if (_suffix case final String suffix) {
      widget.unbind(suffix);
    }
    _suffix = null;
    _push = null;
  }

  @override
  void dispose() {
    _unbind();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget view;
    if (Platform.isIOS) {
      view = UiKitView(
        viewType: widget.control.viewType,
        creationParams: widget.properties,
        creationParamsCodec: NativeControlView.codec,
        hitTestBehavior: widget.hitTestBehavior,
        onPlatformViewCreated: _onPlatformViewCreated,
      );
    } else if (Platform.isMacOS) {
      view = AppKitView(
        viewType: widget.control.viewType,
        creationParams: widget.properties,
        creationParamsCodec: NativeControlView.codec,
        hitTestBehavior: widget.hitTestBehavior,
        onPlatformViewCreated: _onPlatformViewCreated,
      );
    } else {
      // Unreachable: CupertinoNativeBackend.shouldRenderNatively gates every
      // call site on the platform. Kept as a loud failure rather than a
      // silently blank view if a new call site forgets the gate.
      throw FlutterError(
        'NativeControlView was built on ${Platform.operatingSystem}, which has '
        'no native Cupertino backend.\n'
        'Gate the widget on CupertinoNativeBackend.shouldRenderNatively before '
        'building it, which falls back to the Flutter-painted implementation.',
      );
    }
    if (widget.semanticsLabel case final String label) {
      view = Semantics(label: label, container: true, child: view);
    }
    return view;
  }
}
