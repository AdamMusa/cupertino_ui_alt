// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Flutter
import UIKit
import UniformTypeIdentifiers

/// Puts `CupertinoFilePicker` up as a real `UIDocumentPickerViewController`.
///
/// Not a platform view: a document picker is presented by the application over
/// whatever is on screen, in its own remote-hosted view service, so there is
/// nothing to embed and nothing for Flutter to size. One instance handles every
/// picker in the process, keyed by the id the Dart side allocates, which is why
/// `FilePickerApi` is set up with no `messageChannelSuffix`.
///
/// Two things make this presenter longer than the alert's, and both are the
/// sandbox:
///
/// **Security scope.** A document picker reaches outside the app's container,
/// which only the system can authorise, and the authorisation it hands back is
/// a security-scoped URL: the bytes behind it are readable only between
/// `startAccessingSecurityScopedResource()` and its matching stop. A path taken
/// out of one and sent to Dart's `File` is a path to a file the process is not
/// allowed to open. So in `openFile` mode this presenter does the read itself,
/// inside the pair, and copies each chosen file into the app's own temporary
/// directory; the path that reaches Dart is the copy's. See
/// `copyIntoTemporaryDirectory(_:id:)` for who then owns that copy.
///
/// **A directory cannot be copied.** `openDirectory` hands back a scoped URL
/// for a folder, and copying a folder tree into `tmp` to hand back a path would
/// be the wrong answer at any size above trivial — and would also throw away
/// the one thing the user asked for, which is write access to *that* folder. So
/// the directory mode keeps the scope open instead: see `heldDirectoryScopes`.
///
/// There is no `save` mode here. iOS has no interface that hands an app a path
/// it may write to: `UIDocumentPickerViewController(forExporting:)` wants the
/// finished file up front, and nothing in UIKit has `NSSavePanel`'s name field.
/// The Dart side therefore never sends `save` to iOS and answers null instead,
/// under this package's no-fallback rule.
final class NativeFilePickerPresenter: NSObject, FilePickerApi,
  UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate
{
  private var presented: [Int64: UIDocumentPickerViewController] = [:]
  /// The request id each presented controller belongs to.
  ///
  /// `UIDocumentPickerDelegate` is handed the controller, not the request, and
  /// the controller has nowhere to carry an id. A reverse map by object
  /// identity is the cheap way back.
  private var ids: [ObjectIdentifier: Int64] = [:]
  /// What to do with what the user picked, per request.
  ///
  /// Takes URLs rather than paths, and resolves them itself, because the
  /// resolution depends on the request's mode and the delegate is handed
  /// neither. Capturing the mode in the closure is what keeps the decision
  /// off the URL: asking a security-scoped folder URL whether it *is* a folder
  /// means a disk read, and that read is the one thing the scope is there to
  /// permit, so it can answer nil and send a folder down the copy path.
  private var answers: [Int64: ([URL]) -> Void] = [:]

  /// The security scopes this presenter is holding open on the user's behalf,
  /// one per directory picked in `openDirectory` mode.
  ///
  /// Held, not balanced, and deliberately: the sandbox extension a scoped URL
  /// carries is issued to the *process*, so while it is open any read or write
  /// in the app succeeds — including from Dart's `File` and `Directory`, which
  /// know nothing about any of this. Stopping would revoke it and turn the path
  /// Dart is holding back into one it cannot open.
  ///
  /// Nothing releases these but the app exiting. `dismiss(id:)` does not: it
  /// takes the picker down, which is a different event from the caller being
  /// finished with the folder, and the protocol has no message for the latter.
  /// The cost is one outstanding extension per folder the user deliberately
  /// chose, which is the same thing any app that keeps working with a picked
  /// folder holds.
  private var heldDirectoryScopes: [Int64: [URL]] = [:]

  init(messenger: FlutterBinaryMessenger) {
    super.init()
    FilePickerApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  // MARK: - FilePickerApi

  func present(
    request: NativeFilePickerRequest,
    completion: @escaping (Result<[String], Error>) -> Void
  ) {
    guard let id = request.id else {
      // The Dart side is the only one that allocates ids, and it always sends
      // one. Without it there would be no way to take this picker down again,
      // so there is nothing worth presenting.
      completion(.success([]))
      return
    }
    guard let host = Self.topViewController() else {
      // No window to present from. An empty list rather than an error: it is
      // the same thing the user would see, which is nothing.
      completion(.success([]))
      return
    }

    let controller: UIDocumentPickerViewController
    let mode = request.mode ?? .openFile
    switch mode {
    case .openFile:
      let types = Self.contentTypes(request.allowedExtensions)
      // `.item` rather than `.data`: `.data` excludes bundles, and a bundle --
      // a `.app`, a `.rtfd` -- is a thing a user can reasonably pick. An empty
      // allowed list means everything, so it is the whole of `.item`.
      controller = UIDocumentPickerViewController(
        forOpeningContentTypes: types.isEmpty ? [UTType.item] : types,
        // False on purpose. `asCopy: true` would have UIKit make the copy, and
        // it does put the result inside the app's container -- but it picks the
        // location and the lifetime, and it gives no hook for the copy failing.
        // Doing the copy here is what lets this presenter name the directory,
        // resolve a name collision, coordinate the read of a file that is still
        // in iCloud, and say which file it was that did not come through.
        asCopy: false
      )
      controller.allowsMultipleSelection = request.allowsMultiple ?? false
    case .openDirectory:
      // `.folder` alone: `request.allowedExtensions` is dropped rather than
      // added to it, because a folder has no extension, so a picker offering
      // both would list every `.png` on the device beside the folders and let
      // the user tap one in a mode whose answer is a directory path.
      controller = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.folder])
      controller.allowsMultipleSelection = request.allowsMultiple ?? false
    case .save:
      // Unreachable from `CupertinoFilePicker`, which answers null for `save`
      // on iOS without ever sending this. A caller driving `FilePickerApi`
      // directly gets the empty list, which is this package doing nothing
      // visible -- the same shape as the no-fallback rule.
      completion(.success([]))
      return
    }

    if let directory = request.initialDirectory {
      controller.directoryURL = URL(fileURLWithPath: directory, isDirectory: true)
    }
    // The picker's own content is drawn by a remote view service, so an
    // override here reaches the parts UIKit draws in-process and may not reach
    // the browser itself. Set anyway: nil is `.unspecified`, which is the
    // picker following the system, and that is what an app that pinned no
    // brightness should get.
    controller.overrideUserInterfaceStyle =
      BrightnessCodec.userInterfaceStyle(request.brightness)

    var answered = false
    let answer: ([URL]) -> Void = { [weak self] urls in
      guard !answered else { return }
      answered = true
      if let controller = self?.presented.removeValue(forKey: id) {
        self?.ids.removeValue(forKey: ObjectIdentifier(controller))
      }
      self?.answers.removeValue(forKey: id)
      completion(.success(self?.resolve(urls, id: id, mode: mode) ?? []))
    }
    answers[id] = answer
    presented[id] = controller
    ids[ObjectIdentifier(controller)] = id

    controller.delegate = self

    // A document picker is a form sheet on iPad and a page sheet on iPhone;
    // neither is a popover, so there is normally nothing to point at and
    // `request.anchor` goes unused. The anchor is still honoured if something
    // has made this a popover, because a popover with no source raises.
    if let popover = controller.popoverPresentationController {
      popover.sourceView = host.view
      popover.sourceRect = Self.sourceRect(request.anchor, in: host.view)
    }

    host.present(controller, animated: true) { [weak self, weak controller] in
      // Presentation can fail silently -- something already going up, or the
      // host being torn down -- and then no delegate method will ever fire. If
      // the picker is not on screen once the animation is over, Dart is told
      // now rather than waiting forever.
      guard let controller, controller.presentingViewController != nil else {
        answer([])
        return
      }
      // `documentPickerWasCancelled` covers the Cancel button. A sheet can also
      // be dragged down, which is a presentation-controller event rather than a
      // picker one, so that is listened for too and `answered` makes whichever
      // arrives second a no-op.
      //
      // Wired here rather than before `present` because `presentationController`
      // is only there once the presentation exists, and only when UIKit left
      // the slot empty: the picker's content is a remote view service and a
      // future UIKit that puts its own delegate in there is relying on it,
      // which is not something to take away for a second cancellation signal.
      if controller.presentationController?.delegate == nil {
        controller.presentationController?.delegate = self
      }
    }
  }

  func dismiss(id: Int64) throws {
    guard let controller = presented[id] else { return }
    guard controller.presentingViewController != nil else {
      answers[id]?([])
      return
    }
    controller.dismiss(animated: true) { [weak self] in
      // The dismissal is this package's, not the user's, so no delegate method
      // fires and the pending `present` would otherwise never complete.
      self?.answers[id]?([])
    }
  }

  // MARK: - UIDocumentPickerDelegate

  func documentPicker(
    _ controller: UIDocumentPickerViewController,
    didPickDocumentsAt urls: [URL]
  ) {
    guard let id = ids[ObjectIdentifier(controller)] else { return }
    answers[id]?(urls)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    guard let id = ids[ObjectIdentifier(controller)] else { return }
    answers[id]?([])
  }

  // MARK: - UIAdaptivePresentationControllerDelegate

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    guard let controller = presentationController.presentedViewController
      as? UIDocumentPickerViewController,
      let id = ids[ObjectIdentifier(controller)]
    else { return }
    answers[id]?([])
  }

  // MARK: - Turning scoped URLs into paths Dart can open

  /// The paths to hand back for what the user picked.
  ///
  /// In `openDirectory` each URL is answered with its own path, under a scope
  /// this presenter then keeps open. Otherwise each is answered with the path
  /// of a copy, and a file whose copy fails is left out, so a caller handed
  /// fewer paths than the user chose knows that is what happened. Failing the
  /// whole call instead would throw away the files that did come through.
  ///
  /// The branch is on the request's mode, not on what the URL turns out to be.
  /// `save` cannot reach here, so it is folded in with the copying modes.
  private func resolve(_ urls: [URL], id: Int64, mode: NativeFilePickerMode) -> [String] {
    if mode == .openDirectory {
      return urls.map { holdScope($0, id: id) }
    }
    var paths: [String] = []
    for url in urls {
      if let copied = copyIntoTemporaryDirectory(url, id: id) {
        paths.append(copied)
      }
    }
    return paths
  }

  /// Opens the scope on a picked folder and leaves it open, answering the
  /// folder's own path.
  ///
  /// The path is real and, while the scope holds, readable and writable from
  /// Dart. If the system declines the scope the path is answered all the same:
  /// it is the only true thing there is to say about what the user chose, and a
  /// `Directory.list` on it will fail with a permission error rather than
  /// quietly do nothing. See `heldDirectoryScopes` for the lifetime.
  private func holdScope(_ url: URL, id: Int64) -> String {
    if url.startAccessingSecurityScopedResource() {
      heldDirectoryScopes[id, default: []].append(url)
    }
    return url.path
  }

  /// Copies [url] into this request's own subdirectory of the app's temporary
  /// directory and answers the copy's path, or nil if the copy failed.
  ///
  /// **Ownership.** The copy belongs to the caller from the moment the path
  /// reaches Dart. Nothing in this package deletes it: the request it belongs
  /// to is over, and a presenter that swept its own copies would be racing
  /// whatever the caller is doing with them. A caller that is finished should
  /// delete the file, and deleting it is always safe -- the original is
  /// untouched. Anything left behind sits in the app's `tmp`, which iOS purges
  /// between launches when it wants the space, so a caller that forgets leaks
  /// disk until the next launch rather than for ever.
  ///
  /// Each request gets its own subdirectory, so two files of the same name
  /// picked by two requests do not collide. Two of the same name inside one
  /// request still can -- a picker can return `a/report.pdf` and
  /// `b/report.pdf` -- so a name already taken is suffixed rather than
  /// overwritten.
  private func copyIntoTemporaryDirectory(_ url: URL, id: Int64) -> String? {
    let scoped = url.startAccessingSecurityScopedResource()
    defer {
      if scoped {
        url.stopAccessingSecurityScopedResource()
      }
    }

    let directory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
      .appendingPathComponent("cupertino_ui_alt/file_picker/\(id)", isDirectory: true)
    do {
      try FileManager.default.createDirectory(
        at: directory,
        withIntermediateDirectories: true
      )
    } catch {
      return nil
    }

    let destination = Self.unusedURL(
      in: directory,
      named: url.lastPathComponent.isEmpty ? "file" : url.lastPathComponent
    )

    // Coordinated, not a bare `copyItem`: a file the user picked out of iCloud
    // Drive may not be on the device yet, and coordinating the read is what
    // makes the system fetch it before the copy rather than copying a
    // placeholder.
    var coordinationError: NSError?
    var copyError: Error?
    NSFileCoordinator().coordinate(
      readingItemAt: url,
      options: [.withoutChanges],
      error: &coordinationError
    ) { readable in
      do {
        try FileManager.default.copyItem(at: readable, to: destination)
      } catch {
        copyError = error
      }
    }
    guard coordinationError == nil, copyError == nil else {
      return nil
    }
    return destination.path
  }

  // MARK: - Lookup

  /// A URL under [directory] for [name], with a counter inserted before the
  /// extension if that name is already taken.
  private static func unusedURL(in directory: URL, named name: String) -> URL {
    let candidate = directory.appendingPathComponent(name)
    guard FileManager.default.fileExists(atPath: candidate.path) else {
      return candidate
    }
    let base = candidate.deletingPathExtension().lastPathComponent
    let extension_ = candidate.pathExtension
    var counter = 1
    while true {
      let suffixed = extension_.isEmpty ? "\(base)-\(counter)" : "\(base)-\(counter).\(extension_)"
      let next = directory.appendingPathComponent(suffixed)
      if !FileManager.default.fileExists(atPath: next.path) {
        return next
      }
      counter += 1
    }
  }

  /// The system's types for a list of bare file extensions.
  ///
  /// An extension the system has no type for is dropped rather than failing the
  /// whole call, which is what `NativeFilePickerRequest.allowedExtensions`
  /// promises. "Has no type" is two cases, not one, and the second is the
  /// interesting one:
  ///
  /// - `UTType(filenameExtension:)` answers nil for an extension that is not
  ///   one at all -- the empty string, `".png"` with the dot still on,
  ///   `"tar.gz"`, anything with a space.
  /// - For a *well-formed* extension nobody has claimed it does not answer nil.
  ///   It mints a **dynamic** type. Measured with `xcrun swiftc` on macOS 27:
  ///   `UTType(filenameExtension: "zzzznotatype")` is
  ///   `dyn.ah62d4rv4ge81y8x4tm1g87dbsv61a3k`, with `isDynamic == true` and
  ///   `isDeclared == false`. Handing that to a picker is worse than handing it
  ///   nothing: it is a type no file on the device conforms to, so the browser
  ///   would show the user an empty list. So `isDynamic` is dropped too.
  ///
  /// Matching is case-insensitive -- `"PNG"` and `"png"` both measured as
  /// `public.png` -- so the caller's casing is left alone.
  ///
  /// `UTType` is UniformTypeIdentifiers, from iOS 14, under this package's iOS
  /// 15 floor, so no availability gate.
  private static func contentTypes(_ extensions: [String]?) -> [UTType] {
    guard let extensions else { return [] }
    var types: [UTType] = []
    for raw in extensions {
      let trimmed = raw.trimmingCharacters(in: .whitespaces)
      guard let type = UTType(filenameExtension: trimmed), !type.isDynamic else { continue }
      if !types.contains(type) {
        types.append(type)
      }
    }
    return types
  }

  /// The rect a popover should point at, in [view]'s coordinates.
  ///
  /// Flutter's anchor is in logical pixels from the top-left of its own view,
  /// which is the same space; a null anchor becomes the host's bottom centre,
  /// which is where a sheet comes from anyway.
  private static func sourceRect(_ anchor: NativeRect?, in view: UIView) -> CGRect {
    guard let anchor else {
      return CGRect(x: view.bounds.midX, y: view.bounds.maxY, width: 0, height: 0)
    }
    return CGRect(
      x: CGFloat(anchor.x ?? 0),
      y: CGFloat(anchor.y ?? 0),
      width: CGFloat(anchor.width ?? 0),
      height: CGFloat(anchor.height ?? 0)
    )
  }

  /// The view controller the picker should be presented from. The same walk
  /// `NativeAlertPresenter` makes, and for the same reason: presenting on a
  /// controller that is itself covered does nothing.
  private static func topViewController() -> UIViewController? {
    let scene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
      ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    var top = scene?.windows.first { $0.isKeyWindow }?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }
}
