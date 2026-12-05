// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'native_control.dart';

/// Signature for an event sent up from a native control.
typedef NativeControlEventCallback = void Function(String event, Object? arguments);

/// Embeds the real system control backing [control] and keeps its properties
/// in step with the Flutter widget that owns it.
///
/// The control is created with [properties] as its creation parameters. On
/// every rebuild the new [properties] are diffed against the ones the native
/// side already has, and only the entries that actually changed are sent over
/// the per-instance channel. That matters because these pushes happen on every
/// animation frame for a dragged slider.
///
/// Events travel the other way on the same channel and arrive at [onEvent].
///
/// This widget renders nothing of its own: it is purely the platform-view
/// embedder, and it takes whatever size its parent gives it. Callers are
/// responsible for constraining it to the metrics the Flutter-painted
/// implementation would have used, so that swapping to a native backend never
/// changes layout. See `native_metrics.dart`.
class NativeControlView extends StatefulWidget {
  /// Creates an embedder for [control].
  const NativeControlView({
    super.key,
    required this.control,
    required this.properties,
    this.onEvent,
    this.onCreated,
    this.hitTestBehavior = PlatformViewHitTestBehavior.opaque,
    this.semanticsLabel,
  });

  /// Which control to embed. Its [CupertinoNativeControl.viewType] is the
  /// platform-view type the plugin registered on the native side.
  final CupertinoNativeControl control;

  /// The control's properties, as a map the standard message codec can encode.
  ///
  /// Colours are `int` ARGB values and enums are sent as their `index` or as a
  /// stable string name; see each backend widget for the exact contract.
  final Map<String, Object?> properties;

  /// Called when the native control reports a change or an interaction.
  final NativeControlEventCallback? onEvent;

  /// Called once the native view exists, with a channel for anything that is
  /// not a property push — for example asking a text field to take focus.
  final void Function(MethodChannel channel)? onCreated;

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

  @override
  State<NativeControlView> createState() => _NativeControlViewState();
}

class _NativeControlViewState extends State<NativeControlView> {
  MethodChannel? _channel;
  late Map<String, Object?> _pushedProperties = Map<String, Object?>.of(widget.properties);

  @override
  void didUpdateWidget(NativeControlView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.control != oldWidget.control) {
      // A different control means a different platform view, which the keyed
      // rebuild below recreates from scratch.
      _channel = null;
      _pushedProperties = Map<String, Object?>.of(widget.properties);
      return;
    }
    _pushChangedProperties();
  }

  void _pushChangedProperties() {
    final MethodChannel? channel = _channel;
    if (channel == null) {
      // Not created yet. The pending values are already in widget.properties
      // and will go down as creation parameters.
      _pushedProperties = Map<String, Object?>.of(widget.properties);
      return;
    }
    Map<String, Object?>? changed;
    for (final MapEntry<String, Object?> entry in widget.properties.entries) {
      if (!_valuesEqual(_pushedProperties[entry.key], entry.value)) {
        (changed ??= <String, Object?>{})[entry.key] = entry.value;
      }
    }
    // Properties that disappeared must be cleared, or the native side keeps
    // showing a stale value (a placeholder that was removed, say).
    for (final String key in _pushedProperties.keys) {
      if (!widget.properties.containsKey(key)) {
        (changed ??= <String, Object?>{})[key] = null;
      }
    }
    if (changed == null) {
      return;
    }
    _pushedProperties = Map<String, Object?>.of(widget.properties);
    channel.invokeMethod<void>('setProperties', changed);
  }

  static bool _valuesEqual(Object? a, Object? b) {
    if (a is List && b is List) {
      return listEquals<Object?>(a, b);
    }
    if (a is Map && b is Map) {
      return mapEquals<Object?, Object?>(a, b);
    }
    return a == b;
  }

  void _onPlatformViewCreated(int id) {
    final MethodChannel channel = MethodChannel('${widget.control.viewType}/$id');
    channel.setMethodCallHandler(_handleNativeCall);
    _channel = channel;
    widget.onCreated?.call(channel);
    // The widget may have rebuilt between creation being requested and the
    // native view existing, so reconcile once now.
    _pushChangedProperties();
  }

  Future<Object?> _handleNativeCall(MethodCall call) async {
    widget.onEvent?.call(call.method, call.arguments);
    return null;
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget view;
    if (Platform.isIOS) {
      view = UiKitView(
        viewType: widget.control.viewType,
        creationParams: widget.properties,
        creationParamsCodec: const StandardMessageCodec(),
        hitTestBehavior: widget.hitTestBehavior,
        onPlatformViewCreated: _onPlatformViewCreated,
      );
    } else if (Platform.isMacOS) {
      view = AppKitView(
        viewType: widget.control.viewType,
        creationParams: widget.properties,
        creationParamsCodec: const StandardMessageCodec(),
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
