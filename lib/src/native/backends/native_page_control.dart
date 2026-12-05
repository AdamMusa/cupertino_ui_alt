// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_page_control.dart';
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../cupertino_page_control.dart';
import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Renders a [CupertinoPageControl] as a real `UIPageControl`.
///
/// Not a public widget: [CupertinoPageControl] builds it on iOS and paints its
/// own dots everywhere else, AppKit having no page control to embed.
class NativeCupertinoPageControl extends StatefulWidget {
  /// Creates the native backing for a [CupertinoPageControl].
  const NativeCupertinoPageControl({
    super.key,
    required this.count,
    required this.page,
    required this.onPageChanged,
    required this.dotColor,
    required this.currentDotColor,
    required this.hidesForSinglePage,
    required this.backgroundStyle,
    required this.allowsContinuousInteraction,
  });

  /// How many dots there are. `UIPageControl.numberOfPages`.
  final int count;

  /// Which dot is the current page. `UIPageControl.currentPage`.
  final int page;

  /// Called with the page the control moved to. Null disables the control.
  final ValueChanged<int>? onPageChanged;

  /// The colour of the other dots. `UIPageControl.pageIndicatorTintColor`.
  final Color? dotColor;

  /// The current dot's colour.
  /// `UIPageControl.currentPageIndicatorTintColor`.
  final Color? currentDotColor;

  /// Whether one page draws no dots. `UIPageControl.hidesForSinglePage`.
  final bool hidesForSinglePage;

  /// When the background behind the dots is drawn.
  /// `UIPageControl.backgroundStyle`.
  final CupertinoPageControlBackgroundStyle backgroundStyle;

  /// Whether a drag scrubs through the pages.
  /// `UIPageControl.allowsContinuousInteraction`.
  final bool allowsContinuousInteraction;

  @override
  State<NativeCupertinoPageControl> createState() => _NativeCupertinoPageControlState();
}

class _NativeCupertinoPageControlState extends State<NativeCupertinoPageControl>
    implements PageControlEvents {
  NativePropertyPush<PageControlProperties> _bind(String suffix) {
    PageControlEvents.setUp(this, messageChannelSuffix: suffix);
    return PageControlApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    PageControlEvents.setUp(null, messageChannelSuffix: suffix);
  }

  @override
  void onPageChanged(int page) {
    // UIKit has already moved its own dot, and pinned the value into
    // 0..numberOfPages-1 on the way. Report it; the parent decides whether the
    // page it names is the page that gets shown, and the rebuild pushes the
    // authoritative value back down.
    widget.onPageChanged?.call(page);
  }

  @override
  Widget build(BuildContext context) {
    final PageControlProperties properties = PageControlProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      numberOfPages: widget.count,
      currentPage: widget.page,
      hidesForSinglePage: widget.hidesForSinglePage,
      allowsContinuousInteraction: widget.allowsContinuousInteraction,
      backgroundStyle: switch (widget.backgroundStyle) {
        CupertinoPageControlBackgroundStyle.automatic =>
          NativePageControlBackgroundStyle.automatic,
        CupertinoPageControlBackgroundStyle.prominent =>
          NativePageControlBackgroundStyle.prominent,
        CupertinoPageControlBackgroundStyle.minimal =>
          NativePageControlBackgroundStyle.minimal,
      },
      pageIndicatorColor: NativeCodec.encodeColor(widget.dotColor, context),
      currentPageIndicatorColor: NativeCodec.encodeColor(widget.currentDotColor, context),
      enabled: widget.onPageChanged != null,
    );

    return NativeControlView<PageControlProperties>(
      control: CupertinoNativeControl.pageControl,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
      // A page control with nothing listening is an indicator, and an
      // indicator sits over or under the thing it reports on — usually a
      // PageView. `UIPageControl.isEnabled` already stops UIKit from tracking
      // the touch, so an opaque platform view would only swallow a swipe that
      // was meant for the pages.
      hitTestBehavior: widget.onPageChanged == null
          ? PlatformViewHitTestBehavior.transparent
          : PlatformViewHitTestBehavior.opaque,
    );
  }
}
