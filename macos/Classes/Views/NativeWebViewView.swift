// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit
import FlutterMacOS
import WebKit

/// Backs `CupertinoWebView` with a real `WKWebView`.
///
/// The Mac half of the one view in this package with no Flutter-painted
/// counterpart anywhere: a web view is a rendering engine, not a drawing. So
/// this is not an imitation that happens to be real -- it is the only
/// implementation there is, and where it cannot be built the Dart side shows a
/// placeholder saying so.
///
/// Deliberately small, and `CupertinoWebView`'s documentation says what is out
/// of scope and names `webview_flutter` for it: no script message handlers, no
/// website-data store, no scheme handlers, no download delegate, no content
/// rule lists, and no navigation policy delegate. `WKNavigationDelegate` is
/// implemented here only for the five events the schema carries -- nothing in
/// this class ever decides whether a navigation may proceed.
///
/// Two differences from the iOS file, both forced:
///
///  * there is no `scrollView` on a Mac's `WKWebView`, so `scrollEnabled` is
///    ignored here, as the schema says;
///  * a transparent background is reached by KVC rather than by a property.
///    See `applyDrawsBackground`.
///
/// `WKWebView` is macOS 10.10 and `allowsBackForwardNavigationGestures` is
/// 10.13, both below the plugin's 11.0 floor, so nothing in this class needs
/// an availability gate. `import WebKit` is enough to link it; there is no
/// podspec entry.
final class NativeWebViewView: TypedNativeControlPlatformView<WebViewProperties>, WebViewApi,
  WKNavigationDelegate
{
  /// What the view was last *asked* to show.
  ///
  /// This is the guard that keeps a no-op push a no-op. A push arrives whenever
  /// any field of the struct moved, and re-running the load for one that did
  /// not would throw away the user's scroll position and any form they had
  /// half filled in -- so content is compared against what was last loaded and
  /// only a real change starts a load. `CupertinoWebViewController.reload` is
  /// how a caller asks for one on purpose.
  private enum Content: Equatable {
    case url(String)
    case html(String, baseUrl: String?)
  }

  /// Whether going back and forward would do anything, as last reported.
  ///
  /// Starts at neither, which is where a fresh `WKBackForwardList` is, so the
  /// first event sent is the first one that says something new.
  private struct History: Equatable {
    let back: Bool
    let forward: Bool
  }

  /// The key the transparent background is reached through. See
  /// `applyDrawsBackground`.
  private static let drawsBackgroundKey = "drawsBackground"

  private let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())

  /// Sends this view's events to the Dart widget that owns it.
  private lazy var events = WebViewEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  /// The `estimatedProgress` observation, held so it can be torn down.
  private var progressObservation: NSKeyValueObservation?

  private var content: Content?

  private var history = History(back: false, forward: false)

  override func build() {
    webView.navigationDelegate = self
    // `estimatedProgress` is a KVO property and not a delegate call, so this
    // is the only way to hear it. The token has to be held: an observation
    // whose observer has been deallocated is a crash the next time the
    // property moves, not a leak, and `NSKeyValueObservation` is what owns the
    // registration and tears it down. `[weak self]` because the token is a
    // stored property of the thing it would otherwise retain.
    progressObservation = webView.observe(\.estimatedProgress, options: [.new]) {
      [weak self] view, _ in
      self?.events.onProgress(progress: view.estimatedProgress) { _ in }
    }
    // The whole box, unlike every other control here: a page is not a control
    // with an intrinsic size sitting in a larger box, and the Dart side has
    // already asserted that it was given a bounded one to fill.
    container.install(webView, fill: .both)
  }

  deinit {
    // Explicitly, and before anything else: `NSKeyValueObservation` does
    // invalidate itself when it is released, but the order in which stored
    // properties are released is not something to depend on for a registration
    // whose cost of outliving its observer is a crash rather than a leak.
    progressObservation?.invalidate()
    progressObservation = nil
    // The delegate is weak, so WebKit is not keeping this object alive; the
    // point is the other direction. A load still in flight would keep calling
    // a view Flutter has finished with, and `stopLoading` ends it.
    webView.navigationDelegate = nil
    webView.stopLoading()
  }

  override func register() {
    WebViewApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    WebViewApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: WebViewProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: WebViewProperties) {
    // Appearance before the load, so the first paint is already in the right
    // one. And it is not only chrome: measured on macOS 27.0.1, a web view
    // pinned to `darkAqua` reports
    // `window.matchMedia('(prefers-color-scheme: dark)').matches` as true
    // inside the page, and one pinned to `aqua` reports false. So the Dart
    // side's theme reaches the page's own CSS.
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    // Applied because the struct carries it; it changes nothing the page
    // draws. Measured on the same system: with this forced to right-to-left,
    // `getComputedStyle(document.body).direction` inside the page is still
    // `ltr`. A page's reading direction is its own `dir` and its own CSS.
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      webView.userInterfaceLayoutDirection = direction
    }
    if let gestures = properties.allowsBackForwardGestures {
      webView.allowsBackForwardNavigationGestures = gestures
    }
    // `properties.scrollEnabled` is read on iOS and nowhere here: a Mac's
    // `WKWebView` has no `scrollView` to reach, the page scrolls, and a caller
    // who wants otherwise has to say so in CSS. The schema says the same.
    applyDrawsBackground(properties.opaque)
    load(properties)
  }

  /// Whether the view draws its own background.
  ///
  /// `WKWebView` publishes no property for this on macOS, and the long-standing
  /// route is `setValue(_:forKey: "drawsBackground")`. That is a
  /// not-quite-public route and worth being explicit about: the class does
  /// *not* respond to `setDrawsBackground:`, it responds to
  /// `_setDrawsBackground:`, and KVC is what bridges the two. All of which was
  /// measured rather than assumed, on macOS 27.0.1 (build 26A434):
  ///
  ///  * `responds(to: #selector(setDrawsBackground:))` is false,
  ///    `_setDrawsBackground:` is true, and there is no `_drawsBackground`
  ///    instance variable, so KVC is reaching the underscored setter and not a
  ///    field;
  ///  * `value(forKey:)` reads back an `__NSCFBoolean`, true before anything
  ///    is set and false after, and round-trips;
  ///  * and it is not merely accepted and ignored: `takeSnapshot` of a
  ///    transparent page in such a view has a fully transparent centre pixel
  ///    (alpha 0.0), against an opaque white one (alpha 1.0) for the same page
  ///    in an untouched view.
  ///
  /// The read is also the guard, so a push that moved some other property does
  /// not poke at a private setter again.
  ///
  /// `underPageBackgroundColor` is the public property that covers some of
  /// this, and it is macOS 12 while the plugin's floor is 11 -- so it would
  /// need a gate and a second code path for 11, to do less than this does.
  private func applyDrawsBackground(_ opaque: Bool?) {
    guard let opaque else { return }
    let current = (webView.value(forKey: Self.drawsBackgroundKey) as? NSNumber)?.boolValue
    guard current != opaque else { return }
    webView.setValue(opaque, forKey: Self.drawsBackgroundKey)
  }

  // MARK: - Loading

  /// Starts a load, but only for content the view is not already showing.
  private func load(_ properties: WebViewProperties) {
    guard let next = Self.content(of: properties), next != content else { return }
    content = next
    start(next)
  }

  private func start(_ content: Content) {
    switch content {
    case .url(let string):
      guard let url = URL(string: string) else {
        // The one description in this class that is not the system's own, and
        // it is not a system error: nothing was asked of the network, so
        // nothing produced a localised message for it. The Dart side asserts
        // on a URL with no scheme, so getting here means a string `URL` would
        // not take at all, and an event about it beats a view that silently
        // shows nothing.
        events.onNavigationFailed(url: string, description: "Not a loadable URL.") { _ in }
        return
      }
      webView.load(URLRequest(url: url))
    case .html(let html, let baseUrl):
      webView.loadHTMLString(html, baseURL: baseUrl.flatMap { URL(string: $0) })
    }
  }

  /// The two load calls the schema's content kind chooses between.
  ///
  /// `case nil` rather than `case .none`: on an optional enum the latter binds
  /// `Optional.none` and never the enum's own case.
  private static func content(of properties: WebViewProperties) -> Content? {
    guard let value = properties.content else { return nil }
    switch properties.contentKind {
    case .url:
      return .url(value)
    case .html:
      return .html(value, baseUrl: properties.baseUrl)
    case nil:
      return nil
    }
  }

  // MARK: - WebViewApi

  func evaluateJavaScript(
    javaScript: String, completion: @escaping (Result<String?, Error>) -> Void
  ) {
    webView.evaluateJavaScript(javaScript) { value, error in
      if let error {
        completion(.failure(Self.scriptFailure(error)))
        return
      }
      completion(.success(Self.string(of: value)))
    }
  }

  func goBack(completion: @escaping (Result<Bool, Error>) -> Void) {
    // `canGoBack` rather than the `WKNavigation?` that `goBack()` answers: the
    // two agree -- measured, `goBack()` returns nil exactly when `canGoBack` is
    // false -- and this way the answer does not depend on having started
    // something first.
    guard webView.canGoBack else {
      completion(.success(false))
      return
    }
    webView.goBack()
    completion(.success(true))
  }

  func goForward(completion: @escaping (Result<Bool, Error>) -> Void) {
    guard webView.canGoForward else {
      completion(.success(false))
      return
    }
    webView.goForward()
    completion(.success(true))
  }

  func reload() throws {
    // `WKWebView.reload()` is wrong for a page that came from an HTML string.
    // Measured: a `loadHTMLString` page sits at `about:blank`, and reloading it
    // reloads `about:blank` -- `document.body.innerHTML` comes back empty, so
    // the one call a caller can make to refresh the page is the one that
    // destroys it. Re-running the load with the HTML this view holds is what
    // "load the current page again" means for that case.
    if let content, case .html = content {
      start(content)
      return
    }
    webView.reload()
  }

  func stopLoading() throws {
    // The in-flight load fails with `NSURLErrorCancelled`, which `report` drops
    // rather than passing on as a navigation failure.
    webView.stopLoading()
  }

  // MARK: - Converting an `Any?` result

  /// What a script's result becomes on the way to a Dart `String?`.
  ///
  /// `evaluateJavaScript` answers `Any?` and Pigeon has no union to land that
  /// in, so each shape has to be decided. Measured on this toolchain's WebKit,
  /// by evaluating each expression and printing the class of what came back:
  ///
  /// - a string arrives as an `NSString` and passes through;
  /// - a number arrives as `__NSCFNumber` and becomes its decimal text;
  /// - `true` and `false` arrive as `__NSCFBoolean`, whose `stringValue` is
  ///   `1` and `0` -- which is why they are special-cased, rather than
  ///   handing `'1'` back for both `true` and the number one;
  /// - an object or an array arrives as `__NSDictionaryM` or `__NSArrayM`,
  ///   and becomes its JSON text where `JSONSerialization` will take it. A
  ///   value WebKit bridges to something outside JSON's vocabulary falls back
  ///   to the Objective-C description, which is why the Dart side tells a
  ///   caller who means to parse the answer to `JSON.stringify` it in the
  ///   script;
  /// - `null` arrives as `NSNull` and becomes nil, as do `undefined`, `void 0`
  ///   and a statement with no value, which arrive as nil already.
  private static func string(of value: Any?) -> String? {
    guard let value, !(value is NSNull) else { return nil }
    if let string = value as? String {
      return string
    }
    if let number = value as? NSNumber {
      if CFGetTypeID(number as CFTypeRef) == CFBooleanGetTypeID() {
        return number.boolValue ? "true" : "false"
      }
      return number.stringValue
    }
    if JSONSerialization.isValidJSONObject(value),
      let data = try? JSONSerialization.data(withJSONObject: value),
      let json = String(data: data, encoding: .utf8)
    {
      return json
    }
    return String(describing: value)
  }

  /// A script error, with the message the page actually produced.
  ///
  /// Measured: a script that throws comes back as `WKErrorDomain` 4, whose
  /// `localizedDescription` is the generic "A JavaScript exception occurred"
  /// for every one of them -- `Error: boom` and
  /// `SyntaxError: Unexpected end of script` alike. The message the page
  /// produced is under `WKJavaScriptExceptionMessage` in the error's
  /// `userInfo`, which `WKError.h` does not publish as a constant, hence the
  /// literal and the fallback.
  private static func scriptFailure(_ error: Error) -> PigeonError {
    let failure = error as NSError
    let message =
      failure.userInfo["WKJavaScriptExceptionMessage"] as? String ?? failure.localizedDescription
    return PigeonError(code: "javascript_error", message: message, details: nil)
  }

  // MARK: - WKNavigationDelegate

  func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
    events.onNavigationStarted(url: Self.url(of: webView)) { _ in }
    sendHistory()
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    // `webView.title` as it stands, empty string included. Measured: a page
    // whose head carries a title reports "" here, and had the real title by
    // the next time it was sampled 300ms later, because WebKit publishes
    // `title` after it calls this. The
    // schema says as much, and inventing a nil for an empty string would hide
    // the difference between a page with no title and a page whose title has
    // not arrived.
    events.onNavigationFinished(url: Self.url(of: webView), title: webView.title) { _ in }
    sendHistory()
  }

  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
    report(error, on: webView)
  }

  func webView(
    _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
    withError error: Error
  ) {
    // The second of the two failure methods, and the one that catches most of
    // them: no such host, a refused connection, a blocked port and a cancelled
    // load all fail before the response exists. Both land on the same event.
    report(error, on: webView)
  }

  /// Reports a navigation failure, unless it is a cancellation.
  ///
  /// A cancelled load is dropped, for two measured reasons. Its
  /// `localizedDescription` is "The operation couldn't be completed.
  /// (NSURLErrorDomain error -999.)", which is not a message to put in front
  /// of anyone, and the schema asks for the system's own message precisely
  /// because that is the honest thing to show. And starting a load while
  /// another is in flight cancels that one -- so passing it on would report a
  /// failure every time a caller navigated somewhere else, which is the common
  /// case arriving as an error.
  private func report(_ error: Error, on webView: WKWebView) {
    let failure = error as NSError
    if failure.domain == NSURLErrorDomain, failure.code == NSURLErrorCancelled {
      sendHistory()
      return
    }
    // The URL that failed, from the error. `webView.url` is the wrong source
    // here and measurably so: when a provisional navigation fails it is nil,
    // or already the next page the caller asked for. Note that it is
    // `NSURLErrorFailingURLErrorKey` that holds it --
    // `NSURLErrorFailingURLStringErrorKey` was nil in the same error.
    let url =
      (failure.userInfo[NSURLErrorFailingURLErrorKey] as? URL)?.absoluteString
      ?? Self.url(of: webView)
    events.onNavigationFailed(url: url, description: failure.localizedDescription) { _ in }
    sendHistory()
  }

  /// Reports what the back-forward list allows, when it changes.
  ///
  /// Called from each of the three navigation events rather than observed:
  /// those are the only moments `WKBackForwardList` moves, and the comparison
  /// keeps a page that finished loading without changing the history from
  /// sending an event that says nothing.
  private func sendHistory() {
    let next = History(back: webView.canGoBack, forward: webView.canGoForward)
    guard next != history else { return }
    history = next
    events.onHistoryChanged(canGoBack: next.back, canGoForward: next.forward) { _ in }
  }

  /// Where the view is, as a string, with an empty string for nowhere.
  ///
  /// The schema's `url` is not optional, and for good reason -- a navigation
  /// event with no URL is not worth having -- but `WKWebView.url` is nil
  /// before the first load and in the middle of a failed one.
  private static func url(of webView: WKWebView) -> String {
    return webView.url?.absoluteString ?? ""
  }
}
