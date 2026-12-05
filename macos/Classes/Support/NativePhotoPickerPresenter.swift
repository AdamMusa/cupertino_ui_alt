// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit
import FlutterMacOS
import PhotosUI
import UniformTypeIdentifiers

/// Puts `CupertinoPhotoPicker` up on macOS: a real `PHPickerViewController`
/// where the system has one, and an `NSOpenPanel` filtered to the matching
/// types where it does not.
///
/// Not a platform view in either branch: both are presented by the application
/// over whatever is on screen, so there is nothing to embed and nothing for
/// Flutter to size. One instance handles every picker in the process, keyed by
/// the id the Dart side allocates, which is why `PhotoPickerApi` is set up with
/// no `messageChannelSuffix`.
///
/// ## The macOS 13 split
///
/// `PHPickerViewController`, `PHPickerConfiguration` and `PHPickerFilter` are
/// **macOS 13**, two versions above this package's floor. Measured, because the
/// premise this file was first written against said macOS had no picker at all:
/// `import PhotosUI; let c = PHPickerViewController.self` fails to typecheck
/// against the macOS SDK at `-target arm64-apple-macos11.0` with
/// "'PHPickerViewController' is only available in macOS 13 or newer", and
/// succeeds at `-target arm64-apple-macos13.0`.
///
/// So the real picker is used from 13 and the panel is the substitution below
/// it, gated with `#available(macOS 13.0, *)`. That is the arrangement
/// `NativeComboButtonView` already has for `NSComboButton`, which is macOS 13
/// for the same reason — the difference being that a control can be filtered
/// out of `CupertinoNativeBackend.supportedControls` and fall back to a painted
/// widget, whereas this has to decide at the moment of presentation because a
/// presenter has no `CupertinoNativeControl.viewType` to gate on.
///
/// **Both branches honour the same contract**, and a caller cannot tell which
/// one ran except by what the user was given to browse: paths to copies the
/// caller owns, under the same
/// `tmp/cupertino_ui_alt/photo_picker/<id>/<index>/<name>` layout the iOS
/// presenter uses; an empty list for cancellation; and an asset whose copy
/// fails dropped from the list rather than failing the whole call.
///
/// The one place they differ is what they *are*, and the Dart documentation
/// says so rather than hiding it: a `PHPickerViewController` browses the user's
/// photo library, and an `NSOpenPanel` browses the **file system**. On 11 and
/// 12 a photo that lives only inside Photos.app is not reachable, the user gets
/// a file browser rather than a grid of their moments, and there is no
/// selection maximum to be had (see `truncate(_:to:)`). None of that is true
/// from 13.
///
/// ## Where the copies come from
///
/// The picker branch copies, exactly as iOS does and for the same reason: a
/// `PHPickerResult` is an `NSItemProvider`, a promise for an asset that may be
/// hundreds of megabytes, and the file representation it hands over stops
/// existing the moment the completion handler returns.
///
/// The **panel** branch copies too, and that is a deliberate change from
/// `NativeFilePickerPresenter`, which hands back the user's own files because a
/// Mac panel is the powerbox and there is nothing to copy out of. Here the two
/// branches have to be indistinguishable: a caller told it owns the file and
/// may delete it must not, on macOS 12, be deleting the user's photo. So the
/// panel's answer is copied into the same temporary layout and the user's
/// original is left alone.
///
/// **No photo-library authorisation is requested in either branch**, and
/// `Photos` is not imported — only `PhotosUI`. `PHPickerConfiguration()`, the
/// no-library initialiser, is what keeps it that way; the one thing that would
/// change it is `PHPickerConfiguration(photoLibrary:)`.
///
/// ## Modality
///
/// A sheet on the Flutter window in both branches — `presentAsSheet` for the
/// picker, `beginSheetModal(for:)` for the panel — which is what every other
/// presenter here does. Deliberately not `runModal`: that spins a nested run
/// loop on the platform thread the Flutter engine delivers channel messages on,
/// so every other message to and from Dart would stop until the user dismissed
/// it.
final class NativePhotoPickerPresenter: NSObject, PhotoPickerApi {
  private let registrar: FlutterPluginRegistrar
  /// The panels that are up, per request. A panel must be retained for as long
  /// as it is up, or it deallocates mid-animation and closes itself.
  private var panels: [Int64: NSOpenPanel] = [:]
  /// The pickers that are up, per request.
  ///
  /// Typed as the superclass, not as `PHPickerViewController`: a stored
  /// property of the gated type would put `@available(macOS 13.0, *)` on the
  /// whole class, and the panel branch has to compile below 13. Cast back
  /// inside an `#available`.
  private var pickers: [Int64: NSViewController] = [:]
  /// The view controller each picker was presented from, so it can be
  /// dismissed. `NSViewController.dismiss(_:)` is the presenter's method, not
  /// the presented controller's.
  private var hosts: [Int64: NSViewController] = [:]
  /// The picker delegates, which nothing else holds.
  ///
  /// `PHPickerViewController.delegate` is `weak` — the compiler says so, and
  /// says it loudly: assigning a freshly made delegate without keeping it warns
  /// "instance will be immediately deallocated because property 'delegate' is
  /// 'weak'". Measured, by writing exactly that and reading the diagnostic. A
  /// picker whose delegate has gone is a sheet that can never answer.
  private var delegates: [Int64: NSObject] = [:]
  /// How to complete a request that this package took down itself, per request.
  ///
  /// No delegate method and no panel handler fires for a dismissal this package
  /// made, so the pending `present` would otherwise never complete. One entry
  /// per interface that is up, in either branch, cleared when it answers.
  private var cancellations: [Int64: () -> Void] = [:]
  /// The loads still in flight, per request.
  ///
  /// The picker closes as soon as the user has chosen, so there is a window in
  /// which the picker is gone and a large video is still being copied. During
  /// it the request is in here and not in `pickers` or `panels`, which is what
  /// lets `dismiss(id:)` still mean something.
  private var loading: [Int64: Load] = [:]

  init(messenger: FlutterBinaryMessenger, registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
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

    // Clamped once, here, and handed to whichever branch runs, rather than
    // derived twice. Not defensive tidiness: measured with `xcrun swiftc` on
    // macOS 27, `PHPickerViewController(configuration:)` with
    // `selectionLimit == -1` calls `abort()` out of
    // `-[PHPickerViewController initWithConfiguration:]` by way of
    // `PhotoFoundation`'s assertion handler, so a negative limit from a caller
    // driving `PhotoPickerApi` directly would take the app down. It becomes the
    // default instead. 0 is passed through untouched -- it is the framework's
    // own "no limit" -- and 1 is the framework's default, measured as the value
    // a fresh `PHPickerConfiguration` reports.
    let raw = request.selectionLimit ?? 1
    let limit = raw < 0 ? 1 : Int(raw)

    if #available(macOS 13.0, *) {
      if presentPicker(id: id, limit: limit, request: request, completion: completion) {
        return
      }
      // Fell through: there was no view controller to present a sheet from.
      // The panel can still manage, because it can open as a free-standing
      // window, so that is tried rather than answering nothing.
    }
    presentPanel(id: id, limit: limit, request: request, completion: completion)
  }

  func dismiss(id: Int64) throws {
    if #available(macOS 13.0, *), let picker = pickers[id] {
      hosts[id]?.dismiss(picker)
      answerCancelled(id: id)
      return
    }
    if let panel = panels[id], panel.isVisible {
      // `cancel(nil)` for both forms, sheet and free-standing: measured for
      // `NativeFilePickerPresenter` on macOS 27, it runs the completion handler
      // with response 0 (`NSApplication.ModalResponse.cancel`) either way and
      // takes a sheet down, so the pending `present` completes with the empty
      // list rather than hanging.
      panel.cancel(nil)
      return
    }
    // Whatever was up is already gone and the copies are still being made. The
    // caller has said it no longer wants the result, so the loads are cancelled
    // and the call completes as the cancellation it is. Anything already copied
    // is dropped rather than returned: a partial list after an explicit
    // dismissal would read as "the user picked these".
    loading.removeValue(forKey: id)?.cancel()
  }

  /// Completes a request whose interface this package took down.
  private func answerCancelled(id: Int64) {
    cancellations.removeValue(forKey: id)?()
  }

  // MARK: - macOS 13 and up: the real picker

  /// Puts a `PHPickerViewController` up as a sheet, answering whether it went.
  ///
  /// False means there was nothing to present from — an app whose Flutter view
  /// is not in a window yet — and the caller falls back to the panel, which can
  /// open free-standing. Everything else about this branch is the iOS
  /// presenter's behaviour, down to the temporary layout.
  @available(macOS 13.0, *)
  private func presentPicker(
    id: Int64,
    limit: Int,
    request: NativePhotoPickerRequest,
    completion: @escaping (Result<[String], Error>) -> Void
  ) -> Bool {
    guard let host = hostViewController() else { return false }

    var configuration = PHPickerConfiguration()
    configuration.selectionLimit = limit
    configuration.filter = Self.pickerFilter(request.filters)

    let picker = PHPickerViewController(configuration: configuration)
    // Before the sheet goes up, not after, for the reason NativeAlertPresenter
    // gives: setting it afterwards shows the sheet in the system's appearance
    // for a frame and then repaints, which reads as a flash. Nil leaves it
    // following the window, which is what an app that pinned no brightness
    // should get. The picker's grid is drawn out of process, so this reaches
    // the frame AppKit draws in-process and may not reach the grid itself.
    if let appearance = BrightnessCodec.appearance(request.brightness) {
      picker.view.appearance = appearance
    }

    // `request.anchor` is unused, and there is nothing to use it for: a sheet
    // is centred on its parent window's title bar and takes no rect to point
    // at. The field is on the request because the iOS pickers can be popovers
    // on iPad.

    var answered = false
    let answer: ([PHPickerResult]) -> Void = { [weak self] results in
      guard !answered else { return }
      answered = true
      guard let self else {
        completion(.success([]))
        return
      }
      self.pickers.removeValue(forKey: id)
      self.hosts.removeValue(forKey: id)
      self.delegates.removeValue(forKey: id)
      self.cancellations.removeValue(forKey: id)
      guard !results.isEmpty else {
        completion(.success([]))
        return
      }
      self.load(results, id: id, completion: completion)
    }

    let delegate = PhotoPickerDelegate { [weak self] picker, results in
      // The picker does not dismiss itself, and nothing else will: this is the
      // only place it can be taken down. Done before the results are read so
      // the sheet starts closing at once rather than after the first copy.
      self?.hosts[id]?.dismiss(picker)
      answer(results)
    }
    picker.delegate = delegate

    pickers[id] = picker
    hosts[id] = host
    delegates[id] = delegate
    // Remembered so `dismiss(id:)` can answer through the same guard rather
    // than through a second one.
    cancellations[id] = { answer([]) }

    // `presentAsSheet` sizes the sheet from the view controller's *view*, not
    // from its `preferredContentSize`, and the picker's view has no frame
    // until something gives it one. Measured on macOS 27.0.1: a picker that
    // advertises 780x620 comes up as a 148x96 sheet -- its view's autolayout
    // fitting size with no content -- in which the picker's own toolbar items
    // overlap and there is no room for a photo grid. See #106.
    //
    // So the size the picker asks for is passed on rather than invented here,
    // clamped to the window the sheet is attached to because AppKit does not
    // clamp it: measured, a 780x620 sheet hangs over a 400x300 window.
    picker.view.setFrameSize(Self.sheetSize(for: picker, over: host))
    host.presentAsSheet(picker)
    return true
  }

  /// How big the picker's sheet should be: the size it asks for, never wider
  /// or taller than the window it is attached to.
  ///
  /// Both numbers are the system's. `preferredContentSize` is the picker's own
  /// opinion -- 780x620 on macOS 27.0.1 -- and the clamp is the host window's
  /// content rect, so nothing here is a guessed margin. A window that has not
  /// been laid out yet reports nothing to clamp against, and the picker's own
  /// size is used as it stands.
  @available(macOS 13.0, *)
  static func sheetSize(for picker: PHPickerViewController, over host: NSViewController)
    -> NSSize
  {
    var size = picker.preferredContentSize
    // A picker that advertises nothing would otherwise be asked for a zero
    // sheet, which is worse than the collapsed one this fixes.
    if size.width <= 0 || size.height <= 0 {
      size = NSSize(width: 780, height: 620)
    }
    guard let available = host.view.window?.contentLayoutRect.size,
      available.width > 0, available.height > 0
    else {
      return size
    }
    return NSSize(
      width: min(size.width, available.width),
      height: min(size.height, available.height))
  }

  /// The picker's filter for what the Dart side asked for.
  ///
  /// Nil for null or empty, which is the picker's own unfiltered state and is
  /// what `NativePhotoPickerRequest.filters` documents. Not
  /// `any(of: [.images, .videos, .livePhotos])`, which is a different and
  /// narrower thing.
  ///
  /// An empty list never reaches `any(of:)`, because **it aborts**. Measured
  /// with `xcrun swiftc` on macOS 27: `PHPickerFilter.any(of: [])` calls
  /// `abort()` from `+[PHPickerFilter anyFilterMatchingSubfilters:]` by way of
  /// `PhotoFoundation`'s `PFAssertionPolicyAbort` — not an exception that could
  /// be caught, a crash. `any(of: [.images])` is fine, measured, but a single
  /// case is passed through on its own because it is clearer.
  ///
  /// Duplicates are dropped on the generated enum rather than on the built
  /// filters: `PHPickerFilter` is not `Equatable`, so two `.images` could not
  /// be compared once built.
  @available(macOS 13.0, *)
  private static func pickerFilter(_ filters: [NativePhotoFilter]?) -> PHPickerFilter? {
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

  /// The view controller a sheet should be presented from.
  ///
  /// The Flutter view's own window first, not `keyWindow`: an app that is not
  /// frontmost has no key window, and a sheet has to attach to the window the
  /// Flutter content is in rather than to whichever window AppKit lists first.
  /// The same walk the panel branch makes.
  private func hostViewController() -> NSViewController? {
    let window = registrar.view?.window ?? NSApplication.shared.keyWindow
      ?? NSApplication.shared.windows.first(where: { $0.isVisible })
    return window?.contentViewController
  }

  // MARK: - macOS 11 and 12: the panel substitution

  private func presentPanel(
    id: Int64,
    limit: Int,
    request: NativePhotoPickerRequest,
    completion: @escaping (Result<[String], Error>) -> Void
  ) {
    let panel = NSOpenPanel()
    // Set explicitly rather than left at their defaults, which were measured
    // with `xcrun swiftc` on macOS 27 for `NativeFilePickerPresenter` and
    // re-measured here: a fresh NSOpenPanel is canChooseFiles = true,
    // canChooseDirectories = false, allowsMultipleSelection = false,
    // canCreateDirectories = false, treatsFilePackagesAsDirectories = false,
    // allowedContentTypes = [].
    panel.canChooseFiles = true
    // A folder is not a photo, and a panel that let the user choose one would
    // hand back a path to a directory from a call whose answer is assets.
    panel.canChooseDirectories = false
    // A picker for things that already exist has no use for a New Folder
    // button.
    panel.canCreateDirectories = false
    // Measured false, and that is the value this needs: a Live Photo on disk is
    // a `.pvt` *package*, so leaving packages as single items is what lets the
    // user pick one at all rather than being walked into it.
    panel.treatsFilePackagesAsDirectories = false
    // `allowsMultipleSelection` has to agree with the limit, and it is the only
    // lever there is. At 1 the panel genuinely enforces one. At 0 -- no limit --
    // it is on. **Above 1 it is also on and the panel enforces nothing**:
    // AppKit has a flag and no maximum. See `truncate(_:to:)`.
    panel.allowsMultipleSelection = limit != 1
    // Empty means everything, which is also the measured default, so a filter
    // of none needs no special case.
    panel.allowedContentTypes = Self.contentTypes(request.filters)

    // Before the panel goes up, not after, for the reason NativeAlertPresenter
    // gives. In a sandboxed app the panel's browser is drawn by a separate
    // process (com.apple.appkit.xpc.openAndSavePanelService), so an appearance
    // set here reaches the frame AppKit draws in-process and may not reach the
    // file list inside it.
    if let appearance = BrightnessCodec.appearance(request.brightness) {
      panel.appearance = appearance
    }

    var answered = false
    let answer: ([URL]) -> Void = { [weak self] urls in
      guard !answered else { return }
      answered = true
      guard let self else {
        completion(.success([]))
        return
      }
      self.panels.removeValue(forKey: id)
      self.cancellations.removeValue(forKey: id)
      guard !urls.isEmpty else {
        completion(.success([]))
        return
      }
      self.copy(urls, id: id, completion: completion)
    }

    panels[id] = panel
    cancellations[id] = { answer([]) }

    let handler: (NSApplication.ModalResponse) -> Void = { response in
      guard response == .OK else {
        answer([])
        return
      }
      answer(Self.truncate(panel.urls, to: limit))
    }

    if let window = registrar.view?.window ?? NSApplication.shared.keyWindow
      ?? NSApplication.shared.windows.first(where: { $0.isVisible })
    {
      panel.beginSheetModal(for: window, completionHandler: handler)
    } else {
      // Nothing to hang a sheet on -- an app whose Flutter view is not in a
      // window yet, or a background agent. `begin` is the modeless form: a
      // free-standing panel, still non-blocking, still answering through the
      // handler.
      panel.begin(completionHandler: handler)
    }
  }

  /// The first [limit] URLs, or all of them when there is no limit.
  ///
  /// **The panel branch only.** From macOS 13 the real picker enforces
  /// `selectionLimit` itself and none of this applies.
  ///
  /// `NSOpenPanel` has `allowsMultipleSelection` and no maximum, so a limit
  /// above 1 can only be honoured after the fact. The first [limit] in the
  /// panel's own order are kept and the rest dropped. Neither option here is
  /// good: handing back more paths than the caller asked for would break a
  /// caller that sized a grid from the number, and refusing the whole selection
  /// would make the panel's OK button mean "that was wrong, do it again" with
  /// nothing on screen having said so. A silent prefix is the least surprising.
  private static func truncate(_ urls: [URL], to limit: Int) -> [URL] {
    guard limit > 0, urls.count > limit else { return urls }
    return Array(urls.prefix(limit))
  }

  /// The system types for the filters the Dart side asked for. **The panel
  /// branch only**; from macOS 13 the filters go to `PHPickerFilter` instead.
  ///
  /// Empty for null or empty, which the panel reads as "everything" -- measured
  /// as its default -- so a filter of none needs no special case.
  ///
  /// Every type here is a *system* constant, which is what makes this different
  /// from `NativeFilePickerPresenter.contentTypes(_:)`: that one starts from
  /// caller-supplied extensions and has to defend against
  /// `UTType(filenameExtension:)` minting a **dynamic** type for a well-formed
  /// extension nobody has claimed (measured there:
  /// `UTType(filenameExtension: "zzzznotatype")` is
  /// `dyn.ah62d4rv4ge81y8x4tm1g87dbsv61a3k`, `isDynamic == true`). **That
  /// hazard does not apply here at all** -- there is no caller string to
  /// convert. Measured all the same, on macOS 27: `UTType.image`, `.movie` and
  /// `.livePhoto` are each `isDynamic == false, isDeclared == true`.
  ///
  /// What `allowedContentTypes` then actually covers, measured by conformance
  /// rather than assumed:
  ///
  /// - `UTType.image` (`public.image`) covers `public.jpeg`, `public.png`,
  ///   `public.heic`, `public.heif`, `public.tiff`, `com.compuserve.gif`,
  ///   `org.webmproject.webp`, `com.microsoft.bmp`, `public.svg-image`,
  ///   `public.camera-raw-image` and `com.adobe.raw-image`. It does **not**
  ///   cover `com.adobe.pdf`.
  /// - `UTType.movie` (`public.movie`) covers `com.apple.quicktime-movie`,
  ///   `public.mpeg-4`, `public.mpeg`, `public.avi`, `public.mpeg-2-video` and
  ///   `com.apple.protected-mpeg-4-video`.
  /// - **`UTType.video` is the trap and is not used.** `public.mpeg-4` conforms
  ///   to `public.movie` but *not* to `public.video`, which is the raw
  ///   video-stream type: of the six above only `public.mpeg-2-video` conforms
  ///   to it. Filtering on `.video` would hide every `.mp4` and `.mov` on the
  ///   disk, which is to say every video the user has.
  /// - `UTType.audiovisualContent` is not used either: it covers `public.mp3`,
  ///   and a photo picker that offered the user their music would be wrong.
  ///
  /// Live Photos are the case the *panel* cannot do, and the measurement says
  /// why: `com.apple.live-photo` has **no supertypes, no filename extension and
  /// no MIME type at all**, so nothing an ordinary user has on disk conforms to
  /// it -- not `public.heic`, not `com.apple.quicktime-movie`. The one declared
  /// type that does conform is `com.apple.private.live-photo-bundle`, which is
  /// private. So both the abstract type and the public `.pvt` package type
  /// (`com.apple.live-photo-bundle`, measured `isDeclared == true`,
  /// `preferredFilenameExtension == "pvt"`, a `com.apple.package`) are asked
  /// for: the bundle because it is the only thing a user could plausibly have
  /// in the file system, the abstract type because it is the system's own name
  /// for the concept and costs nothing. A Live Photo *inside* the photo library
  /// is not a file and is not reachable either way, which is the substitution
  /// showing through -- and which is why this paragraph is about macOS 11 and
  /// 12 rather than about macOS.
  ///
  /// `UTType` is UniformTypeIdentifiers, from macOS 11, which is this package's
  /// floor, so no availability gate. `UTType.livePhoto` is macOS 11 too.
  private static func contentTypes(_ filters: [NativePhotoFilter]?) -> [UTType] {
    guard let filters, !filters.isEmpty else { return [] }
    var types: [UTType] = []
    func add(_ type: UTType?) {
      guard let type, !types.contains(type) else { return }
      types.append(type)
    }
    for filter in filters {
      switch filter {
      case .images:
        add(.image)
      case .videos:
        add(.movie)
      case .livePhotos:
        add(.livePhoto)
        add(UTType("com.apple.live-photo-bundle"))
      }
    }
    return types
  }

  // MARK: - Turning what was chosen into paths Dart can open

  /// One request's worth of concurrent copies.
  ///
  /// Every mutation happens on the main queue -- `NSItemProvider` completion
  /// handlers arrive on arbitrary queues, and this is an AppKit presenter whose
  /// every other member is main-queue-only, so funnelling is both correct and
  /// the smaller change. The panel branch is already on the main queue and
  /// drives this the same way.
  private final class Load {
    init(count: Int, completion: @escaping (Result<[String], Error>) -> Void) {
      paths = Array(repeating: nil, count: count)
      remaining = count
      self.completion = completion
    }

    /// One slot per chosen asset, filled in place rather than appended, so the
    /// answer keeps the order the user chose in however the copies interleave.
    /// A slot that stays nil is an asset that did not come through and is left
    /// out of the answer.
    private var paths: [String?]
    private var remaining: Int
    private var completion: ((Result<[String], Error>) -> Void)?
    /// The `Progress` each `loadFileRepresentation` handed back, so that
    /// `dismiss(id:)` can stop a download the caller has stopped waiting for.
    /// Empty in the panel branch, which has nothing to download.
    var progresses: [Progress] = []

    /// Records one slot and answers if that was the last one outstanding.
    /// Answers whether the request is now finished.
    func finish(index: Int, path: String?) -> Bool {
      guard completion != nil else { return true }
      paths[index] = path
      remaining -= 1
      guard remaining <= 0 else { return false }
      completion?(.success(paths.compactMap { $0 }))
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

  /// This request's directory under the app's temporary directory.
  ///
  /// The same layout the iOS presenter uses, deliberately:
  /// `cupertino_ui_alt/photo_picker/<id>/<index>/<name>`. Each asset gets its
  /// own numbered subdirectory, which is the whole collision story -- two items
  /// can genuinely arrive with one name, and a directory per index needs no
  /// `fileExists` check to find a free one, so there is no race between
  /// concurrent copies and the user's own file name survives intact.
  private static func directory(id: Int64, index: Int) -> URL {
    URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
      .appendingPathComponent("cupertino_ui_alt/photo_picker/\(id)/\(index)", isDirectory: true)
  }

  /// Copies every picked asset out of its item provider and completes with the
  /// paths. The macOS 13 branch.
  ///
  /// An asset whose load or copy fails is left out, so a caller handed fewer
  /// paths than the user chose knows that is what happened; failing the whole
  /// call would throw away the assets that did come through. The loads run
  /// concurrently because that is how `NSItemProvider` works -- there is no
  /// serial form -- and `Load` is what makes the answer deterministic anyway.
  @available(macOS 13.0, *)
  private func load(
    _ results: [PHPickerResult],
    id: Int64,
    completion: @escaping (Result<[String], Error>) -> Void
  ) {
    let state = Load(count: results.count, completion: completion)
    loading[id] = state

    for (index, result) in results.enumerated() {
      let provider = result.itemProvider
      guard let identifier = Self.typeIdentifier(for: provider) else {
        // Nothing loadable was registered. Recorded as a miss rather than
        // skipped, or the count would never reach zero.
        _ = finish(id: id, index: index, path: nil)
        continue
      }
      let slot = Self.directory(id: id, index: index)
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
        // returned, `fileExists` was false. A path kept across that boundary is
        // valid for microseconds.
        //
        // `loadDataRepresentation` is the alternative and is the wrong one
        // here: it answers the bytes in memory (measured, same probe, 342
        // bytes), which for a 4K video is the allocation this whole file exists
        // to avoid.
        //
        // Nothing is wrapped in `NSFileCoordinator` and nothing is
        // security-scoped: this URL is a plain file the system has already
        // materialised in the app's own temporary directory. The iCloud fetch,
        // when there is one, happens *before* this closure runs -- it is what
        // the returned `Progress` is reporting -- so by here the bytes are
        // local. (That last part is PhotosUI's documented behaviour and could
        // not be verified without a Mac signed into an iCloud photo library.)
        let path = url.flatMap {
          Self.copyItem($0, into: slot, named: suggested, type: identifier)
        }
        DispatchQueue.main.async {
          _ = self?.finish(id: id, index: index, path: path)
        }
      }
      state.progresses.append(progress)
    }
  }

  /// Copies every file the panel chose and completes with the paths. The
  /// macOS 11 and 12 branch.
  ///
  /// Copied rather than handed over as-is, which is where this parts company
  /// with `NativeFilePickerPresenter`: the panel's URLs *are* the user's own
  /// files and would be perfectly readable, but a caller that has been told it
  /// owns the file and may delete it must get the same thing on 12 as on 13. So
  /// the original is left alone and the copy is what travels.
  ///
  /// Synchronous, unlike the picker branch: there is no item provider and no
  /// download, just a file on a disk the panel has already authorised. The same
  /// `Load` collects it so that the two branches cannot drift.
  private func copy(
    _ urls: [URL],
    id: Int64,
    completion: @escaping (Result<[String], Error>) -> Void
  ) {
    let state = Load(count: urls.count, completion: completion)
    loading[id] = state
    for (index, url) in urls.enumerated() {
      let path = Self.copyItem(
        url,
        into: Self.directory(id: id, index: index),
        named: url.lastPathComponent,
        type: nil
      )
      _ = finish(id: id, index: index, path: path)
    }
  }

  /// Records one finished copy, and forgets the request when it was the last.
  private func finish(id: Int64, index: Int, path: String?) -> Bool {
    guard let state = loading[id] else {
      // The request is gone: `dismiss(id:)` cancelled it while this one copy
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
  /// reaches Dart, which is word for word what the iOS presenter promises and
  /// is deliberately the same promise. Nothing in this package deletes it: the
  /// request it belongs to is over, and a presenter that swept its own copies
  /// would be racing whatever the caller is doing with them. A caller that is
  /// finished should delete the file, and deleting it is always safe -- the
  /// user's own asset is untouched. Anything left behind sits in the app's
  /// `tmp`, which the system purges when it wants the space.
  ///
  /// `copyItem` rather than a move in both branches: in the picker branch the
  /// source is the system's to delete, and in the panel branch it is the
  /// *user's file* and moving it would be destroying their photo.
  private static func copyItem(
    _ url: URL,
    into directory: URL,
    named suggested: String?,
    type identifier: String?
  ) -> String? {
    do {
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    } catch {
      return nil
    }
    let destination = directory.appendingPathComponent(
      fileName(suggested: suggested, url: url, identifier: identifier)
    )
    do {
      try FileManager.default.copyItem(at: url, to: destination)
    } catch {
      return nil
    }
    return destination.path
  }

  /// What to call the copy.
  ///
  /// `provider.suggestedName` when there is one -- the panel branch passes the
  /// chosen file's own last component, which is the user's name for it -- with
  /// the loaded type's extension put back if it is missing. The URL's own last
  /// component is the last resort and not the first, because in the picker
  /// branch it is not reliably the asset's name: measured, an `NSItemProvider`
  /// built with `NSItemProvider(contentsOf:)` and no suggested name handed over
  /// `JPEG image.jpeg`, a *localised display name* for the type. Measured on a
  /// provider that did have one -- `suggestedName = "IMG_0042.HEIC"` -- the
  /// delivered URL's last component was that name, so on the picker's own path
  /// the two agree and this preference costs nothing.
  private static func fileName(suggested: String?, url: URL, identifier: String?) -> String {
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
    guard let identifier, let extension_ = UTType(identifier)?.preferredFilenameExtension
    else {
      return name
    }
    return "\(name).\(extension_)"
  }

  /// The type identifier to load an asset's file representation for.
  ///
  /// The obvious implementation -- look for `public.image` in
  /// `registeredTypeIdentifiers` -- does not work, and measuring is what says
  /// so. For an `NSItemProvider` over a JPEG, measured with `xcrun swiftc` on
  /// macOS 27, `registeredTypeIdentifiers` was exactly
  /// `["public.jpeg", "public.file-url", "public.url"]`: the *concrete* type
  /// first, the reference types after it, and **`public.image` not in the list
  /// at all**, even though `hasItemConformingToTypeIdentifier("public.image")`
  /// answered true.
  ///
  /// Measured again against a provider built the way an out-of-process picker
  /// extension builds one -- `NSItemProvider()` plus
  /// `registerFileRepresentation(forTypeIdentifier: UTType.heic.identifier, ...)`,
  /// which is the shape a `PHPickerResult` arrives in -- `registeredTypeIdentifiers`
  /// was exactly `["public.heic"]`: the concrete type and **nothing else**. So
  /// searching by conformance is not merely safer than searching by equality,
  /// it is the only thing that works.
  ///
  /// A concrete type is what gets loaded, rather than the abstract
  /// `public.image` that would also have worked (measured: loading
  /// `public.image` off both providers produced the file). Two reasons. It is
  /// the representation the asset actually has, so there is no chance of the
  /// system transcoding on the way out; and it carries a
  /// `preferredFilenameExtension`, which the abstract types do not, so the copy
  /// can be given a sensible name.
  ///
  /// What a *real* `PHPickerResult` registers could not be measured -- that
  /// needs a Mac with a populated photo library and a human to drive the sheet
  /// -- so this depends only on conformance and on a sane ordering, not on any
  /// particular identifier being present. A live photo is expected to register
  /// `com.apple.live-photo` and that case is covered, but **unverified**.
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
}

/// Carries `PHPickerViewControllerDelegate` for
/// `NativePhotoPickerPresenter`, which cannot conform to it itself.
///
/// The protocol is macOS 13 and the presenter has to compile at the package's
/// macOS 11 floor, so the conformance lives on a gated type of its own and the
/// presenter holds one per request. It must be *held*: the compiler warns that
/// an unretained delegate "will be immediately deallocated because property
/// 'delegate' is 'weak'", and a picker whose delegate has gone is a sheet that
/// can never answer.
@available(macOS 13.0, *)
private final class PhotoPickerDelegate: NSObject, PHPickerViewControllerDelegate {
  init(answer: @escaping (PHPickerViewController, [PHPickerResult]) -> Void) {
    self.answer = answer
  }

  private let answer: (PHPickerViewController, [PHPickerResult]) -> Void

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    answer(picker, results)
  }
}
