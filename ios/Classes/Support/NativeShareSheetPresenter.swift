// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Flutter
import UIKit

/// Puts `CupertinoShareSheet` up as a real `UIActivityViewController`.
///
/// Not a platform view, and not something a package could paint: the sheet is
/// the system's own list of everything installed that can receive this
/// content, assembled from the user's share extensions, and only UIKit knows
/// what is in it.
///
/// One instance handles every sheet in the process, keyed by the id the Dart
/// side allocates, which is also why `ShareApi` is set up with no
/// `messageChannelSuffix`: there is no platform view id to key a channel by.
final class NativeShareSheetPresenter: NSObject, ShareApi {
  private var presented: [Int64: UIActivityViewController] = [:]

  init(messenger: FlutterBinaryMessenger) {
    super.init()
    ShareApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  // MARK: - ShareApi

  func present(
    request: NativeShareRequest,
    completion: @escaping (Result<NativeShareResult, Error>) -> Void
  ) {
    let nothingShared = NativeShareResult(completed: false, activityType: nil)
    guard let id = request.id else {
      // The Dart side is the only one that allocates ids, and it always sends
      // one. Without it there would be no way to take this sheet down again,
      // so there is nothing worth presenting.
      completion(.success(nothingShared))
      return
    }
    let items = Self.activityItems(of: request)
    guard !items.isEmpty, let target = Self.presentationTarget() else {
      // No items that UIKit can carry, or no window to present from. Both are
      // reported as "nothing was shared", because that is what the user sees.
      completion(.success(nothingShared))
      return
    }

    let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
    controller.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(request.brightness)
    let excluded = (request.excludedActivityTypes ?? []).map { UIActivity.ActivityType($0) }
    // Left alone when the caller named none: an empty array and nil mean the
    // same thing to UIKit, but nil is what "the caller said nothing" is.
    controller.excludedActivityTypes = excluded.isEmpty ? nil : excluded

    // The result is sent exactly once: from the completion handler, or on
    // "nothing shared" if the sheet never made it on screen. `answered` guards
    // the double call that would otherwise crash the engine.
    var answered = false
    let answer: (NativeShareResult) -> Void = { [weak self] result in
      guard !answered else { return }
      answered = true
      self?.presented.removeValue(forKey: id)
      completion(.success(result))
    }
    controller.completionWithItemsHandler = { activityType, completed, _, _ in
      // `completed` is the whole question: whether they shared, as against
      // dismissing. The activity type is reported exactly as UIKit gives it,
      // nil included — iOS names no activity for some share extensions, and a
      // made-up name would be worse than none.
      answer(NativeShareResult(completed: completed, activityType: activityType?.rawValue))
    }

    Self.configureAnchor(controller, request: request, target: target)

    presented[id] = controller
    target.host.present(controller, animated: true) { [weak controller] in
      // Presentation can fail silently — something already going up, or the
      // host being torn down — and then the completion handler will never
      // fire. If the sheet is not on screen once the animation is over, the
      // Dart side is told now rather than waiting forever.
      if controller?.presentingViewController == nil {
        answer(nothingShared)
      }
    }
  }

  func dismiss(id: Int64) throws {
    guard let controller = presented.removeValue(forKey: id) else { return }
    guard controller.presentingViewController != nil else { return }
    // The completion handler fires with completed == false, so the Dart side
    // still gets its answer.
    controller.dismiss(animated: true)
  }

  // MARK: - Items

  /// The request's items as the types UIKit hands to an activity.
  ///
  /// Exactly one field of a `NativeShareItem` is set, and which one it is
  /// decides the type: a `String` is text, a `URL` built from a string is a
  /// link, and a file URL is a file. The three are not interchangeable — a
  /// link offered as text loses every activity that only knows what to do with
  /// a URL — so nothing here coerces one into another.
  private static func activityItems(of request: NativeShareRequest) -> [Any] {
    var items: [Any] = []
    for item in request.items ?? [] {
      if let text = item.text {
        items.append(text)
      } else if let url = item.url {
        // Parsed here because this is the side that knows the rules. A string
        // Foundation will not take is dropped rather than demoted to text,
        // which would quietly change the sheet's destinations; if that leaves
        // nothing, the whole call answers "nothing was shared".
        if let parsed = URL(string: url) {
          items.append(parsed)
        }
      } else if let path = item.filePath {
        items.append(URL(fileURLWithPath: path))
      }
    }
    guard let subject = request.subject else { return items }
    // A subject only reaches UIKit through `UIActivityItemSource`, so asking
    // for one rewraps every item. The wrapper answers the item itself as its
    // placeholder, which is what keeps the destination list the same as it
    // would have been for the bare item.
    return items.map { SubjectItemSource(item: $0, subject: subject) }
  }

  // MARK: - Anchoring

  /// Points the sheet's popover at the widget that asked for it.
  ///
  /// iPad only, and required there: a `UIActivityViewController` is a popover
  /// on iPad and UIKit raises rather than guess when it has nothing to point
  /// at. The anchor arrives in logical pixels from the top-left of the Flutter
  /// view, which on iOS is the Flutter view's own point coordinate space
  /// one-to-one, so the rect needs no scaling — only the right view to be
  /// measured in, which is why `presentationTarget` finds the Flutter view as
  /// well as the host.
  ///
  /// Deliberately not on iPhone, for the reason `NativeAlertPresenter`
  /// documents at length: from iOS 26 a source makes a sheet anchor itself
  /// over that view on every idiom, and a share sheet on a phone is the
  /// bottom sheet the system puts up with no source at all. Below iOS 26 the
  /// popover controller is ignored on a phone regardless.
  private static func configureAnchor(
    _ controller: UIActivityViewController,
    request: NativeShareRequest,
    target: (host: UIViewController, flutterView: UIView?)
  ) {
    guard target.host.traitCollection.userInterfaceIdiom == .pad,
      let popover = controller.popoverPresentationController
    else { return }
    if let anchor = request.anchor, let view = target.flutterView,
      let rect = Self.rect(anchor, within: view)
    {
      popover.sourceView = view
      popover.sourceRect = rect
      // permittedArrowDirections is left at .any: the system knows better
      // than this package which side of the widget it has room on.
      return
    }
    // A null anchor — the caller presented from a context with no laid-out
    // render object — and the case where the Flutter view cannot be found at
    // all. Both get the host's bottom centre with no arrow, which is where a
    // phone's sheet comes from anyway.
    guard let view = target.host.view else { return }
    popover.sourceView = view
    popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY, width: 0, height: 0)
    popover.permittedArrowDirections = []
  }

  /// The anchor as a rect in [view], or nil if it is not on screen in it.
  ///
  /// A widget that has scrolled out of view still has an anchor, and pointing
  /// a popover off the edge of its own source view puts it somewhere the user
  /// is not looking. Falling back to the bottom centre is the better wrong
  /// answer.
  private static func rect(_ anchor: NativeRect, within view: UIView) -> CGRect? {
    let rect = CGRect(
      x: CGFloat(anchor.x ?? 0),
      y: CGFloat(anchor.y ?? 0),
      width: CGFloat(anchor.width ?? 0),
      height: CGFloat(anchor.height ?? 0)
    )
    return view.bounds.intersects(rect) ? rect : nil
  }

  /// Where to present from, and the view the anchor is measured in.
  ///
  /// The host is walked down from the key window's root through anything
  /// already presented, because presenting on a controller that is itself
  /// covered does nothing. The Flutter view is looked up separately and may be
  /// nil: in a headless engine there is none, and when something else is
  /// already presented over Flutter the host is not it.
  private static func presentationTarget() -> (host: UIViewController, flutterView: UIView?)? {
    let scene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
      ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    guard let root = scene?.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
      return nil
    }
    var host = root
    while let presented = host.presentedViewController {
      host = presented
    }
    return (host, flutterViewController(from: root)?.view)
  }

  /// The `FlutterViewController` under [controller], if there is one.
  ///
  /// Searched for rather than taken from the registrar: the iOS registrar's
  /// `viewController` is the one the engine was attached to, a plugin is told
  /// not to hold a strong reference to it, and this presenter is built with
  /// nothing but a messenger. The children come before the presented
  /// controller so that a Flutter view still on screen wins over one behind a
  /// modal.
  private static func flutterViewController(from controller: UIViewController)
    -> FlutterViewController?
  {
    if let flutter = controller as? FlutterViewController {
      return flutter
    }
    for child in controller.children {
      if let found = flutterViewController(from: child) {
        return found
      }
    }
    if let presented = controller.presentedViewController {
      return flutterViewController(from: presented)
    }
    return nil
  }
}

/// One share item plus the subject line a destination should use for it.
///
/// `UIActivityViewController` takes no subject of its own; the only way to
/// give it one is an item that answers
/// `activityViewController(_:subjectForActivityType:)`, which Mail reads and
/// everything else ignores. The item itself is answered unchanged for both the
/// placeholder and the real value, so wrapping it does not change what the
/// sheet offers to share it with.
private final class SubjectItemSource: NSObject, UIActivityItemSource {
  private let item: Any
  private let subject: String

  init(item: Any, subject: String) {
    self.item = item
    self.subject = subject
    super.init()
  }

  func activityViewControllerPlaceholderItem(_ controller: UIActivityViewController) -> Any {
    // The placeholder is what UIKit inspects to decide which activities can
    // take this item, before any of them is chosen. Answering the real thing
    // is what keeps a link a link.
    return item
  }

  func activityViewController(
    _ controller: UIActivityViewController,
    itemForActivityType activityType: UIActivity.ActivityType?
  ) -> Any? {
    return item
  }

  func activityViewController(
    _ controller: UIActivityViewController,
    subjectForActivityType activityType: UIActivity.ActivityType?
  ) -> String {
    return subject
  }
}
