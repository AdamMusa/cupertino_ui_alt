// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'native_backend.dart';
/// @docImport 'native_control.dart';
/// @docImport 'native_presenter.dart';
/// @docImport 'cupertino_file_picker.dart';
library;

import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'generated/cupertino_native.g.dart';
import 'native_codec.dart';
import 'native_presenter.dart';

/// What a [CupertinoPhotoPicker] is allowed to offer.
///
/// `PHPickerFilter` on iOS and on macOS 13 and up, where these are the
/// framework's own three cases. On macOS 11 and 12 there is no `PHPickerFilter`
/// and they are translated into `UTType`s for an `NSOpenPanel` instead, which
/// is not the same thing — see [CupertinoPhotoPicker] for what that
/// substitution costs, and each case below for what it costs that case.
///
/// A list of these is an *or*: `[images, videos]` offers both, which is
/// `PHPickerFilter.any(of:)`. Null or empty means everything the picker
/// offers, which is not the same as naming all three — the picker's own
/// unfiltered state includes anything a future system adds to the library.
enum CupertinoPhotoFilter {
  /// Still images. `PHPickerFilter.images`.
  ///
  /// On the macOS 11 and 12 panel this is `UTType.image`, which — measured, see
  /// the presenter — covers JPEG, PNG, HEIC, HEIF, GIF, TIFF, WebP, BMP, SVG
  /// and camera RAW, and does not cover PDF.
  images,

  /// Videos. `PHPickerFilter.videos`.
  ///
  /// On the macOS 11 and 12 panel this is `UTType.movie` and deliberately not
  /// `UTType.video`: measured, `public.mpeg-4` conforms to `public.movie` but
  /// **not** to `public.video`, so filtering on the latter would hide every
  /// `.mp4` on the disk.
  videos,

  /// Live Photos. `PHPickerFilter.livePhotos`, which narrows the library to
  /// assets that have a video pair.
  ///
  /// Works as it says on iOS and on macOS 13 and up. **It is the case that
  /// barely survives the macOS 11-and-12 panel**, and the honest version is
  /// that there it filters on a file type a user is unlikely to have: a Live
  /// Photo inside the Photos library is not a file in the file system at all,
  /// and the only thing on disk that `com.apple.live-photo` describes is a
  /// `.pvt` bundle. That is a property of the panel substitution rather than of
  /// macOS. The presenter says exactly which types it asks for.
  livePhotos,
}

/// The system's photo picker: `PHPickerViewController` on iOS and on macOS 13
/// and up, and an `NSOpenPanel` filtered to the matching types on macOS 11 and
/// 12, which have no picker.
///
/// One static method, [pick]. Nothing is in the widget tree — the picker is
/// presented by the application over whatever is on screen — which is why
/// this is a static method and not a widget.
///
/// ## Three cases, not two
///
/// | | what the user gets |
/// |---|---|
/// | iOS 15+ | `PHPickerViewController` — their photo library |
/// | macOS 13+ | `PHPickerViewController` — their photo library |
/// | macOS 11–12 | `NSOpenPanel` — **the file system**, which is a substitution |
///
/// The branch is chosen at the moment of presentation, by the native side,
/// because the two macOS cases are one platform; `#available(macOS 13.0, *)` is
/// the whole of it. There is no Dart-side gate for this and
/// [CupertinoNativeBackend.supportedControls] does not mention it: that set is
/// keyed by [CupertinoNativeControl], which is an enum of **platform-view
/// types**, and a presenter has no view type to gate on. So the version split
/// is documented here rather than filtered there.
///
/// Everything below that is not specifically about macOS 11–12 is true of all
/// three.
///
/// ## No photo-library permission is asked for, and none is needed
///
/// This is the single most important thing to know about this class, and it is
/// the whole reason `PHPickerViewController` exists. The picker runs **out of
/// process**: the user browses their library inside a view service the app
/// cannot see into, and what comes back is only what they chose. The app never
/// gets the library, so there is nothing to authorise.
///
/// Concretely: **an app using this needs no `NSPhotoLibraryUsageDescription`
/// in its Info.plist**, this package never calls `PHPhotoLibrary`, and nothing
/// here will ever put a permission alert in front of the user. That is a
/// different deal from the one `UIImagePickerController` offered, and it is why
/// Apple replaced it.
///
/// Two consequences worth planning for. There is no "the user denied photos"
/// state to handle, so there is no API here for one. And because no
/// `PHPhotoLibrary` is handed to the picker, a `PHPickerResult` carries no
/// usable `assetIdentifier`, so this class cannot and does not hand back
/// anything you could look an asset up by later — only the files below.
///
/// ## What you get: paths to copies you own
///
/// [pick] answers file paths, not bytes and not asset references, for the same
/// reason [CupertinoFilePicker.openFiles] does: a chosen asset may be hundreds
/// of megabytes and may not even be on the device yet, so bytes in a channel
/// message would be the wrong shape, and a reference the caller has no right
/// to read would be worse than nothing.
///
/// Each path is a file in the app's temporary directory that the native side
/// copied out of what the user chose, under a subdirectory of its own. **The
/// caller owns it.** Nothing in this package deletes it, because the request it
/// belongs to is over and sweeping it would be racing whatever the caller is
/// doing with it; a caller that is finished should delete the file, and
/// deleting it is always safe, since the user's own asset is untouched.
/// Anything left behind sits in `tmp`, which the system purges when it wants
/// the space, so forgetting leaks disk until then rather than for ever. This is
/// word for word the arrangement [CupertinoFilePicker.openFiles] makes, on
/// purpose.
///
/// **All three cases do this**, the macOS 11–12 panel included, and that last
/// one is a deliberate departure from [CupertinoFilePicker], which hands back
/// the user's own files on macOS because a panel is the powerbox and there is
/// nothing to copy out of. Here a caller must not be able to tell which branch
/// ran: if the panel's own URLs came back, then "you own this file and may
/// delete it" would mean *delete the user's photo* on macOS 12 and *delete a
/// temporary* everywhere else. So the panel's answer is copied too and the
/// user's original is left alone.
///
/// An asset whose copy fails — the load errored, the disk is full, the item
/// went away between the tap and the read — is **left out of the list**, so a
/// caller handed fewer paths than the user chose knows that is what happened.
/// Failing the whole call would throw away the assets that did come through.
///
/// ## On macOS 11 and 12 it is a substitution, not an equivalent
///
/// `PHPickerViewController` is macOS 13. Below that [pick] puts up an
/// `NSOpenPanel` with [CupertinoPhotoFilter] translated into `UTType`s, and
/// that is a genuinely different thing in a way that is not cosmetic: **the
/// panel browses the file system, not the photo library.** The user gets a file
/// browser rooted wherever they last were, not a grid of their moments; a photo
/// that lives only inside Photos.app is not reachable from it at all; the
/// [CupertinoPhotoFilter.livePhotos] filter has almost nothing to match; and
/// the panel cannot enforce a maximum selection count the way
/// `PHPickerConfiguration.selectionLimit` can — see [pick].
///
/// None of that applies from macOS 13, where this is the real picker and
/// behaves as it does on iOS. An app that supports macOS 11 and 12 and whose
/// photo story has to be the real library should not use this there.
///
/// ## Null is not cancellation
///
/// As with every presenter here, and for the reason [isPresenterAvailable]
/// gives: a photo picker reaches outside the app's sandbox and only the
/// operating system can put one up, so there is no fallback. Where there is no
/// native backend — under `flutter test`, on a platform this package has no
/// plugin for, or inside a [CupertinoNativeRendering] scope set to
/// [CupertinoNativeRenderingMode.never] — **nothing opens and [pick] answers
/// null**.
///
/// | | meaning |
/// |---|---|
/// | `null` | no system picker here; nothing opened |
/// | `<String>[]` | the picker opened and the user chose nothing |
/// | a non-empty list | the paths, in the order the picker gave them |
///
/// A caller that treats null and the empty list alike will tell the user they
/// cancelled something that never opened. [isAvailable] is the same question
/// asked ahead of time, which is what to ask before offering the button.
///
/// ## When to reach for something else
///
/// This is deliberately small. It picks existing assets and hands back files,
/// and that is all it does. For capturing from the camera, cropping, image
/// compression or quality limits, thumbnails, picking by album, editing, or
/// anything that needs an asset identifier that survives the call, use
/// [`image_picker`](https://pub.dev/packages/image_picker) — which is
/// flutter.dev's own and is a `PHPickerViewController` underneath — or
/// [`photo_manager`](https://pub.dev/packages/photo_manager) for library
/// browsing in your own UI. This exists so that an app already on this package
/// can ask for a photo without taking another dependency, not as a competitor
/// to either.
abstract final class CupertinoPhotoPicker {
  /// Whether there is a system photo picker to put up here.
  ///
  /// Worth asking before offering the control that opens it: a button that
  /// does nothing is worse than no button. See the class doc for when this is
  /// false.
  ///
  /// True on all of iOS, macOS 13+ and macOS 11–12, and it does not distinguish
  /// them: something opens in every one of the three. It is not the question
  /// "will the user see their photo library?", which is false on macOS 11 and
  /// 12 — read the class doc's table before deciding that the answer here is
  /// the one the app needs.
  static bool isAvailable(BuildContext? context) => isPresenterAvailable(context);

  /// Asks the user for photos or videos.
  ///
  /// `PHPickerViewController` on iOS and on macOS 13 and up, an `NSOpenPanel`
  /// filtered to the matching types on macOS 11 and 12.
  ///
  /// Answers the paths of the chosen assets, `const <String>[]` if the user
  /// cancelled, and **null if there was no picker to show** — see the class
  /// documentation, because an empty list and null are different answers.
  ///
  /// A caller that wants exactly one photo leaves [selectionLimit] at 1 and
  /// reads the first element; there is no single-asset overload, because one
  /// returning `Future<String?>` would have null meaning both "no picker" and
  /// "cancelled" and there is no reason to build that trap.
  ///
  /// ### [selectionLimit]
  ///
  /// How many assets may be chosen. `PHPickerConfiguration.selectionLimit`,
  /// where **0 means no limit** and 1 is the default — measured: a fresh
  /// `PHPickerConfiguration` reports `selectionLimit == 1`. Must not be
  /// negative; a negative limit traps here rather than reaching the native
  /// side, where it would abort the process (`PHPickerViewController`'s
  /// initialiser asserts on one, measured).
  ///
  /// The real picker enforces this itself — on iOS and on macOS 13 and up: at
  /// 1 a tap chooses and closes, and above 1 the picker stops the user
  /// selecting any more.
  ///
  /// **The macOS 11–12 panel cannot.** `NSOpenPanel` has
  /// `allowsMultipleSelection`, a flag, and no maximum. So there a limit of 1
  /// turns the flag off and the panel does enforce it, 0 turns it on, and a
  /// limit **above 1** turns it on and the panel will let the user
  /// command-click as many files as they like — the native side then keeps the
  /// first [selectionLimit] of them, in the panel's own order, and drops the
  /// rest. Handing back more paths than the caller asked for would break a
  /// caller that sized a grid from the number; silently keeping a prefix is the
  /// least surprising of the bad options. It is also the one reason an app that
  /// still supports macOS 12 might prefer to ask for 1 or for 0 — from macOS 13
  /// a limit above 1 is enforced properly and there is nothing to work around.
  ///
  /// ### [filters]
  ///
  /// What may be chosen. Null or empty means everything the picker offers,
  /// which in the two real-picker cases is the library's own idea of everything
  /// rather than the three [CupertinoPhotoFilter] cases put together. More than
  /// one is an *or*. See [CupertinoPhotoFilter] for what each case can and
  /// cannot mean on the macOS 11–12 panel.
  ///
  /// ### [context]
  ///
  /// Read for the theme's brightness, for a [CupertinoNativeRendering] scope
  /// that forbids native rendering, and for the anchor — which is all but dead
  /// here, since this is a sheet in all three cases and a sheet points at
  /// nothing. Null is allowed and costs all three.
  static Future<List<String>?> pick(
    BuildContext? context, {
    int selectionLimit = 1,
    List<CupertinoPhotoFilter>? filters,
  }) async {
    assert(selectionLimit >= 0, 'selectionLimit cannot be negative; 0 means no limit.');
    if (!isPresenterAvailable(context)) {
      return null;
    }
    final int id = nextPresenterId();
    _lastId = id;
    // Only a CupertinoTheme that was given an explicit brightness sends one:
    // the system's own picker follows the system's appearance, and forcing one
    // on it because the app named none is the kind of invented default that
    // makes a native interface stop looking native.
    final Brightness? brightness =
        context == null ? null : CupertinoTheme.maybeBrightnessOf(context);
    return _api.present(
      NativePhotoPickerRequest(
        id: id,
        selectionLimit: selectionLimit,
        filters: filters?.map(_native).toList(),
        anchor: presenterAnchorOf(context),
        brightness: brightness == null ? null : NativeCodec.brightness(brightness),
      ),
    );
  }

  /// Takes the picker this class last opened down, if it is still up.
  ///
  /// The [pick] it belongs to then completes as a cancellation — the empty
  /// list — because from the caller's side nothing was chosen, which is true.
  /// In the two real-picker cases this also cancels any copy still in flight:
  /// the picker closes as soon as the user has chosen, so there is a window in
  /// which the picker is gone and a large video is still being fetched, and a
  /// `dismiss` inside it means the caller has stopped caring about the result.
  /// Anything already copied is deleted rather than returned, so a dismissal
  /// never reads as a partial selection.
  ///
  /// Keyed by nothing, exactly as [CupertinoFilePicker.dismiss] is, and for
  /// the same reason: [pick] is awaited, so a caller that wants to close one
  /// has its own `Future` to hold. This is for the case with no `Future` to
  /// hand — a `dispose` cleaning up after a picker whose `await` it has
  /// already walked away from. A no-op when nothing is up, and harmless when
  /// the id names a picker that has already closed, because the native side
  /// only acts on an id it still holds.
  static Future<void> dismiss() async {
    final int? id = _lastId;
    if (id == null || !isPresenterAvailable(null)) {
      return;
    }
    _lastId = null;
    await _api.dismiss(id);
  }

  static final PhotoPickerApi _api = PhotoPickerApi();

  /// The id of the picker [pick] last built, so that [dismiss] has something
  /// to name. One entry while a picker is up; see [dismiss].
  static int? _lastId;

  static NativePhotoFilter _native(CupertinoPhotoFilter filter) {
    return switch (filter) {
      CupertinoPhotoFilter.images => NativePhotoFilter.images,
      CupertinoPhotoFilter.videos => NativePhotoFilter.videos,
      CupertinoPhotoFilter.livePhotos => NativePhotoFilter.livePhotos,
    };
  }
}
