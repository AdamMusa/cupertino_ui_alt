// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_web_view.dart';
library;

import 'package:flutter/widgets.dart';

import '../cupertino_web_view.dart';
import '../generated/cupertino_native.g.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_view.dart';

/// Embeds the real `WKWebView` behind a [CupertinoWebView].
///
/// Not a public widget: [CupertinoWebView] builds it on iOS and macOS and
/// shows a placeholder everywhere else.
///
/// There is no `fallbackReason` here and nothing for one to say, but for a
/// different reason than elsewhere in the package. For a control, a fallback
/// reason names a configuration the system class cannot express, and the
/// Flutter-painted form takes over. Here there is no form to take over with,
/// so the only answer to a configuration `WKWebView` could not express would
/// be the placeholder — which is to say, nothing. Every field of
/// `WebViewProperties` does land on the real class, with one documented
/// exception: `scrollEnabled` has no `scrollView` to reach on macOS and is
/// ignored there.
///
/// ## The one piece of plumbing that is not a property
///
/// [onApiChanged] hands the live platform view's host API up to
/// [CupertinoWebView], which gives it to the [CupertinoWebViewController] the
/// caller is holding, and hands up null when the view goes away. The
/// controller's methods — `evaluateJavaScript`, `goBack`, `reload` — are not
/// properties and cannot travel down through a rebuild, so this is the channel
/// they travel on. A web view with no controller simply never has it used.
class NativeCupertinoWebView extends StatefulWidget {
  /// Creates the native backing for a [CupertinoWebView].
  const NativeCupertinoWebView({
    super.key,
    required this.contentKind,
    required this.content,
    required this.baseUrl,
    required this.allowsBackForwardGestures,
    required this.scrollEnabled,
    required this.opaque,
    required this.onApiChanged,
    required this.onNavigationStarted,
    required this.onNavigationFinished,
    required this.onNavigationFailed,
    required this.onProgress,
    required this.onHistoryChanged,
  });

  /// Which of `load(URLRequest)` and `loadHTMLString(_:baseURL:)` [content] is
  /// for.
  final NativeWebContentKind contentKind;

  /// The URL to load, or the HTML to render.
  final String? content;

  /// The origin an HTML string is rendered against, or null for none. Unread
  /// when [contentKind] is [NativeWebContentKind.url].
  final String? baseUrl;

  /// `WKWebView.allowsBackForwardNavigationGestures`.
  final bool allowsBackForwardGestures;

  /// `WKWebView.scrollView.isScrollEnabled`, on iOS. Ignored on macOS.
  final bool scrollEnabled;

  /// Whether the view draws its own background.
  final bool opaque;

  /// Receives the live platform view's host API, and null when it goes away.
  final ValueChanged<WebViewApi?> onApiChanged;

  /// Called when a navigation starts.
  final ValueChanged<String>? onNavigationStarted;

  /// Called when a navigation finishes.
  final CupertinoWebNavigationFinishedCallback? onNavigationFinished;

  /// Called when a navigation fails, cancellations excepted.
  final CupertinoWebNavigationFailedCallback? onNavigationFailed;

  /// Called as `estimatedProgress` moves.
  final ValueChanged<double>? onProgress;

  /// Called when going back or forward starts or stops being possible.
  final CupertinoWebHistoryChangedCallback? onHistoryChanged;

  @override
  State<NativeCupertinoWebView> createState() => _NativeCupertinoWebViewState();
}

class _NativeCupertinoWebViewState extends State<NativeCupertinoWebView>
    implements WebViewEvents {
  NativePropertyPush<WebViewProperties> _bind(String suffix) {
    WebViewEvents.setUp(this, messageChannelSuffix: suffix);
    final WebViewApi api = WebViewApi(messageChannelSuffix: suffix);
    widget.onApiChanged(api);
    return api.setProperties;
  }

  void _unbind(String suffix) {
    WebViewEvents.setUp(null, messageChannelSuffix: suffix);
    // The channel this api was bound to no longer has anything listening on
    // the other end, so a controller still holding it has to be told. Called
    // from NativeControlView's dispose as well as on a control swap, which is
    // why it is only ever a field write on the other side and never a
    // setState.
    widget.onApiChanged(null);
  }

  @override
  void onNavigationStarted(String url) {
    widget.onNavigationStarted?.call(url);
  }

  @override
  void onNavigationFinished(String url, String? title) {
    widget.onNavigationFinished?.call(url, title);
  }

  @override
  void onNavigationFailed(String url, String description) {
    widget.onNavigationFailed?.call(url, description);
  }

  @override
  void onProgress(double progress) {
    widget.onProgress?.call(progress);
  }

  @override
  void onHistoryChanged(bool canGoBack, bool canGoForward) {
    widget.onHistoryChanged?.call(canGoBack, canGoForward);
  }

  @override
  Widget build(BuildContext context) {
    final WebViewProperties properties = WebViewProperties(
      // Measured: the brightness put on the view reaches the page, so a page
      // that respects prefers-color-scheme follows the app's appearance. See
      // CupertinoWebView's class documentation.
      theme: NativeCodec.theme(context),
      // Carried because the struct has the field and the native side applies
      // it, not because it does anything to the page: a page's reading
      // direction is its own `dir` and its own CSS. Also measured.
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      contentKind: widget.contentKind,
      content: widget.content,
      baseUrl: widget.baseUrl,
      allowsBackForwardGestures: widget.allowsBackForwardGestures,
      scrollEnabled: widget.scrollEnabled,
      opaque: widget.opaque,
    );

    return NativeControlView<WebViewProperties>(
      control: CupertinoNativeControl.webView,
      properties: properties,
      bind: _bind,
      unbind: _unbind,
    );
  }
}
