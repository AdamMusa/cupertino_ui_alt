// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'native_backend.dart';
/// @docImport 'native_presenter.dart';
library;

import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'generated/cupertino_native.g.dart';
import 'native_codec.dart';
import 'native_presenter.dart';

/// The system's file picker: `UIDocumentPickerViewController` on iOS,
/// `NSOpenPanel` and `NSSavePanel` on macOS.
///
/// Three static methods, one per thing a file picker is for, because the three
/// are three system classes and not three configurations of one: [openFiles]
/// and [openDirectory] choose something that exists, [save] names something
/// that does not. Each answers what its own mode produces — a list of paths, a
/// single path, a path to write to — and nothing is in the widget tree, which
/// is why these are static methods and not a widget.
///
/// ## Null is not cancellation
///
/// This is the one thing to get right about this class, and the signatures are
/// shaped to make it hard to get wrong.
///
/// A file picker reaches outside the application's sandbox, and only the
/// operating system can authorise that. So this class has no fallback: where
/// there is no native backend — under `flutter test`, on a platform this
/// package has no plugin for, inside a [CupertinoNativeRendering] scope set to
/// [CupertinoNativeRenderingMode.never], or for [save] on iOS, which has no
/// save interface at all — **nothing opens and the call answers null**. See
/// [isPresenterAvailable], which is the question to ask before offering the
/// button.
///
/// Null therefore never means the user said no. Each method says so in its own
/// return type:
///
/// Writing `P` for [CupertinoFilePickerPath]:
///
/// | | no picker | cancelled | chosen |
/// |---|---|---|---|
/// | [openFiles] | `null` | `<String>[]` | the paths |
/// | [openDirectory] | `null` | `P(null)` | `P(path)` |
/// | [save] | `null` | `P(null)` | `P(path)` |
///
/// [openFiles] can say it with a list, because an empty list is not a path and
/// cannot be mistaken for one. The two single-path modes cannot — `null` would
/// have to mean both things — so they answer a [CupertinoFilePickerPath], a box
/// whose presence means the picker ran and whose [CupertinoFilePickerPath.path]
/// is null when the user walked away. A caller who writes
/// `(await CupertinoFilePicker.save(...))?.path` gets a plain `String?` back
/// and has chosen, explicitly, to stop caring about the difference.
///
/// ## What the paths are
///
/// On macOS a path is the file the user picked. Choosing it in the panel is
/// what extends the app's sandbox to it, so it is readable — and for [save],
/// writable — for the life of the process, and the file is the user's own.
///
/// On iOS it is not that, and [openFiles] in particular hands back **a copy**.
/// `UIDocumentPickerViewController` answers security-scoped URLs, whose bytes
/// the process may only touch inside a `startAccessingSecurityScopedResource`
/// pair that Dart has no way to open; a bare path out of one is a path to a
/// file `File.readAsBytes` is not allowed to read. So the native side copies
/// each chosen file into the app's own temporary directory and the path that
/// arrives here is the copy's. The copy is the caller's: see [openFiles] for
/// who deletes it. [openDirectory] on iOS is a different and worse story, and
/// has its own paragraph there.
abstract final class CupertinoFilePicker {
  /// Whether there is a system file picker to put up here.
  ///
  /// Worth asking before offering the control that opens it: a button that
  /// does nothing is worse than no button. See the class doc for when this is
  /// false.
  static bool isAvailable(BuildContext? context) => isPresenterAvailable(context);

  /// Whether [save] can be offered here.
  ///
  /// Separate from [isAvailable] because saving is the one thing in this class
  /// that iOS has no interface for: nothing on iOS hands an app a path to
  /// write to, so [save] answers null there however healthy the backend is.
  static bool isSaveAvailable(BuildContext? context) =>
      isPresenterAvailable(context, macOnly: true);

  /// Asks the user for one or more existing files.
  ///
  /// `UIDocumentPickerViewController(forOpeningContentTypes:)` on iOS,
  /// `NSOpenPanel` with `canChooseFiles` on macOS.
  ///
  /// Answers the chosen paths, `const <String>[]` if the user cancelled, and
  /// **null if there was no picker to show** — see the class documentation,
  /// because an empty list and null are different answers and a caller that
  /// treats them alike will tell the user they cancelled something that never
  /// opened.
  ///
  /// [allowedExtensions] are bare extensions without the dot — `'png'`,
  /// `'pdf'`. Both platforms want their own `UTType` rather than an extension,
  /// and the native side converts each one with
  /// `UTType(filenameExtension:)`. An extension the system has no type for is
  /// **dropped**, and the rest of the call goes ahead: a list of three
  /// extensions of which one is a typo filters on the other two rather than
  /// failing or, worse, showing a picker in which nothing can be chosen. Two
  /// kinds of string are dropped — one that is not an extension at all
  /// (`''`, `'.png'`, `'tar.gz'`) and one that is well formed but that nothing
  /// on the system has claimed. Null or empty means every file. Matching is
  /// case-insensitive.
  ///
  /// ### The copies, on iOS
  ///
  /// Each path is a file in the app's temporary directory that the native side
  /// copied out of the user's document, under a subdirectory of its own. **The
  /// caller owns it.** Nothing in this package deletes it, because the request
  /// it belongs to is over and sweeping it would be racing whatever the caller
  /// is doing with it; a caller that is finished should delete the file, and
  /// deleting it is always safe, since the user's original is untouched.
  /// Anything left behind sits in `tmp`, which iOS purges between launches when
  /// it wants the space, so forgetting leaks disk until the next launch rather
  /// than for ever.
  ///
  /// A file whose copy fails — it went away between the tap and the read, or
  /// the disk is full — is **left out of the list**, so a caller handed fewer
  /// paths than the user chose knows that is what happened. Failing the whole
  /// call would throw away the files that did come through.
  ///
  /// On macOS no copy is made and the paths are the user's own files.
  ///
  /// [context] is read for the anchor, for the theme's brightness, and for a
  /// [CupertinoNativeRendering] scope that forbids native rendering. Null is
  /// allowed and costs all three.
  static Future<List<String>?> openFiles(
    BuildContext? context, {
    bool allowsMultiple = false,
    List<String>? allowedExtensions,
    String? initialDirectory,
  }) async {
    if (!isPresenterAvailable(context)) {
      return null;
    }
    return _api.present(
      _request(
        context,
        mode: NativeFilePickerMode.openFile,
        allowsMultiple: allowsMultiple,
        allowedExtensions: allowedExtensions,
        initialDirectory: initialDirectory,
      ),
    );
  }

  /// Asks the user for one existing directory.
  ///
  /// `UIDocumentPickerViewController(forOpeningContentTypes: [.folder])` on
  /// iOS, `NSOpenPanel` with `canChooseDirectories` on macOS.
  ///
  /// Answers a [CupertinoFilePickerPath] whose path is the directory, or whose
  /// path is null if the user cancelled, and **null if there was no picker to
  /// show**.
  ///
  /// ### What this is worth on iOS
  ///
  /// Less than it looks, and the honest version is this: the path is real and
  /// it is readable, but only because this package is holding a door open, and
  /// it will not hold it past the end of the process.
  ///
  /// There is no copy here — copying a folder tree into `tmp` would be the
  /// wrong answer at any size above trivial, and would throw away the one
  /// thing the user granted, which is access to *that* folder. What the system
  /// hands back is a security-scoped URL, and the sandbox extension it carries
  /// is issued to the whole process: while it is open, an ordinary
  /// `Directory.list` or `File.writeAsBytes` under that path works, knowing
  /// nothing about any of it. So the native side opens the scope and **leaves
  /// it open** — until the app exits, which is the only point at which it can
  /// know the caller is done, because nothing in this protocol says so.
  ///
  /// Two consequences a caller should plan for. The path is good for this run
  /// of the app and no longer: **do not persist it** and expect it to work
  /// after a relaunch — the durable form of a picked folder on iOS is a
  /// security-scoped bookmark, which has no counterpart in this package's
  /// protocol and which a caller who needs one should get from a plugin that
  /// does. And if the system declines the scope, the path still comes back,
  /// because it is the only true thing there is to say about what the user
  /// chose; reads under it then fail with a permission error rather than
  /// quietly returning nothing.
  ///
  /// On macOS none of that applies: the panel is the powerbox, the path is the
  /// user's own folder, and it stays usable for the life of the process with
  /// nothing held open.
  ///
  /// [allowedExtensions] is not taken, because it would mean nothing: a filter
  /// applied to a folder browser leaves the user a panel in which nothing can
  /// be chosen.
  static Future<CupertinoFilePickerPath?> openDirectory(
    BuildContext? context, {
    String? initialDirectory,
  }) async {
    if (!isPresenterAvailable(context)) {
      return null;
    }
    final List<String> paths = await _api.present(
      _request(
        context,
        mode: NativeFilePickerMode.openDirectory,
        initialDirectory: initialDirectory,
      ),
    );
    return CupertinoFilePickerPath(paths.firstOrNull);
  }

  /// Asks the user where to write a file that does not exist yet.
  ///
  /// `NSSavePanel`, and **macOS only**. This answers null on iOS, always, and
  /// opens nothing: iOS has no interface that hands an application a path it
  /// may write to. `UIDocumentPickerViewController(forExporting:)` wants the
  /// finished file up front, which is a different API with a different shape,
  /// and nothing in UIKit has `NSSavePanel`'s name field. Rather than invent
  /// one, this follows the rule the rest of this class follows: where the
  /// system interface is not there, nothing happens and the answer is null.
  /// [isPresenterAvailable] with `macOnly: true` is the same question asked
  /// ahead of time, which is what to ask before showing a Save As… item.
  ///
  /// Otherwise it answers a [CupertinoFilePickerPath] whose path is where to
  /// write, or whose path is null if the user cancelled.
  ///
  /// **The file is not created.** The path names a file that does not exist;
  /// what the panel did was extend the app's sandbox so that the caller may
  /// create it. A path that names a file that *does* exist is one the user
  /// confirmed replacing in the panel itself, so a caller may overwrite it
  /// without asking again.
  ///
  /// [suggestedName] goes in the panel's name field. Null leaves the system's
  /// own placeholder there, which is what an app with nothing to suggest
  /// should get. With [allowedExtensions] set, AppKit appends the first type's
  /// extension to whatever the user types, so the path can carry an extension
  /// the name did not.
  static Future<CupertinoFilePickerPath?> save(
    BuildContext? context, {
    String? suggestedName,
    List<String>? allowedExtensions,
    String? initialDirectory,
  }) async {
    if (!isPresenterAvailable(context, macOnly: true)) {
      return null;
    }
    final List<String> paths = await _api.present(
      _request(
        context,
        mode: NativeFilePickerMode.save,
        allowedExtensions: allowedExtensions,
        suggestedName: suggestedName,
        initialDirectory: initialDirectory,
      ),
    );
    return CupertinoFilePickerPath(paths.firstOrNull);
  }

  static final FilePickerApi _api = FilePickerApi();

  /// The id of the picker each [_request] built, so that [dismiss] has
  /// something to name. One entry while a picker is up; see [dismiss].
  static int? _lastId;

  static NativeFilePickerRequest _request(
    BuildContext? context, {
    required NativeFilePickerMode mode,
    bool allowsMultiple = false,
    List<String>? allowedExtensions,
    String? suggestedName,
    String? initialDirectory,
  }) {
    final int id = nextPresenterId();
    _lastId = id;
    // Only a CupertinoTheme that was given an explicit brightness sends one:
    // the system's own picker follows the system's appearance, and forcing one
    // on it because the app named none is the kind of invented default that
    // makes a native interface stop looking native.
    final Brightness? brightness =
        context == null ? null : CupertinoTheme.maybeBrightnessOf(context);
    return NativeFilePickerRequest(
      id: id,
      mode: mode,
      allowsMultiple: allowsMultiple,
      allowedExtensions: allowedExtensions,
      suggestedName: suggestedName,
      initialDirectory: initialDirectory,
      anchor: presenterAnchorOf(context),
      brightness: brightness == null ? null : NativeCodec.brightness(brightness),
    );
  }

  /// Takes down the picker this class last opened, if it is still up.
  ///
  /// The call it belongs to then completes as a cancellation — an empty list
  /// from [openFiles], a null path from the other two — because from the
  /// caller's side nothing was chosen, which is true.
  ///
  /// Keyed by nothing, unlike the streaming pickers in this tranche, and that
  /// is not an oversight: [openFiles], [openDirectory] and [save] are awaited,
  /// so a caller that wants to close one has its own `Future` to hold and no
  /// use for a handle. This is here for the case that has no `Future` to hand —
  /// a `dispose` that has to clean up after a picker whose `await` it has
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
}

/// One path from a [CupertinoFilePicker] mode that produces at most one, kept
/// in a box so that "the picker ran" and "there was no picker" stay different
/// answers.
///
/// [CupertinoFilePicker.openDirectory] and [CupertinoFilePicker.save] answer a
/// `Future<CupertinoFilePickerPath?>`, which has three states and means three
/// things:
///
/// ```dart
/// final CupertinoFilePickerPath? answer = await CupertinoFilePicker.save(
///   context,
///   suggestedName: 'report.pdf',
///   allowedExtensions: <String>['pdf'],
/// );
/// if (answer == null) {
///   // No system save panel here — iOS, or a platform with no backend. Nothing
///   // opened, so there is nothing to tell the user about.
///   return;
/// }
/// final String? path = answer.path;
/// if (path == null) {
///   // The panel opened and the user cancelled.
///   return;
/// }
/// await File(path).writeAsBytes(bytes);
/// ```
///
/// A caller that genuinely does not care which of the first two happened can
/// collapse them with `(await ...)?.path`, and the `?.` is them saying so.
@immutable
class CupertinoFilePickerPath {
  /// Wraps [path], which is null when the user dismissed the picker without
  /// choosing.
  const CupertinoFilePickerPath(this.path);

  /// The path the user chose, or null if they chose nothing.
  ///
  /// Never an empty string: a picker that answers at all answers a real path.
  final String? path;

  /// Whether the user chose something.
  bool get isChosen => path != null;

  @override
  bool operator ==(Object other) =>
      other is CupertinoFilePickerPath && other.path == path;

  @override
  int get hashCode => path.hashCode;

  @override
  String toString() => 'CupertinoFilePickerPath(${path ?? 'cancelled'})';
}
