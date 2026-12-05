// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// What every presenter in this package shares: an id, an anchor, and one
/// answer to the question of what happens where there is no system interface
/// to present.
///
/// The controls in this package all have a composed implementation to fall
/// back on, and that is the whole shape of the package: a `CupertinoSwitch` is
/// a `UISwitch` where there is one and a painted switch everywhere else, and no
/// caller has to ask which. The presenters here break that rule, deliberately.
///
/// A share sheet is the operating system's list of everything installed that
/// can receive this content — AirDrop, Messages, every share extension the user
/// has added. A file picker reaches outside the app's sandbox, which only the
/// system can authorise. Neither is a drawing problem. A package cannot know
/// what is installed and cannot grant itself access, so an imitation would not
/// be a less pretty version of the real thing; it would be a different, broken
/// thing wearing the name. The colour and font pickers could in principle be
/// painted, but a `UIColorPickerViewController` carries the system eyedropper
/// and the user's own saved swatches, and a painted panel would silently lose
/// both.
///
/// So these four do nothing, visibly, where the system interface is not there:
/// no window opens and the call answers null. Null is the signal, documented on
/// every entry point, and it is distinct from the user cancelling — which
/// answers a result that says so. A caller who needs to know before offering
/// the button asks [isPresenterAvailable].
library;

import 'dart:io' show Platform;

import 'package:flutter/widgets.dart';

import 'generated/cupertino_native.g.dart';
import 'native_backend.dart';

/// Whether a system interface can be presented at all.
///
/// False under `flutter test`, on a platform with no native backend linked in,
/// and inside a [CupertinoNativeRendering] scope set to
/// [CupertinoNativeRenderingMode.never] — a subtree pinned to Flutter's own
/// painting has no business opening a system panel either.
///
/// [macOnly] narrows it to macOS. Nothing in this package is a wholly
/// Mac-only presenter -- a share sheet, a colour picker and a font picker all
/// exist on iOS -- but one *mode* is: `CupertinoFilePicker.save`, because
/// nothing on iOS hands an app a path to write to.
bool isPresenterAvailable(BuildContext? context, {bool macOnly = false}) {
  if (!CupertinoNativeBackend.isAvailable) {
    return false;
  }
  if (macOnly && !Platform.isMacOS) {
    return false;
  }
  if (context == null) {
    return true;
  }
  final CupertinoNativeRendering? scope = CupertinoNativeRendering.maybeOf(context);
  return scope == null || scope.mode != CupertinoNativeRenderingMode.never;
}

/// The next id for a presented interface.
///
/// One counter for every presenter rather than one each, so that an id is
/// unique across the plugin and a log line naming one is unambiguous. Ids are
/// never reused inside a run; the native side holds each only while its
/// interface is up.
int nextPresenterId() => _nextPresenterId++;
int _nextPresenterId = 1;

/// Where the widget at [context] is on screen, as the native side wants it:
/// logical pixels from the top-left of the Flutter view.
///
/// This is the rect a popover points at. It matters more than it looks: on
/// iPad a `UIActivityViewController` is a popover and UIKit raises rather than
/// guessing when it has nothing to point at, and `NSSharingServicePicker`
/// shows relative to a rect in a view.
///
/// Null when [context] has no laid-out render object, and null for a context
/// that has left the tree — a caller presenting from an `initState`, or from a
/// widget that has since been disposed. The native
/// side answers a null anchor with the Flutter view's own bottom centre, which
/// is where a phone's sheet comes from anyway, so this is a degradation rather
/// than a failure.
NativeRect? presenterAnchorOf(BuildContext? context) {
  // `mounted` first, and not as a nicety: `findRenderObject` asserts rather
  // than answering null on an element that has left the tree, so a caller who
  // presented from a widget that has since been disposed would get a thrown
  // assertion out of what reads like a query.
  if (context == null || !context.mounted) {
    return null;
  }
  final RenderObject? object = context.findRenderObject();
  if (object is! RenderBox || !object.hasSize || !object.attached) {
    return null;
  }
  final Offset origin = object.localToGlobal(Offset.zero);
  // Not `object.paintBounds.shift(origin)`: a box that has been transformed —
  // inside a scaled or rotated subtree — has a paint bounds in its own
  // coordinates and a size that is not what the screen shows. `localToGlobal`
  // of the two corners is the rect the user actually sees, which is the one a
  // popover should point at.
  final Offset far = object.localToGlobal(object.size.bottomRight(Offset.zero));
  final Rect rect = Rect.fromPoints(origin, far);
  return NativeRect(
    x: rect.left,
    y: rect.top,
    width: rect.width,
    height: rect.height,
  );
}
