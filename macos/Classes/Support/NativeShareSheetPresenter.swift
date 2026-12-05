// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit
import FlutterMacOS

/// Puts `CupertinoShareSheet` up as a real `NSSharingServicePicker`.
///
/// Not a platform view, and not something a package could paint: the picker is
/// assembled from the sharing services the user actually has, and only AppKit
/// knows what they are. Measured on macOS 27.2 with
/// `NSSharingService.sharingServices(forItems:)`: a web link offered as an
/// `NSURL` has eight services, the same characters offered as an `NSString`
/// five, and a file URL four.
///
/// An `NSSharingServicePicker` shows relative to a rect *in a view*, which is
/// what the `registrar` is for — `registrar.view` is the Flutter view, and the
/// anchor the Dart side sends is measured in exactly that view's coordinates.
///
/// One instance handles every picker in the process, keyed by the id the Dart
/// side allocates, which is also why `ShareApi` is set up with no
/// `messageChannelSuffix`: there is no platform view id to key a channel by.
final class NativeShareSheetPresenter: NSObject, ShareApi, NSSharingServicePickerDelegate {
  private let registrar: FlutterPluginRegistrar
  private var open: [Int64: NSSharingServicePicker] = [:]
  private var answers: [Int64: (NativeShareResult) -> Void] = [:]
  /// Which id a picker belongs to. The delegate callback is handed the picker
  /// and nothing else, and `NSSharingServicePicker` has no tag to hang an id
  /// off, so its identity is the key.
  private var ids: [ObjectIdentifier: Int64] = [:]

  init(messenger: FlutterBinaryMessenger, registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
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
      // one. Without it there would be no way to take this picker down again,
      // so there is nothing worth showing.
      completion(.success(nothingShared))
      return
    }
    let items = Self.sharingItems(of: request)
    guard !items.isEmpty, let host = registrar.view else {
      // No items AppKit can carry, or no Flutter view to show relative to.
      // Both are reported as "nothing was shared", because that is what the
      // user sees.
      completion(.success(nothingShared))
      return
    }
    // `request.subject` and `request.excludedActivityTypes` are iOS only and
    // the schema says so: a Mac's sharing services read the subject out of
    // the items themselves, and the picker filters through a delegate that is
    // handed `NSSharingService` objects rather than a list of names.
    //
    // `request.brightness` has nowhere to go here either. An
    // NSSharingServicePicker has no appearance of its own — it is not a view
    // this plugin owns — and the only way to force one would be to set
    // `appearance` on the Flutter view, which would recolour the whole
    // application's content to position a popover. So the picker follows the
    // system, which is what every other share picker on the Mac does.

    var answered = false
    let answer: (NativeShareResult) -> Void = { [weak self] result in
      guard !answered else { return }
      answered = true
      guard let self else { return }
      if let picker = self.open.removeValue(forKey: id) {
        self.ids.removeValue(forKey: ObjectIdentifier(picker))
      }
      self.answers.removeValue(forKey: id)
      completion(.success(result))
    }

    let picker = NSSharingServicePicker(items: items)
    picker.delegate = self
    // Retained until it answers. The picker is a plain NSObject with no owner
    // of its own: dropped here, it would deallocate before the user could
    // pick anything and the popover would close itself.
    open[id] = picker
    ids[ObjectIdentifier(picker)] = id
    answers[id] = answer

    let (rect, edge) = Self.anchor(request.anchor, in: host)
    // AppKit's header says this "must be called on mouseDown". It is called
    // here from a Pigeon message instead, which is the only thing a Flutter
    // plugin can do: the mouse down that opened this went to Flutter's own
    // view and was never an AppKit event for a control. Unverified against a
    // running app.
    picker.show(relativeTo: rect, of: host, preferredEdge: edge)
  }

  func dismiss(id: Int64) throws {
    guard let picker = open[id] else { return }
    if #available(macOS 13.0, *) {
      // `close()` makes the picker report a nil service through the delegate,
      // so the Dart side still gets its answer from the one place that sends
      // it.
      picker.close()
    }
    // Below macOS 13 `NSSharingServicePicker` has no close: nothing in the
    // public API takes the popover down, so the picker stays up until the
    // user deals with it. The deployment floor is macOS 11, so the gate is
    // real rather than decorative.
  }

  // MARK: - Items

  /// The request's items as the types AppKit's sharing services read.
  ///
  /// Exactly one field of a `NativeShareItem` is set, and which one it is
  /// decides the type: an `NSString` is text, an `NSURL` is a link, and a file
  /// URL is a file. Nothing here coerces one into another, because the picker
  /// offers a different set of services for each — the three counts in this
  /// file's own doc comment are what that costs.
  private static func sharingItems(of request: NativeShareRequest) -> [Any] {
    var items: [Any] = []
    for item in request.items ?? [] {
      if let text = item.text {
        items.append(text as NSString)
      } else if let url = item.url {
        // Parsed here because this is the side that knows the rules. A string
        // Foundation will not take is dropped rather than demoted to text,
        // which would quietly change the picker's services; if that leaves
        // nothing, the whole call answers "nothing was shared".
        if let parsed = URL(string: url) {
          items.append(parsed as NSURL)
        }
      } else if let path = item.filePath {
        items.append(URL(fileURLWithPath: path) as NSURL)
      }
    }
    return items
  }

  // MARK: - Anchoring

  /// The rect to show the picker against, in [host]'s own coordinates, and the
  /// edge of it to prefer.
  ///
  /// Flutter sends the anchor in logical pixels from the top-left of its view,
  /// which on macOS is the same unit as an AppKit point. The Flutter view is
  /// flipped, so the two agree on the y axis — but the check stays, because a
  /// view that is not flipped would otherwise put the picker at the far edge.
  ///
  /// The preferred edge is the one *below* the anchor as the user sees it,
  /// which is the side a Mac's share popover comes off a toolbar button. Below
  /// is the larger y in a flipped view and the smaller y in an unflipped one,
  /// so the edge follows the flip too.
  private static func anchor(_ anchor: NativeRect?, in host: NSView) -> (NSRect, NSRectEdge) {
    let edge: NSRectEdge = host.isFlipped ? .maxY : .minY
    guard let anchor else {
      // No anchor: the caller presented from a context with no laid-out
      // render object. The view's bottom centre is the degradation the schema
      // names, and it is where a sheet would come from anyway.
      let y = host.isFlipped ? host.bounds.maxY : host.bounds.minY
      return (NSRect(x: host.bounds.midX, y: y, width: 0, height: 0), edge)
    }
    let x = CGFloat(anchor.x ?? 0)
    let top = CGFloat(anchor.y ?? 0)
    let width = CGFloat(anchor.width ?? 0)
    let height = CGFloat(anchor.height ?? 0)
    let y = host.isFlipped ? top : host.bounds.height - (top + height)
    return (NSRect(x: x, y: y, width: width, height: height), edge)
  }

  // MARK: - NSSharingServicePickerDelegate

  func sharingServicePicker(
    _ sharingServicePicker: NSSharingServicePicker,
    didChoose service: NSSharingService?
  ) {
    guard let id = ids[ObjectIdentifier(sharingServicePicker)] else { return }
    // AppKit sends this once, with the service the user picked or nil if the
    // picker was dismissed — so this is both the answer and the only callback
    // the picker itself makes. `activityType` is the service's title, which is
    // what the schema asks for on this platform.
    //
    // AppKit can say more through `NSSharingServiceDelegate`: whether the
    // chosen service then succeeded, failed, or was cancelled in its own
    // compose window. That is a finer reading of "completed" and it is not
    // used here, because those callbacks come from the service rather than
    // from the picker and this package cannot promise every service sends
    // one — answering from them would risk a `present` that never completes.
    // So on macOS `completed` means the user chose a destination.
    answers[id]?(NativeShareResult(completed: service != nil, activityType: service?.title))
  }
}
