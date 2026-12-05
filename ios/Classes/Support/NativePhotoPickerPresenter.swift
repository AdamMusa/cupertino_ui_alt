// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Flutter
import PhotosUI
import UIKit
import UniformTypeIdentifiers

/// Puts `CupertinoPhotoPicker` up as a real `PHPickerViewController`.
///
/// Not a platform view: the picker is presented by the application over
/// whatever is on screen, in its own remote-hosted view service, so there is
/// nothing to embed and nothing for Flutter to size. One instance handles every
/// picker in the process, keyed by the id the Dart side allocates, which is why
/// `PhotoPickerApi` is set up with no `messageChannelSuffix`.
///
/// **`Photos` is not imported, and no authorisation is requested.** Only
/// `PhotosUI`, which is where `PHPickerViewController`, `PHPickerConfiguration`
/// and `PHPickerFilter` live; nothing here touches `PHPhotoLibrary` or
/// `PHAsset`. That is not an oversight to be tidied up later — it is the point
/// of the class. The picker runs out of process, the user browses their library
/// inside a view service this process cannot see into, and what comes back is
/// only what they chose. The app never gets the library, so there is nothing to
/// authorise and **no `NSPhotoLibraryUsageDescription` is needed**. The one
/// thing that would change that is `PHPickerConfiguration(photoLibrary:)`,
/// which hands the picker a `PHPhotoLibrary` so that `PHPickerResult`s carry
/// usable `assetIdentifier`s — and which puts the app back in the
/// authorisation business. `PHPickerConfiguration()`, the no-library
/// initialiser, is used here deliberately, and the Dart side documents that
/// asset identifiers are therefore not available.
///
/// **The payload is the hard part.** A `PHPickerResult` is not a file. It is an
/// `NSItemProvider`: a promise, fulfilled asynchronously, for an asset that may
/// be hundreds of megabytes and may still be in iCloud. So this presenter does
/// three things the file picker does not have to:
///
/// 1. Chooses a type identifier to load — see `typeIdentifier(for:)`, where a
///    measurement makes the obvious approach wrong.
/// 2. Copies the representation out **inside** the completion handler, because
///    the URL it is handed stops existing the moment that handler returns — see
///    `copy(_:into:named:type:)`.
/// 3. Collects `n` concurrent loads and answers once, with the assets that came
///    through, in the order the user picked them.
///
/// `PHPickerViewController` is iOS 14; this package's floor is iOS 15, so
/// nothing here is gated. `PHPickerFilter.livePhotos` and
/// `PHPickerFilter.any(of:)` are iOS 14 as well.
final class NativePhotoPickerPresenter: NSObject, PhotoPickerApi,
  PHPickerViewControllerDelegate, UIAdaptivePresentationControllerDelegate
{
  private var presented: [Int64: PHPickerViewController] = [:]
  /// The request id each presented controller belongs to.
  ///
  /// `PHPickerViewControllerDelegate` is handed the controller, not the
  /// request, and the controller has nowhere to carry an id. A reverse map by
  /// object identity is the cheap way back. Exactly what
  /// `NativeFilePickerPresenter` does.
  private var ids: [ObjectIdentifier: Int64] = [:]
  /// What to do with what the user picked, per request. Takes the results
  /// rather than paths: turning a `PHPickerResult` into a path is asynchronous,
  /// and the delegate is not the place for it.
  private var answers: [Int64: ([PHPickerResult]) -> Void] = [:]
  /// The loads still in flight, per request.
  ///
  /// The picker closes as soon as the user has chosen, so there is a window in
  /// which the picker is gone and a large video is still being fetched. During
  /// it the request is in here and not in `presented`, which is what lets
  /// `dismiss(id:)` still mean something.
  private var loading: [Int64: Load] = [:]

  init(messenger: FlutterBinaryMessenger) {
    super.init()
    PhotoPickerApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  // MARK: - PhotoPickerApi

  func present(
    request: NativePhotoPickerRequest,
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

    var configuration = PHPickerConfiguration()
    // Clamped, and this is not defensive tidiness: measured with
    // `xcrun swiftc` on macOS 27 (PhotosUI's own macOS 13+ picker, the same
    // framework code), `PHPickerViewController(configuration:)` with
    // `selectionLimit == -1` calls `abort()` out of
    // `-[PHPickerViewController initWithConfiguration:]` by way of
    // `PhotoFoundation`'s assertion handler. A negative limit from a caller
    // driving `PhotoPickerApi` directly would take the app down, so it becomes
    // the default instead. `CupertinoPhotoPicker.pick` asserts on one too.
    //
    // 0 is passed through untouched: it is the framework's own "no limit", and
    // 1 is the framework's default -- measured, a fresh `PHPickerConfiguration`
    // reports `selectionLimit == 1`.
    let limit = request.selectionLimit ?? 1
    configuration.selectionLimit = limit < 0 ? 1 : Int(limit)
    configuration.filter = Self.filter(request.filters)

    let controller = PHPickerViewController(configuration: configuration)
    // The picker's grid is drawn by a remote view service, so an override here
    // reaches the parts UIKit draws in-process and may not reach the grid
    // itself. Set anyway: nil is `.unspecified`, which is the picker following
    // the system, and that is what an app that pinned no brightness should get.
    controller.overrideUserInterfaceStyle =
      BrightnessCodec.userInterfaceStyle(request.brightness)

    var answered = false
    let answer: ([PHPickerResult]) -> Void = { [weak self] results in
      guard !answered else { return }
      answered = true
      guard let self else {
        completion(.success([]))
        return
      }
      if let controller = self.presented.removeValue(forKey: id) {
        self.ids.removeValue(forKey: ObjectIdentifier(controller))
      }
      self.answers.removeValue(forKey: id)
      guard !results.isEmpty else {
        completion(.success([]))
        return
      }
      self.load(results, id: id, completion: completion)
    }
    answers[id] = answer
    presented[id] = controller
    ids[ObjectIdentifier(controller)] = id

    controller.delegate = self

    // A `PHPickerViewController` is a sheet on both iPhone and iPad, so there
    // is normally nothing to point at and `request.anchor` goes unused. The
    // anchor is still honoured if something has made this a popover, because a
    // popover with no source raises.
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
      // `picker(_:didFinishPicking:)` is the only delegate call there is, and
      // it covers Cancel by arriving with an empty array. A sheet can also be
      // dragged down, which is a presentation-controller event rather than a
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
    if let controller = presented[id] {
      guard controller.presentingViewController != nil else {
        answers[id]?([])
        return
      }
      controller.dismiss(animated: true) { [weak self] in
        // The dismissal is this package's, not the user's, so no delegate
        // method fires and the pending `present` would otherwise never
        // complete.
        self?.answers[id]?([])
      }
      return
    }
    // The picker is already gone and the copies are still being made. The
    // caller has said it no longer wants the result, so the loads are cancelled
    // and the call completes as the cancellation it is. Anything already copied
    // is dropped rather than returned: a partial list after an explicit
    // dismissal would read as "the user picked these".
    loading.removeValue(forKey: id)?.cancel()
  }

  // MARK: - PHPickerViewControllerDelegate

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    // The picker does not dismiss itself, unlike `UIImagePickerController`, and
    // nothing else will: this is the only place it can be taken down. Done
    // before the results are read so the sheet starts closing at once rather
    // than after the first copy.
    picker.dismiss(animated: true)
    guard let id = ids[ObjectIdentifier(picker)] else { return }
    answers[id]?(results)
  }

  // MARK: - UIAdaptivePresentationControllerDelegate

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    guard let picker = presentationController.presentedViewController as? PHPickerViewController,
      let id = ids[ObjectIdentifier(picker)]
    else { return }
    answers[id]?([])
  }

  // MARK: - Turning item providers into paths Dart can open

  /// One request's worth of concurrent loads.
  ///
  /// Every mutation happens on the main queue -- `NSItemProvider` completion
  /// handlers arrive on arbitrary queues, and this is a UIKit presenter whose
  /// every other member is main-queue-only, so funnelling is both correct and
  /// the smaller change.
  private final class Load {
    init(count: Int, completion: @escaping (Result<[String], Error>) -> Void) {
      paths = Array(repeating: nil, count: count)
      remaining = count
      self.completion = completion
    }

    /// One slot per picked asset, filled in place rather than appended, so the
    /// answer keeps the order the user picked in however the loads interleave.
    /// A slot that stays nil is an asset that did not come through and is left
    /// out of the answer.
    private var paths: [String?]
    private var remaining: Int
    private var completion: ((Result<[String], Error>) -> Void)?
    /// The `Progress` each `loadFileRepresentation` handed back, so that
    /// `dismiss(id:)` can stop a download the caller has stopped waiting for.
    var progresses: [Progress] = []

    /// Records one slot and answers if that was the last one outstanding.
    /// Answers whether the request is now finished.
    func finish(index: Int, path: String?) -> Bool {
      guard completion != nil else { return true }
      paths[index] = path
      remaining -= 1
      guard remaining <= 0 else { return false }
      let answer = paths.compactMap { $0 }
      completion?(.success(answer))
      completion = nil
      return true
    }

    func cancel() {
      for progress in progresses {
        progress.cancel()
      }
      completion?(.success([]))
      completion = nil
    }
  }

  /// Copies every picked asset into this request's own directory and completes
  /// with the paths.
  ///
  /// An asset whose load or copy fails is left out, so a caller handed fewer
  /// paths than the user chose knows that is what happened; failing the whole
  /// call would throw away the assets that did come through. The loads run
  /// concurrently because that is how `NSItemProvider` works -- there is no
  /// serial form -- and `Load` is what makes the answer deterministic anyway.
  private func load(
    _ results: [PHPickerResult],
    id: Int64,
    completion: @escaping (Result<[String], Error>) -> Void
  ) {
    let state = Load(count: results.count, completion: completion)
    loading[id] = state
    let directory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
      .appendingPathComponent("cupertino_ui_alt/photo_picker/\(id)", isDirectory: true)

    for (index, result) in results.enumerated() {
      let provider = result.itemProvider
      guard let identifier = Self.typeIdentifier(for: provider) else {
        // Nothing loadable was registered. Recorded as a miss rather than
        // skipped, or the count would never reach zero.
        _ = finish(id: id, index: index, path: nil)
        continue
      }
      // Each asset gets its own numbered subdirectory, which is the whole
      // collision story: two items can genuinely arrive with one name -- a
      // burst, or the same photo imported twice -- and `NativeFilePickerPresenter`
      // answers that by suffixing a counter after a `fileExists` check. That
      // check cannot be used here, because these loads complete concurrently on
      // arbitrary queues and two of them would stat the same free name and both
      // take it. A directory per index needs no check and keeps the user's own
      // file name intact, which is the better answer for a reason other than
      // the race.
      let slot = directory.appendingPathComponent("\(index)", isDirectory: true)
      let suggested = provider.suggestedName
      let progress = provider.loadFileRepresentation(forTypeIdentifier: identifier) {
        [weak self] url, _ in
        // **Copied here, inside the handler, and this is the one thing in this
        // file that cannot be moved.** `loadFileRepresentation` hands over a
        // URL the system owns and deletes as soon as this closure returns.
        // Measured with `xcrun swiftc` on macOS 27, loading a `public.image`
        // representation out of an `NSItemProvider` over a JPEG: inside the
        // handler the URL
        // (`.../T/TemporaryItems/.com.apple.Foundation.NSItemProvider.IDQAKC/JPEG image.jpeg`)
        // existed and read back all 342 bytes; half a second after the handler
        // returned, `fileExists` was false. A path kept across that boundary --
        // handed to Dart, or copied from on the main queue -- is valid for
        // microseconds.
        //
        // `loadDataRepresentation` is the alternative and is the wrong one
        // here: it answers the bytes in memory (measured, same probe, 342
        // bytes), which for a 4K video is the allocation this whole file exists
        // to avoid. The brief for this class is paths precisely because the
        // payload can be hundreds of megabytes.
        //
        // Nothing is wrapped in `NSFileCoordinator`, unlike the document
        // picker's copy, and nothing is security-scoped: this URL is a plain
        // file the system has already materialised in the app's own temporary
        // directory. The iCloud fetch, when there is one, happens *before* this
        // closure runs -- it is what the returned `Progress` is reporting and
        // what makes a large load slow -- so by here the bytes are local. (That
        // last part is PhotosUI's documented behaviour and could not be
        // verified without a device with an iCloud library.)
        let path = url.flatMap {
          Self.copy($0, into: slot, named: suggested, type: identifier)
        }
        DispatchQueue.main.async {
          _ = self?.finish(id: id, index: index, path: path)
        }
      }
      state.progresses.append(progress)
    }
  }

  /// Records one finished load, and forgets the request when it was the last.
  private func finish(id: Int64, index: Int, path: String?) -> Bool {
    guard let state = loading[id] else {
      // The request is gone: `dismiss(id:)` cancelled it while this one load
      // was finishing. Cancelling a `Progress` does not unwind a copy that had
      // already been made, so the copy is deleted here rather than left in
      // `tmp` for a path that will never reach Dart.
      if let path {
        try? FileManager.default.removeItem(atPath: path)
      }
      return true
    }
    let done = state.finish(index: index, path: path)
    if done {
      loading.removeValue(forKey: id)
    }
    return done
  }

  /// Copies [url] into [directory], answering the copy's path, or nil if the
  /// copy failed.
  ///
  /// **Ownership.** The copy belongs to the caller from the moment the path
  /// reaches Dart, which is word for word what `NativeFilePickerPresenter`
  /// promises and is deliberately the same promise. Nothing in this package
  /// deletes it: the request it belongs to is over, and a presenter that swept
  /// its own copies would be racing whatever the caller is doing with them. A
  /// caller that is finished should delete the file, and deleting it is always
  /// safe -- the user's own asset is untouched. Anything left behind sits in
  /// the app's `tmp`, which iOS purges between launches when it wants the
  /// space, so a caller that forgets leaks disk until the next launch rather
  /// than for ever.
  ///
  /// The name is `provider.suggestedName` when there is one, with the loaded
  /// type's own extension put back if it is missing. The URL's own last
  /// component is the last resort and not the first, because it is not reliably
  /// the asset's name: measured, an `NSItemProvider` built with
  /// `NSItemProvider(contentsOf:)` and no suggested name handed over
  /// `JPEG image.jpeg`, a *localised display name* for the type rather than
  /// anything the user would recognise. Measured on a provider that *did* have
  /// one -- `suggestedName = "IMG_0042.HEIC"` -- the delivered URL's last
  /// component was that name, so on the picker's own path the two agree and
  /// this preference costs nothing.
  private static func copy(
    _ url: URL,
    into directory: URL,
    named suggested: String?,
    type identifier: String
  ) -> String? {
    do {
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    } catch {
      return nil
    }
    let destination = directory.appendingPathComponent(
      Self.fileName(suggested: suggested, url: url, identifier: identifier)
    )
    do {
      try FileManager.default.copyItem(at: url, to: destination)
    } catch {
      return nil
    }
    return destination.path
  }

  /// What to call the copy.
  private static func fileName(suggested: String?, url: URL, identifier: String) -> String {
    // `lastPathComponent` as a name, not as a path: a suggestedName with a
    // slash in it would otherwise write outside the slot directory.
    let raw = (suggested?.isEmpty == false ? suggested : nil) ?? url.lastPathComponent
    let name = URL(fileURLWithPath: raw).lastPathComponent
    guard !name.isEmpty, name != ".", name != ".." else {
      return "asset"
    }
    guard URL(fileURLWithPath: name).pathExtension.isEmpty else {
      return name
    }
    // Measured: `UTType.jpeg.preferredFilenameExtension` is `jpeg`,
    // `UTType.heic`'s is `heic`, `UTType.quickTimeMovie`'s is `mov`. The
    // abstract classes have none -- `UTType.image`, `.movie` and `.livePhoto`
    // all answer nil -- which is a second reason `typeIdentifier(for:)` picks a
    // concrete registered type rather than loading `public.image`.
    guard let extension_ = UTType(identifier)?.preferredFilenameExtension else {
      return name
    }
    return "\(name).\(extension_)"
  }

  // MARK: - Lookup

  /// The type identifier to load an asset's file representation for.
  ///
  /// The obvious implementation -- look for `public.image` in
  /// `registeredTypeIdentifiers` -- does not work, and measuring is what says
  /// so. For an `NSItemProvider` over a JPEG, measured with `xcrun swiftc` on
  /// macOS 27, `registeredTypeIdentifiers` was exactly
  /// `["public.jpeg", "public.file-url", "public.url"]`: the *concrete* type
  /// first, the reference types after it, and **`public.image` not in the list
  /// at all**, even though `hasItemConformingToTypeIdentifier("public.image")`
  /// answered true. So the list has to be searched by conformance rather than
  /// by equality.
  ///
  /// A concrete type is then what gets loaded, rather than the abstract
  /// `public.image` that would also have worked (measured: loading
  /// `public.image` off that provider produced the JPEG's 342 bytes). Two
  /// reasons. It is the representation the asset actually has, so there is no
  /// chance of the system transcoding on the way out; and it carries a
  /// `preferredFilenameExtension`, which the abstract types do not, so the copy
  /// can be given a sensible name.
  ///
  /// The URL types are stepped over on purpose. `public.file-url` is registered
  /// for anything file-backed and loading *it* answers a URL blob rather than
  /// the asset.
  ///
  /// The same thing was then measured against a provider built the way an
  /// out-of-process picker extension builds one -- `NSItemProvider()` plus
  /// `registerFileRepresentation(forTypeIdentifier: UTType.heic.identifier, ...)`,
  /// which is the shape a `PHPickerResult` arrives in. There
  /// `registeredTypeIdentifiers` was exactly `["public.heic"]`: the concrete
  /// type and **nothing else**, no `public.image` and not even a URL type. So
  /// searching by conformance is not merely safer than searching by equality,
  /// it is the only thing that works. `hasItemConformingToTypeIdentifier`
  /// answered true for `public.image` on that provider too, and loading it by
  /// either `public.image` or `public.heic` produced the file.
  ///
  /// What a *real* `PHPickerResult` registers still could not be measured here
  /// -- that needs a device with a photo library -- so this depends only on
  /// conformance and on a sane ordering, not on any particular identifier being
  /// present. A live photo is expected to register `com.apple.live-photo` and
  /// that case is covered, but **unverified**.
  private static func typeIdentifier(for provider: NSItemProvider) -> String? {
    let wanted: [UTType] = [.image, .movie, .livePhoto, .audiovisualContent]
    let registered = provider.registeredTypeIdentifiers
    for identifier in registered {
      guard let type = UTType(identifier), !type.isDynamic else { continue }
      if wanted.contains(where: { type.conforms(to: $0) }) {
        return identifier
      }
    }
    // Nothing recognisably an asset. Fall back to the first registered type
    // that is data on disk rather than a reference to it, so that a filter of
    // none still hands back whatever the user picked. `public.url` conforms to
    // `public.data` -- measured -- so the URL test has to come first.
    for identifier in registered {
      guard let type = UTType(identifier), !type.isDynamic else { continue }
      if type.conforms(to: .url) || type.conforms(to: .fileURL) { continue }
      if type.conforms(to: .data) || type.conforms(to: .package) {
        return identifier
      }
    }
    return nil
  }

  /// The picker's filter for what the Dart side asked for.
  ///
  /// Nil for null or empty, which is the picker's own unfiltered state and is
  /// what `NativePhotoPickerRequest.filters` documents. Not
  /// `any(of: [.images, .videos, .livePhotos])`, which is a different and
  /// narrower thing: the unfiltered picker offers whatever the library holds,
  /// including anything a future iOS adds.
  ///
  /// A single filter is passed on its own rather than through `any(of:)`, and
  /// an empty list never reaches `any(of:)` at all, because **it aborts**.
  /// Measured with `xcrun swiftc` on macOS 27:
  /// `PHPickerFilter.any(of: [])` calls `abort()` from
  /// `+[PHPickerFilter anyFilterMatchingSubfilters:]` by way of
  /// `PhotoFoundation`'s `PFAssertionPolicyAbort` -- not an exception that
  /// could be caught, a crash. `any(of: [.images])` is fine, measured, but the
  /// single case is passed through anyway because it is clearer.
  ///
  /// Duplicates are dropped on the generated enum rather than on the built
  /// filters: `PHPickerFilter` is not `Equatable`, so two `.images` could not
  /// be compared once built.
  private static func filter(_ filters: [NativePhotoFilter]?) -> PHPickerFilter? {
    guard let filters, !filters.isEmpty else { return nil }
    var seen: [NativePhotoFilter] = []
    for filter in filters where !seen.contains(filter) {
      seen.append(filter)
    }
    let cases: [PHPickerFilter] = seen.map { filter in
      switch filter {
      case .images: return .images
      case .videos: return .videos
      case .livePhotos: return .livePhotos
      }
    }
    guard cases.count > 1 else { return cases.first }
    return .any(of: cases)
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
  /// `NativeFilePickerPresenter` makes, and for the same reason: presenting on
  /// a controller that is itself covered does nothing.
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
