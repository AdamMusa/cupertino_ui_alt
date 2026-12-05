// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit
import FlutterMacOS
import UniformTypeIdentifiers

/// Puts `CupertinoFilePicker` up as a real `NSOpenPanel` or `NSSavePanel`, as a
/// sheet on the Flutter window.
///
/// Not a platform view: a panel is a window of its own that the application
/// puts up, so there is nothing to embed and nothing for Flutter to size. One
/// instance handles every picker in the process, keyed by the id the Dart side
/// allocates, which is why `FilePickerApi` is set up with no
/// `messageChannelSuffix`.
///
/// **Two classes, not one configuration.** `NSOpenPanel` chooses things that
/// exist and answers `urls`, a list; `NSSavePanel` names a thing that does not
/// exist yet and answers `url`, one. `canChooseFiles`,
/// `canChooseDirectories` and `allowsMultipleSelection` are `NSOpenPanel`'s
/// alone, and the suggested name goes in `NSSavePanel`'s
/// `nameFieldStringValue`. `NSOpenPanel` is a subclass of `NSSavePanel`, which
/// is the only reason one dictionary holds both.
///
/// **No copying, unlike iOS.** A Mac panel is the powerbox: choosing a file in
/// it is what extends the sandbox to that file, for the life of the process,
/// with no scoped-URL dance and nothing to copy. The path it answers is the
/// path the user picked and Dart can open it. The asymmetry with
/// `NativeFilePickerPresenter` on iOS is the platforms', not this package's.
///
/// **Modality.** A sheet on the Flutter window, which is what
/// `NativeAlertPresenter` does here, by `beginSheetModal(for:)`.
/// Deliberately not `runModal`: that spins a nested run loop on the main
/// thread, and the main thread is the platform thread the Flutter engine
/// delivers channel messages on — every other message to and from Dart would
/// stop until the user dismissed the panel, and a Dart `await` that the engine
/// needs to service to make progress would not come back. `beginSheetModal`
/// returns at once and answers through its completion handler, so nothing is
/// blocked.
final class NativeFilePickerPresenter: NSObject, FilePickerApi {
  private let registrar: FlutterPluginRegistrar
  /// Typed as the superclass so that both panels live here. The panel must be
  /// retained for as long as it is up, or it deallocates mid-animation and
  /// closes itself.
  private var presented: [Int64: NSSavePanel] = [:]

  init(messenger: FlutterBinaryMessenger, registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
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
      // one. Without it there would be no way to take this panel down again, so
      // there is nothing worth presenting.
      completion(.success([]))
      return
    }

    let mode = request.mode ?? .openFile
    let types = Self.contentTypes(request.allowedExtensions)
    let panel: NSSavePanel

    switch mode {
    case .openFile, .openDirectory:
      let open = NSOpenPanel()
      // All three are set explicitly rather than left at their defaults.
      // Measured with `xcrun swiftc` on macOS 27: a fresh NSOpenPanel is
      // canChooseFiles = true, canChooseDirectories = false,
      // allowsMultipleSelection = false. So `openFile` happens to match the
      // defaults and `openDirectory` does not, and writing both out is what
      // stops that from being a thing to remember.
      open.canChooseFiles = mode == .openFile
      open.canChooseDirectories = mode == .openDirectory
      open.allowsMultipleSelection = request.allowsMultiple ?? false
      // Default false on NSOpenPanel, measured as above. Left off for files;
      // turned on for a directory, where "choose a folder" very often means
      // "choose or make one", and where AppKit's own New Folder button is the
      // only way the user has to do it.
      open.canCreateDirectories = mode == .openDirectory
      // An extension list is meaningless for a folder: applying it would leave
      // a panel in which nothing is choosable.
      if mode == .openFile {
        open.allowedContentTypes = types
      }
      panel = open
    case .save:
      let save = NSSavePanel()
      // Measured as above: `nameFieldStringValue` starts at "Untitled", not
      // empty, so a null suggestedName already leaves the user the system's own
      // placeholder and there is nothing to invent.
      if let name = request.suggestedName, !name.isEmpty {
        save.nameFieldStringValue = name
      }
      // With a type set, AppKit appends its extension to whatever the user
      // types and offers to hide it. canCreateDirectories is left at its
      // default, measured as true: a save panel has had a New Folder button
      // for as long as it has had a name field.
      save.allowedContentTypes = types
      panel = save
    }

    if let directory = request.initialDirectory {
      panel.directoryURL = URL(fileURLWithPath: directory, isDirectory: true)
    }
    // Before the panel goes up, not after, for the reason NativeAlertPresenter
    // gives: setting it afterwards shows the panel in the system's appearance
    // for a frame and then repaints, which reads as a flash. Nil leaves the
    // panel following the window.
    //
    // In a sandboxed app the panel's browser is drawn by a separate process
    // (com.apple.appkit.xpc.openAndSavePanelService), so an appearance set here
    // reaches the frame AppKit draws in-process and may not reach the file list
    // inside it. Set anyway: it is right where it lands, and nil -- an app that
    // pinned no brightness -- is the common case either way.
    if let appearance = BrightnessCodec.appearance(request.brightness) {
      panel.appearance = appearance
    }

    // `request.anchor` is unused, and there is nothing to use it for. A panel
    // is either a sheet, which AppKit centres on its parent window's title bar,
    // or a free-standing window the window server places; neither takes a rect
    // to point at. The field is on the request because the two iOS pickers in
    // this tranche are popovers on iPad.

    var answered = false
    let answer: ([String]) -> Void = { [weak self] paths in
      guard !answered else { return }
      answered = true
      self?.presented.removeValue(forKey: id)
      completion(.success(paths))
    }

    presented[id] = panel

    let handler: (NSApplication.ModalResponse) -> Void = { response in
      guard response == .OK else {
        answer([])
        return
      }
      answer(Self.paths(from: panel, mode: mode))
    }

    // The Flutter view's own window, not `keyWindow`: an app that is not
    // frontmost has no key window, and a sheet has to attach to the window the
    // Flutter content is in rather than to whichever window AppKit lists first.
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

  func dismiss(id: Int64) throws {
    guard let panel = presented[id], panel.isVisible else { return }
    // `cancel(nil)` for both forms, sheet and free-standing, and it runs the
    // completion handler with `.cancel` so the pending `present` completes with
    // the empty list rather than hanging.
    //
    // Measured with `xcrun swiftc` on macOS 27, because none of this is
    // guessable from the header: `cancel(nil)` on a panel begun with
    // `begin(completionHandler:)` ran the handler with response 0
    // (`NSApplication.ModalResponse.cancel`), and on one begun with
    // `beginSheetModal(for:)` likewise ran the handler with response 0 and took
    // the sheet down. The obvious alternative does not work at all --
    // `panel.perform(Selector(("ok:")))` raises
    // `NSGenericException: -[NSSavePanel ok:] : not implemented` -- so the
    // symmetry in the header is not symmetry in the implementation.
    panel.cancel(nil)
  }

  // MARK: - Reading the answer back out

  /// The paths a panel that was OK'd chose.
  ///
  /// Three result shapes, because there are three modes:
  ///
  /// - `openFile` is `NSOpenPanel.urls`, as many as the user selected.
  /// - `openDirectory` is `NSOpenPanel.urls` filtered to what is actually a
  ///   directory on disk. The filter is belt and braces: with `canChooseFiles`
  ///   off nothing else should be in there, but this is the one fact in this
  ///   file that could not be measured on this machine -- driving the panel to
  ///   OK without a human needs either `ok:`, which raises, or synthesised key
  ///   events, which need accessibility trust the probe does not have
  ///   (`AXIsProcessTrusted()` measured false). So the code does not depend on
  ///   the answer.
  /// - `save` is `NSSavePanel.url`, one path, to a file that does not exist
  ///   yet.
  ///
  /// `URL.path` never carries a trailing slash, measured: a URL built with
  /// `isDirectory: true` has `absoluteString` `file:///private/tmp/x/` and
  /// `path` `/private/tmp/x`. So a directory path handed to Dart is the plain
  /// one `Directory` wants, whichever way the panel built the URL.
  private static func paths(
    from panel: NSSavePanel,
    mode: NativeFilePickerMode
  ) -> [String] {
    guard let open = panel as? NSOpenPanel else {
      return panel.url.map { [$0.path] } ?? []
    }
    let urls = open.urls
    guard mode == .openDirectory else {
      return urls.map { $0.path }
    }
    return urls.filter { url in
      (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }.map { $0.path }
  }

  // MARK: - Lookup

  /// The system's types for a list of bare file extensions.
  ///
  /// An extension the system has no type for is dropped rather than failing the
  /// whole call, which is what `NativeFilePickerRequest.allowedExtensions`
  /// promises. "Has no type" is two cases, not one:
  ///
  /// - `UTType(filenameExtension:)` answers nil for something that is not an
  ///   extension at all -- the empty string, `".png"` with the dot still on,
  ///   `"tar.gz"`, anything with a space.
  /// - For a *well-formed* extension nobody has claimed it does not answer nil.
  ///   It mints a **dynamic** type. Measured with `xcrun swiftc` on macOS 27:
  ///   `UTType(filenameExtension: "zzzznotatype")` is
  ///   `dyn.ah62d4rv4ge81y8x4tm1g87dbsv61a3k`, with `isDynamic == true` and
  ///   `isDeclared == false`. Putting that in `allowedContentTypes` is worse
  ///   than putting nothing there: no file on the disk conforms to it, so every
  ///   file in the panel would be greyed out. So `isDynamic` is dropped too.
  ///
  /// Matching is case-insensitive -- `"PNG"` and `"png"` both measured as
  /// `public.png` -- so the caller's casing is left alone.
  ///
  /// An empty result means everything, which is also what an empty
  /// `allowedContentTypes` means: measured as the default on both panels.
  ///
  /// `UTType` is UniformTypeIdentifiers, from macOS 11, which is this package's
  /// macOS floor, so no availability gate. `allowedFileTypes`, the extension
  /// list this would have used before, is deprecated in favour of it.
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
}
