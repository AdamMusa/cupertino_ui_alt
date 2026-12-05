// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'package:flutter/services.dart';
///
/// @docImport '../page_scaffold.dart';
/// @docImport '../route.dart';
/// @docImport '../theme.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../icons.dart';
import 'backends/native_web_view.dart';
import 'cupertino_content_unavailable_view.dart';
import 'generated/cupertino_native.g.dart';
import 'native_backend.dart';
import 'native_control.dart';

/// Called when a navigation finishes, with the page's own title.
///
/// [title] is `WKWebView.title` at the moment `didFinish` arrives, which is
/// measurably not the same thing as the page's final title: a page whose
/// `<head>` carries `<title>Probe Title</title>` reports an empty string here,
/// and had the real title by the next time it was sampled 300ms later, because
/// WebKit publishes `title` after it calls the delegate. Use it as a hint
/// rather than as the page's name —
/// `document.title` through
/// [CupertinoWebViewController.evaluateJavaScript] is the authority.
typedef CupertinoWebNavigationFinishedCallback = void Function(String url, String? title);

/// Called when a navigation fails, with the system's own message for it.
///
/// [description] is `error.localizedDescription`, so it arrives already in the
/// user's language — "A server with the specified hostname could not be found."
/// for a host that does not resolve. [url] is the URL that failed, which is
/// not always the URL the view is now pointing at; see
/// [CupertinoWebView.onNavigationFailed].
typedef CupertinoWebNavigationFailedCallback = void Function(String url, String description);

/// Called when going back or forward would start doing, or stop doing,
/// something.
typedef CupertinoWebHistoryChangedCallback = void Function(bool canGoBack, bool canGoForward);

/// Drives one [CupertinoWebView]: runs script in it, moves it through its
/// history, reloads it and stops it.
///
/// The widget's properties say what to show; this says what to *do*, which is
/// not something a rebuild can express. Create one, hold it in your
/// [State], hand it to the widget, and call it:
///
/// ```dart
/// final CupertinoWebViewController _web = CupertinoWebViewController();
/// // ...
/// CupertinoWebView(url: Uri.parse('https://flutter.dev'), controller: _web)
/// // ...
/// await _web.reload();
/// ```
///
/// There is nothing to dispose: the controller holds a reference to the live
/// platform view's channel and the widget drops it when the view goes away.
/// One controller drives one web view at a time; handing the same controller
/// to two of them at once asserts.
///
/// ## Before the view exists, and where there is none
///
/// A controller is *attached* only while its [CupertinoWebView] has a live
/// `WKWebView` behind it. It is detached before the platform view is created,
/// after it is disposed, and for the whole life of a widget that fell back to
/// the placeholder — under `flutter test`, on Android, on the web, or inside a
/// [CupertinoNativeRendering] scope set to
/// [CupertinoNativeRenderingMode.never]. [isAttached] says which.
///
/// Detached, [goBack] and [goForward] answer false, and [reload] and
/// [stopLoading] do nothing: "there was nowhere to go" and "nothing was
/// reloaded" are true answers, and throwing would make every caller guard a
/// call whose result they were already given. [evaluateJavaScript] is the
/// exception and throws a [StateError], because its answer is a value: null
/// would be indistinguishable from a script that ran and evaluated to nothing.
class CupertinoWebViewController {
  /// Creates a controller for a [CupertinoWebView].
  CupertinoWebViewController();

  /// The live platform view's host API, or null while nothing is attached.
  WebViewApi? _api;

  /// Whether a real `WKWebView` is behind this controller right now.
  bool get isAttached => _api != null;

  /// Takes over from whatever was attached, if anything.
  void _attach(WebViewApi api) {
    _api = api;
  }

  void _detach() {
    _api = null;
  }

  /// Runs [javaScript] in the page and answers its result as a string.
  ///
  /// `WKWebView.evaluateJavaScript` answers `Any?`, so something has to be
  /// decided about each shape it can hand back. Measured on macOS 27.0.1, and
  /// this is what the native side does with each:
  ///
  /// | The script evaluates to | What arrives here |
  /// |---|---|
  /// | a string | that string |
  /// | a number (`__NSCFNumber`) | its decimal text — `2`, `1.5` |
  /// | `true` / `false` (`__NSCFBoolean`) | `'true'` / `'false'` |
  /// | an object or an array | its JSON text, where WebKit's value will serialise |
  /// | `null` (`NSNull`) | null |
  /// | `undefined`, `void 0`, or a statement with no value | null |
  ///
  /// The boolean row is the one that needed care: a JS `true` arrives as an
  /// `__NSCFBoolean`, whose `NSNumber.stringValue` is `1`, so the obvious
  /// conversion would hand you `'1'` for `true` and `'1'` for `1`.
  ///
  /// **`JSON.stringify` in the script when you mean to parse the answer.** The
  /// object and array row is a convenience, not a contract: it works through
  /// `JSONSerialization`, and a value WebKit bridges to something outside
  /// JSON's vocabulary falls back to an Objective-C description that is of no
  /// use to Dart. A script that stringifies its own result is the only form
  /// that is guaranteed, and the script is the thing that knows the shape.
  ///
  /// An error is not a null result. A script that throws, or that does not
  /// parse, completes with a [PlatformException] whose `message` is the
  /// JavaScript exception the page produced — `Error: boom`,
  /// `SyntaxError: Unexpected end of script`. (WebKit's own
  /// `localizedDescription` for all of them is the generic "A JavaScript
  /// exception occurred"; the native side digs the real message out of the
  /// error's `userInfo`.)
  ///
  /// Throws a [StateError] if no `WKWebView` is attached. See [isAttached].
  Future<String?> evaluateJavaScript(String javaScript) {
    final WebViewApi? api = _api;
    if (api == null) {
      throw StateError(
        'CupertinoWebViewController.evaluateJavaScript was called with no web '
        'view attached.\n'
        'There is no page to run the script in, and a null result would be '
        'indistinguishable from a script that evaluated to nothing. Check '
        'isAttached first, which is false before the platform view is created '
        'and wherever CupertinoWebView fell back to its placeholder.',
      );
    }
    return api.evaluateJavaScript(javaScript);
  }

  /// Goes back one entry, and answers whether there was one.
  ///
  /// Only a load from a URL puts an entry in `WKBackForwardList`: two
  /// `loadHTMLString` loads in a row leave `canGoBack` false and the list
  /// empty, measured on macOS 27.0.1. So a [CupertinoWebView.html] has no
  /// history to move through until the page itself navigates somewhere.
  Future<bool> goBack() async {
    return await _api?.goBack() ?? false;
  }

  /// Goes forward one entry, and answers whether there was one.
  Future<bool> goForward() async {
    return await _api?.goForward() ?? false;
  }

  /// Loads the current page again.
  ///
  /// This is the only thing that reloads: a rebuild that pushes the same
  /// content down does not, on purpose, because a reload throws away the
  /// user's scroll position and any form they had half filled in.
  Future<void> reload() async {
    await _api?.reload();
  }

  /// Stops whatever is loading now.
  ///
  /// The load that was in flight is reported to WebKit as `NSURLErrorCancelled`
  /// and this package does not pass that on as a failure: see
  /// [CupertinoWebView.onNavigationFailed]. Note that
  /// [CupertinoWebView.onProgress] still reaches 1.0 for a stopped load —
  /// measured — so progress is not a signal that anything arrived.
  Future<void> stopLoading() async {
    await _api?.stopLoading();
  }
}

/// A web page, rendered by the system's own `WKWebView` on iOS and macOS.
///
/// ```dart
/// SizedBox(
///   height: 320,
///   child: CupertinoWebView(url: Uri.parse('https://flutter.dev')),
/// )
/// ```
///
/// ## Reach for `webview_flutter` instead when
///
/// This widget is deliberately small, and the scope below is the whole of it.
/// It exists so an app already on this package can drop a page into a screen
/// without taking another dependency — **not** as a competitor to
/// [`webview_flutter`](https://pub.dev/packages/webview_flutter), which is
/// flutter.dev's own and whose iOS and macOS implementation is a `WKWebView`
/// platform view just like this one, with the rest of WebKit attached to it.
///
/// Use `webview_flutter` and not this widget if you need any of:
///
///  * **JavaScript message channels** — a page calling back into Dart.
///  * **Cookie and website-data stores** — reading, seeding or clearing them.
///  * **Custom URL scheme handlers** — serving `app://` out of your bundle.
///  * **Downloads** — `WKDownloadDelegate`.
///  * **Content blocking** — `WKContentRuleList`.
///  * **A navigation policy delegate** — deciding per request whether a
///    navigation may proceed, which is how you keep a page inside one origin
///    or hand external links to the browser.
///
/// None of those is here, and none is coming: each one is an API surface of
/// its own, and a half-version of it would be worse than not having it.
///
/// What is here: load a URL or an HTML string, hear about navigations and
/// progress, run script and get a string back, and move through history. The
/// imperative half is [CupertinoWebViewController].
///
/// ## On macOS, the sandbox will stop the page loading
///
/// **A sandboxed macOS app needs the `com.apple.security.network.client`
/// entitlement or nothing loads at all** — and this is the first thing to
/// check, because the failure is silent in a way that looks like a bug in this
/// widget. Measured on macOS 27.0.1, in a sandboxed app without it:
///
///  * no navigation event arrives — not [onNavigationStarted], not
///    [onNavigationFinished] and **not [onNavigationFailed]**, so nothing
///    reports the failure;
///  * [onProgress] stops at 0.1;
///  * and [CupertinoWebViewController.evaluateJavaScript] fails with
///    "JavaScript execution returned a result of an unsupported type".
///
/// It applies to [CupertinoWebView.html] too, which is the part worth knowing:
/// an HTML string needs no network, so it is natural to conclude the sandbox
/// cannot be involved. But `WKWebView` renders in a separate Web Content
/// process, and without that entitlement the process cannot be reached — so a
/// page built entirely out of a string in your own binary does not load
/// either. With the entitlement added and nothing else changed, the same build
/// loads both, reports every event, and runs script.
///
/// A Flutter macOS app is sandboxed by default and the template does not
/// include this entitlement, so this is the common case and not an unusual
/// one. Add it to `macos/Runner/DebugProfile.entitlements` and
/// `macos/Runner/Release.entitlements`. [CupertinoMapView] needs the same
/// entitlement, for tiles.
///
/// ## The box
///
/// **A web view needs a bounded box, and this widget asserts if it does not
/// get one.** Every other control in this package has an intrinsic size, or a
/// Flutter-painted form whose layout can be measured for one. A rendering
/// engine has neither: `WKWebView` reports no intrinsic content size, and
/// there is nothing to compose and measure instead. So the box is whatever the
/// caller gives, and a `CupertinoWebView` straight inside a [Column], a
/// [ListView] or any other unbounded parent is a caller error. Put it in a
/// [SizedBox], an [Expanded], an [AspectRatio] or a [CupertinoPageScaffold]
/// body. The assert fires rather than laying out at zero height, which looks
/// exactly like a broken web view and takes an afternoon to tell apart from
/// one.
///
/// For the same reason this widget cannot be asked for an intrinsic dimension:
/// it reads its constraints, so an [IntrinsicHeight] above it throws.
///
/// ## Where there is no `WKWebView`
///
/// Under `flutter test`, on Android, on the web, and inside a
/// [CupertinoNativeRendering] scope set to
/// [CupertinoNativeRenderingMode.never], this widget shows a
/// [CupertinoContentUnavailableView] saying so, filling the same box the web
/// view would have.
///
/// This is the one widget in the package with no composed form at all, and the
/// placeholder is why: a switch or a level indicator can be drawn by Flutter
/// because it is a drawing, and a web view cannot be, because it is a
/// rendering engine. An empty box would be indistinguishable from a page that
/// failed to load, so the absence is shown instead of hidden. Its two strings
/// are English and are not localised — by the time a user sees them something
/// is already wrong with the build, and this package has no access to the
/// system's wording for it.
///
/// ## What `theme` does, and what `textDirection` does not
///
/// The ambient [CupertinoTheme]'s brightness is put on the view, and it
/// reaches the page: with the view pinned to `darkAqua`,
/// `window.matchMedia('(prefers-color-scheme: dark)').matches` inside the page
/// is true, and with it pinned to `aqua` it is false — measured on
/// macOS 27.0.1. So a page that respects `prefers-color-scheme` follows your
/// app's appearance without being told.
///
/// The ambient [Directionality] is put on the view too and changes nothing a
/// page draws: with `userInterfaceLayoutDirection` forced right-to-left,
/// `getComputedStyle(document.body).direction` is still `ltr` — measured the
/// same way. A page's reading direction is the page's own `dir` attribute and
/// its CSS, and no property of the view overrides it.
///
/// See also:
///
///  * [CupertinoNativeControl.webView], the backend this widget renders
///    through.
///  * [`webview_flutter`](https://pub.dev/packages/webview_flutter), for
///    everything above that is out of scope.
class CupertinoWebView extends StatefulWidget {
  /// Loads [url], through `WKWebView.load(URLRequest)`.
  const CupertinoWebView({
    super.key,
    required Uri this.url,
    this.controller,
    this.allowsBackForwardGestures = false,
    this.scrollEnabled = true,
    this.opaque = true,
    this.onNavigationStarted,
    this.onNavigationFinished,
    this.onNavigationFailed,
    this.onProgress,
    this.onHistoryChanged,
  }) : html = null,
       baseUrl = null;

  /// Renders [html], through `WKWebView.loadHTMLString(_:baseURL:)`.
  ///
  /// Two constructors rather than one nullable field because these are two
  /// different calls with two different security models, and which one you
  /// meant is not something this widget should be inferring from whether a
  /// string looks like a URL.
  const CupertinoWebView.html({
    super.key,
    required String this.html,
    this.baseUrl,
    this.controller,
    this.allowsBackForwardGestures = false,
    this.scrollEnabled = true,
    this.opaque = true,
    this.onNavigationStarted,
    this.onNavigationFinished,
    this.onNavigationFailed,
    this.onProgress,
    this.onHistoryChanged,
  }) : url = null;

  /// The page to load, or null for a [CupertinoWebView.html].
  ///
  /// It crosses to the native side as `url.toString()` and is resolved there by
  /// `URL(string:)`, so it has to be absolute: a [Uri] with no scheme asserts.
  final Uri? url;

  /// The HTML to render, or null for a [CupertinoWebView] built from a [url].
  final String? html;

  /// The origin [html] is rendered against, or null for none.
  ///
  /// Null is the restrictive default, not a neutral one: HTML loaded with no
  /// base URL cannot fetch a stylesheet, an image or a script from anywhere.
  /// Naming an origin here is how you let it, and is a decision about what the
  /// page is allowed to reach rather than a convenience. Unread by the [url]
  /// constructor.
  final Uri? baseUrl;

  /// Runs script in the page, moves it through its history, reloads it and
  /// stops it. Null if the caller never needs to.
  final CupertinoWebViewController? controller;

  /// Whether a swipe in from the edge goes back in history.
  ///
  /// `WKWebView.allowsBackForwardNavigationGestures`, false by default on both
  /// platforms and false by default here, which is the right default inside a
  /// Flutter route rather than mere mirroring: an edge swipe is also how a
  /// [CupertinoPageRoute] is popped, so a web view that claims the gesture
  /// takes it away from the navigator and the user can no longer leave the
  /// page the web view is on. Turn it on for a web view that *is* the whole
  /// app's content, not for one embedded in a pushed route.
  final bool allowsBackForwardGestures;

  /// Whether the page scrolls. iOS only.
  ///
  /// `WKWebView.scrollView.isScrollEnabled`. macOS has no scroll view on a
  /// `WKWebView` to reach, so this is ignored there — the page scrolls, and a
  /// Mac caller who wants otherwise has to say so in the page's CSS.
  final bool scrollEnabled;

  /// Whether the view draws its own background.
  ///
  /// False lets a page with a transparent body show the Flutter content behind
  /// it, which is the only way to put a web view on a themed surface without a
  /// white flash on every load. It is `isOpaque` on iOS. On macOS it is
  /// `setValue(false, forKey: "drawsBackground")`, a long-standing
  /// not-quite-public route — measured to work on macOS 27.0.1, where a
  /// snapshot of a transparent page in such a view is alpha 0 against alpha 1
  /// for the same page in an untouched one. The native side says as much at
  /// the call.
  final bool opaque;

  /// Called when a navigation starts, with the URL it is going to.
  final ValueChanged<String>? onNavigationStarted;

  /// Called when a navigation finishes.
  ///
  /// The title that arrives is usually empty; see
  /// [CupertinoWebNavigationFinishedCallback].
  final CupertinoWebNavigationFinishedCallback? onNavigationFinished;

  /// Called when a navigation fails, with the system's own message.
  ///
  /// Two WebKit delegate methods arrive here, not one: a load that fails
  /// before the response comes back (`didFailProvisionalNavigation` — no such
  /// host, a refused connection, a blocked port) and one that fails after it
  /// (`didFail`). They are the same event to a caller.
  ///
  /// **A cancelled load is not reported.** `NSURLErrorCancelled` is dropped by
  /// the native side, for two measured reasons. Its `localizedDescription` is
  /// "The operation couldn't be completed. (NSURLErrorDomain error -999.)",
  /// which is not a message to show anyone. And a load started while another
  /// is still in flight cancels that one, so passing it on would report a
  /// failure every time the caller navigated somewhere else — the common case,
  /// reported as an error. [CupertinoWebViewController.stopLoading] produces
  /// exactly the same error and is dropped for the same reason.
  ///
  /// The URL is the one that failed, taken from the error rather than from the
  /// view: at the moment a provisional navigation fails `WKWebView.url` is nil,
  /// or already the next page the caller asked for.
  final CupertinoWebNavigationFailedCallback? onNavigationFailed;

  /// Called as the current load progresses, from 0 to 1.
  ///
  /// `WKWebView.estimatedProgress`, which is a KVO property rather than a
  /// delegate call, observed on the native side. 1.0 lands immediately before
  /// `didFinish` — about a millisecond before it, measured — so it is a
  /// progress bar's cue to disappear and not a signal that the page is ready.
  /// It also reaches 1.0 for a load that was stopped or that failed, measured,
  /// so it says nothing at all about success.
  final ValueChanged<double>? onProgress;

  /// Called when going back or forward starts or stops being possible.
  ///
  /// Sent when it changes rather than on every navigation, and the starting
  /// state is "neither". [CupertinoWebViewController.goBack] answers whether
  /// it moved, so a caller who only wants to know that does not need this.
  final CupertinoWebHistoryChangedCallback? onHistoryChanged;

  @override
  State<CupertinoWebView> createState() => _CupertinoWebViewState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<Uri>('url', url, defaultValue: null));
    properties.add(
      FlagProperty('html', value: html != null, ifTrue: 'html string', defaultValue: false),
    );
    properties.add(DiagnosticsProperty<Uri>('baseUrl', baseUrl, defaultValue: null));
    properties.add(
      FlagProperty(
        'allowsBackForwardGestures',
        value: allowsBackForwardGestures,
        ifTrue: 'edge swipe goes back',
      ),
    );
    properties.add(FlagProperty('opaque', value: opaque, ifFalse: 'draws through'));
  }
}

class _CupertinoWebViewState extends State<CupertinoWebView> {
  /// The live platform view's host API, kept so a controller swapped in on a
  /// rebuild can be attached to the view that already exists.
  WebViewApi? _api;

  @override
  void didUpdateWidget(CupertinoWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) {
      return;
    }
    oldWidget.controller?._detach();
    if (_api case final WebViewApi api) {
      _attach(api);
    }
  }

  @override
  void dispose() {
    widget.controller?._detach();
    super.dispose();
  }

  /// Hands the live channel to the controller, if there is one of each.
  ///
  /// Called from the backend's bind, from `didUpdateWidget` when the controller
  /// changed, and with null when the platform view goes away.
  void _handleApiChanged(WebViewApi? api) {
    _api = api;
    if (api == null) {
      widget.controller?._detach();
      return;
    }
    _attach(api);
  }

  void _attach(WebViewApi api) {
    final CupertinoWebViewController? controller = widget.controller;
    if (controller == null) {
      return;
    }
    assert(
      !controller.isAttached,
      'This CupertinoWebViewController is already driving a web view.\n'
      'One controller drives one CupertinoWebView: its methods are sent to a '
      'single platform view, so a second widget would silently take the '
      'first one over. Give each web view its own controller.',
    );
    controller._attach(api);
  }

  /// The placeholder shown where there is no `WKWebView` to embed.
  ///
  /// [Directionality] is supplied if the tree has none, so that pumping this
  /// widget on its own in a test shows the placeholder rather than throwing
  /// out of the [Text] inside it. Anywhere there is an app above it, the
  /// ambient direction is used.
  Widget _buildPlaceholder(BuildContext context) {
    const Widget unavailable = CupertinoContentUnavailableView(
      icon: CupertinoIcons.globe,
      text: 'No Web View',
      secondaryText:
          'This platform has no WKWebView, so there is nothing for a '
          'CupertinoWebView to render the page with.',
      // A web view is often given a small box -- a 300x200 preview inside a
      // page -- and the painted empty state asks for about 220 points of
      // height. Unscrolled it would overflow that box and paint the striped
      // overflow warning, which is precisely the "something is broken here"
      // this placeholder exists to avoid. Scrolling leaves content that fits
      // centred and gives content that does not somewhere to go.
      scrollEnabled: true,
    );
    if (Directionality.maybeOf(context) != null) {
      return unavailable;
    }
    return const Directionality(textDirection: TextDirection.ltr, child: unavailable);
  }

  @override
  Widget build(BuildContext context) {
    assert(
      widget.url == null || widget.url!.hasScheme,
      'CupertinoWebView was given the relative URL "${widget.url}".\n'
      'The URL crosses to WKWebView as a string and is resolved by '
      'URL(string:), which has nothing to resolve a relative reference '
      'against, so the load would fail. Pass an absolute URL.',
    );
    // LayoutBuilder is how the box is checked at all: there is no intrinsic
    // size to compare against and no composed form to measure, so the
    // constraints are the only thing that says whether this widget has been
    // given a box or an invitation to collapse.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        assert(
          constraints.hasBoundedWidth && constraints.hasBoundedHeight,
          'CupertinoWebView was given $constraints.\n'
          'A web view has no intrinsic size and nothing to compose and '
          'measure, so its box is whatever its parent gives it, and an '
          'unbounded one lays the page out at zero and looks like a web view '
          'that is broken rather than one that was never given room. Wrap it '
          'in a SizedBox, an Expanded or an AspectRatio.',
        );
        if (!CupertinoNativeBackend.shouldRenderNatively(
          context,
          CupertinoNativeControl.webView,
        )) {
          return _buildPlaceholder(context);
        }
        return NativeCupertinoWebView(
          contentKind: widget.url != null
              ? NativeWebContentKind.url
              : NativeWebContentKind.html,
          content: widget.url?.toString() ?? widget.html,
          baseUrl: widget.baseUrl?.toString(),
          allowsBackForwardGestures: widget.allowsBackForwardGestures,
          scrollEnabled: widget.scrollEnabled,
          opaque: widget.opaque,
          onApiChanged: _handleApiChanged,
          onNavigationStarted: widget.onNavigationStarted,
          onNavigationFinished: widget.onNavigationFinished,
          onNavigationFailed: widget.onNavigationFailed,
          onProgress: widget.onProgress,
          onHistoryChanged: widget.onHistoryChanged,
        );
      },
    );
  }
}
