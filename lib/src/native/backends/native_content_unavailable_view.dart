// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_content_unavailable_view.dart';
library;

import 'package:flutter/widgets.dart';

import '../cupertino_content_unavailable_view.dart';
import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoContentUnavailableView] as a real
/// `UIContentUnavailableView`.
///
/// Not a public widget: [CupertinoContentUnavailableView] builds it on iOS 17
/// and later, and paints its own empty state everywhere else — AppKit has no
/// counterpart to embed, and nothing older than iOS 17 does either.
///
/// There is no `fallbackReason` here, and nothing for one to say: every field
/// of `ContentUnavailableProperties` lands on
/// `UIContentUnavailableConfiguration` or on the view itself, so this view
/// only ever falls back on platform, OS version or test mode — never on
/// configuration.
class NativeCupertinoContentUnavailableView extends StatefulWidget {
  /// Creates the native backing for a [CupertinoContentUnavailableView].
  const NativeCupertinoContentUnavailableView({
    super.key,
    required this.preset,
    required this.symbol,
    required this.text,
    required this.secondaryText,
    required this.actionLabel,
    required this.onAction,
    required this.secondaryActionLabel,
    required this.onSecondaryAction,
    required this.alignment,
    required this.scrollEnabled,
  });

  /// Which `UIContentUnavailableConfiguration` factory the native side starts
  /// from.
  final NativeContentUnavailablePreset preset;

  /// The SF Symbol for the image, or null to keep the one the factory carries.
  final String? symbol;

  /// The primary text, or null to keep the factory's — which for
  /// [NativeContentUnavailablePreset.search] is the system's own localised
  /// "No Results".
  final String? text;

  /// The secondary text. `UIContentUnavailableConfiguration.secondaryText`.
  final String? secondaryText;

  /// The action button's title, or null for no action button.
  final String? actionLabel;

  /// Called when the action button is pressed.
  final VoidCallback? onAction;

  /// The secondary button's title, or null for no secondary button.
  final String? secondaryActionLabel;

  /// Called when the secondary button is pressed.
  final VoidCallback? onSecondaryAction;

  /// Where the content sits, or null to keep the factory's alignment.
  final CupertinoContentUnavailableAlignment? alignment;

  /// Whether the content scrolls when it does not fit.
  /// `UIContentUnavailableView.scrollEnabled`.
  final bool scrollEnabled;

  @override
  State<NativeCupertinoContentUnavailableView> createState() =>
      _NativeCupertinoContentUnavailableViewState();
}

class _NativeCupertinoContentUnavailableViewState
    extends State<NativeCupertinoContentUnavailableView>
    implements ContentUnavailableEvents {
  NativePropertyPush<ContentUnavailableProperties> _bind(String suffix) {
    ContentUnavailableEvents.setUp(this, messageChannelSuffix: suffix);
    return ContentUnavailableApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    ContentUnavailableEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onButtonPressed() {
    widget.onAction?.call();
  }

  @override
  void onSecondaryButtonPressed() {
    widget.onSecondaryAction?.call();
  }

  @override
  Widget build(BuildContext context) {
    final ContentUnavailableProperties properties = ContentUnavailableProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      preset: widget.preset,
      symbol: widget.symbol,
      text: widget.text,
      secondaryText: widget.secondaryText,
      buttonTitle: widget.actionLabel,
      secondaryButtonTitle: widget.secondaryActionLabel,
      alignment: switch (widget.alignment) {
        CupertinoContentUnavailableAlignment.center => NativeContentUnavailableAlignment.center,
        CupertinoContentUnavailableAlignment.natural => NativeContentUnavailableAlignment.natural,
        null => null,
      },
      scrollEnabled: widget.scrollEnabled,
    );

    return NativeControlView<ContentUnavailableProperties>(
      control: CupertinoNativeControl.contentUnavailableView,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
