import 'dart:io';

import 'package:flutter/widgets.dart';

/// Embeds the native control registered under [viewType] by this plugin's
/// iOS/macOS side (UiKitView on iOS, AppKitView on macOS), and hands back a
/// per-instance [MethodChannel] for pushing property updates down and
/// receiving events back up.
class NativeControlView extends StatelessWidget {
  const NativeControlView({
    super.key,
    required this.viewType,
    required this.creationParams,
    required this.onPlatformViewCreated,
    this.hitTestBehavior = PlatformViewHitTestBehavior.opaque,
  });

  final String viewType;
  final Map<String, dynamic> creationParams;
  final void Function(MethodChannel channel) onPlatformViewCreated;
  final PlatformViewHitTestBehavior hitTestBehavior;

  @override
  Widget build(BuildContext context) {
    const codec = StandardMessageCodec();

    if (Platform.isIOS) {
      return UiKitView(
        viewType: viewType,
        creationParams: creationParams,
        creationParamsCodec: codec,
        hitTestBehavior: hitTestBehavior,
        onPlatformViewCreated: (id) => _onCreated(id),
      );
    }
    if (Platform.isMacOS) {
      return AppKitView(
        viewType: viewType,
        creationParams: creationParams,
        creationParamsCodec: codec,
        hitTestBehavior: hitTestBehavior,
        onPlatformViewCreated: (id) => _onCreated(id),
      );
    }
    throw UnsupportedError(
      'cupertino_ui_alt only supports iOS and macOS (native Swift backend).',
    );
  }

  void _onCreated(int id) {
    onPlatformViewCreated(MethodChannel('$viewType/$id'));
  }
}
