// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'native_backend.dart';
library;

import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'generated/cupertino_native.g.dart';
import 'native_codec.dart';
import 'native_presenter.dart';

/// One thing a share sheet is given: some text, a link, or a file.
///
/// Three named constructors rather than a `List<Object>` the package would
/// have to guess at, because neither system treats the three alike. Measured
/// on macOS 27.2: `https://example.com/a` offered as an `NSURL` is accepted by
/// eight sharing services — Add to Reading List, AirDrop, Mail, Messages,
/// Notes, Freeform, Journal and Reminders — and the same characters offered as
/// an `NSString` by five, having lost every service that only knows what to do
/// with a link. A file URL is accepted by four. `UIActivityViewController`
/// draws the same distinction. So a caller says which of the three they have,
/// and the sheet offers what the system really has for it.
@immutable
class CupertinoShareItem {
  /// Plain text — a note, a snippet, a message to pass on.
  const CupertinoShareItem.text(String this.text) : url = null, filePath = null;

  /// A link, shared as a link.
  ///
  /// Takes a [Uri] rather than a string so that what travels is already a
  /// valid URI; it is sent down as [Uri.toString] and parsed back into the
  /// system's own URL type on the other side, because an `NSURL` and a
  /// Flutter [Uri] have no shared representation.
  const CupertinoShareItem.link(Uri this.url) : text = null, filePath = null;

  /// A file on disk, by path.
  ///
  /// The path is handed to the system as a file URL and read by whatever the
  /// user picks, so it has to be a file this process can actually read — a
  /// path inside the app's own container, or one the user has already granted
  /// access to.
  const CupertinoShareItem.file(String this.filePath) : text = null, url = null;

  /// The text, for an item made by [CupertinoShareItem.text].
  final String? text;

  /// The link, for an item made by [CupertinoShareItem.link].
  final Uri? url;

  /// The path, for an item made by [CupertinoShareItem.file].
  final String? filePath;

  /// This item as the native side reads it. Exactly one field is set, which is
  /// how the native side knows which type to build.
  NativeShareItem toNative() {
    return NativeShareItem(text: text, url: url?.toString(), filePath: filePath);
  }
}

/// What the user did with a share sheet.
@immutable
class CupertinoShareResult {
  /// Describes a sheet that has gone away.
  const CupertinoShareResult({required this.completed, this.activityType});

  /// Whether the user actually shared, as against dismissing the sheet.
  ///
  /// This is the field to branch on. It is false for a cancelled sheet, and a
  /// cancelled sheet is a different thing from no sheet at all — which is the
  /// null [CupertinoShareSheet.present] answers.
  final bool completed;

  /// What they shared to: the `UIActivity.ActivityType` raw value on iOS
  /// ("com.apple.UIKit.activity.Mail" and the like), the
  /// `NSSharingService.title` on macOS ("Mail", "AirDrop").
  ///
  /// Null when nothing was chosen, and also when the system declines to say:
  /// iOS reports no activity type for some share extensions, and this reports
  /// that honestly rather than inventing a name for it.
  final String? activityType;

  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is CupertinoShareResult &&
        other.completed == completed &&
        other.activityType == activityType;
  }

  @override
  int get hashCode => Object.hash(completed, activityType);

  @override
  String toString() {
    return 'CupertinoShareResult(completed: $completed, activityType: $activityType)';
  }
}

/// The system share sheet: `UIActivityViewController` on iOS,
/// `NSSharingServicePicker` on macOS.
///
/// An addition to the upstream API surface — `package:cupertino_ui` has no
/// counterpart — and a static method rather than a widget, because nothing
/// about this is in the tree: the system puts the sheet up over the whole
/// application and takes it down again.
///
/// This is one of the four presenters that do not fall back. Everything else
/// in this package paints itself where the native control is missing, but a
/// share sheet is the operating system's own list of everything installed that
/// can receive this content — AirDrop, Messages, every share extension the
/// user has added — and no package can know what that list contains. So where
/// there is no native backend, [present] opens nothing and answers null. See
/// [isPresenterAvailable], which a caller can ask before offering the button
/// at all.
abstract final class CupertinoShareSheet {
  static final ShareApi _api = ShareApi();

  /// The id of the sheet [show] last put up, so that [dismiss] has something
  /// to name.
  static int? _lastId;

  /// Whether there is a system share sheet to put up here.
  ///
  /// Worth asking before offering the button: a share button that does nothing
  /// is worse than no share button. See [CupertinoShareSheet] for when this is
  /// false.
  static bool isAvailable(BuildContext? context) => isPresenterAvailable(context);

  /// Puts the system share sheet up for [items] and completes when it goes
  /// away.
  ///
  /// Answers null when there is no system sheet to present — under
  /// `flutter test`, on a platform with no native backend linked in, and
  /// inside a [CupertinoNativeRendering] scope set to
  /// [CupertinoNativeRenderingMode.never]. Nothing is drawn in that case and
  /// nothing is imitated. A sheet the user dismissed without sharing is not
  /// that: it answers a [CupertinoShareResult] whose
  /// [CupertinoShareResult.completed] is false.
  ///
  /// [context] is both the anchor and the appearance. The widget it belongs to
  /// is the rect the sheet points at, which an iPad needs — there a
  /// `UIActivityViewController` is a popover and UIKit raises rather than
  /// guess — and its [CupertinoTheme]'s brightness, if that theme was given
  /// one explicitly, is what the sheet is pinned to. A theme that named no
  /// brightness leaves the sheet following the system, which is what every
  /// other share sheet on the device does.
  ///
  /// [subject] is the subject line a destination that has one should use, Mail
  /// above all. iOS only: `NSSharingServicePicker` has no equivalent, and a
  /// Mac's sharing services read the subject out of the items themselves.
  ///
  /// [excludedActivityTypes] leaves activities out of the sheet, by
  /// `UIActivity.ActivityType` raw value. iOS only as well, because
  /// `NSSharingServicePicker` filters through a delegate that is handed the
  /// services rather than a list of names, so the same strings cannot be
  /// applied to it blind.
  static Future<CupertinoShareResult?> show(
    BuildContext context, {
    required List<CupertinoShareItem> items,
    String? subject,
    List<String> excludedActivityTypes = const <String>[],
  }) async {
    if (!isPresenterAvailable(context)) {
      return null;
    }
    assert(items.isNotEmpty, 'A share sheet needs at least one item to share.');
    if (items.isEmpty) {
      // Not null: there is a system sheet here, it just has nothing to put in
      // it. Nothing was shared, which is exactly what this says.
      return const CupertinoShareResult(completed: false);
    }
    // Read before the await, while the element is certainly still mounted.
    final Brightness? brightness = CupertinoTheme.maybeBrightnessOf(context);
    final int id = nextPresenterId();
    _lastId = id;
    final NativeShareResult result = await _api.present(
      NativeShareRequest(
        id: id,
        items: items.map((CupertinoShareItem item) => item.toNative()).toList(growable: false),
        subject: subject,
        // Null rather than an empty list: nil means "the caller named nothing
        // here", and an empty exclusion list means the same thing.
        excludedActivityTypes: excludedActivityTypes.isEmpty ? null : excludedActivityTypes,
        anchor: presenterAnchorOf(context),
        brightness: brightness == null ? null : NativeCodec.brightness(brightness),
      ),
    );
    _lastId = null;
    return CupertinoShareResult(
      completed: result.completed ?? false,
      activityType: result.activityType,
    );
  }

  /// Takes down the sheet this class last put up, if it is still up.
  ///
  /// The [show] it belongs to then completes as a dismissal — a
  /// [CupertinoShareResult] whose [CupertinoShareResult.completed] is false —
  /// because from the caller's side nothing was shared, which is true.
  ///
  /// Here for the case that has no `Future` to hand: a `dispose` cleaning up
  /// after a sheet whose `await` it has already walked away from. A no-op when
  /// nothing is up, and harmless when the id names a sheet that has already
  /// gone, because the native side only acts on an id it still holds.
  ///
  /// On macOS below 13 this does nothing and says so rather than appearing to
  /// work: `-[NSSharingServicePicker close]` is macOS 13, and below it there
  /// is no public way to take the picker down.
  static Future<void> dismiss() async {
    final int? id = _lastId;
    if (id == null || !isPresenterAvailable(null)) {
      return;
    }
    _lastId = null;
    await _api.dismiss(id);
  }
}
