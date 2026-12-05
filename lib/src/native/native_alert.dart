// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../dialog.dart';
/// @docImport '../route.dart';
library;

import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'generated/cupertino_native.g.dart';
import 'native_backend.dart';
import 'native_codec.dart';

/// Which system presentation an alert asks for.
enum CupertinoNativeAlertStyle {
  /// [CupertinoAlertDialog] -> `UIAlertController` with
  /// `UIAlertController.Style.alert`, or `NSAlert` as a window sheet.
  alert,

  /// [CupertinoActionSheet] -> `UIAlertController` with
  /// `UIAlertController.Style.actionSheet`.
  ///
  /// AppKit has no action sheet, so macOS presents an `NSAlert` here too: it
  /// is the one modal the platform has, and a Mac app asking the user to pick
  /// between a few titled choices gets exactly that.
  actionSheet,
}

/// How the system should draw one button of a native alert.
enum CupertinoNativeAlertActionStyle {
  /// `UIAlertAction.Style.default` / an ordinary `NSAlert` button.
  normal,

  /// `UIAlertAction.Style.cancel` / the `NSAlert` button bound to Escape.
  cancel,

  /// `UIAlertAction.Style.destructive`, drawn in red.
  destructive,
}

/// One button of a native alert, reduced to what the system can present.
@immutable
class CupertinoNativeAlertAction {
  /// Describes one button.
  const CupertinoNativeAlertAction({
    required this.title,
    required this.style,
    required this.enabled,
    required this.preferred,
    required this.onPressed,
  });

  /// The button's label.
  final String title;

  /// How the system should draw it.
  final CupertinoNativeAlertActionStyle style;

  /// Whether it can be tapped.
  final bool enabled;

  /// Whether it is the alert's default button — the one Return triggers and
  /// the system emphasises.
  final bool preferred;

  /// What to run when the user taps it.
  ///
  /// This is the widget's own callback, invoked unchanged, from the dialog
  /// widget's own [BuildContext]. That is the whole reason the Flutter route
  /// stays in the tree: a `Navigator.pop(context)` inside this closure has to
  /// mean what it means upstream.
  final VoidCallback? onPressed;

  /// This button as the native side reads it. The callback does not travel.
  NativeAlertAction toNative() {
    return NativeAlertAction(
      title: title,
      style: switch (style) {
        CupertinoNativeAlertActionStyle.normal => NativeAlertActionStyle.normal,
        CupertinoNativeAlertActionStyle.cancel => NativeAlertActionStyle.cancel,
        CupertinoNativeAlertActionStyle.destructive => NativeAlertActionStyle.destructive,
      },
      enabled: enabled && onPressed != null,
      preferred: preferred,
    );
  }
}

/// A [CupertinoAlertDialog] or [CupertinoActionSheet] reduced to a system
/// alert.
@immutable
class CupertinoNativeAlert {
  /// Describes an alert the system can present.
  const CupertinoNativeAlert({
    required this.style,
    required this.actions,
    this.title,
    this.message,
  });

  /// Which system presentation to use.
  final CupertinoNativeAlertStyle style;

  /// The bold line at the top, if any.
  final String? title;

  /// The body text under the title, if any.
  final String? message;

  /// The buttons, in the order the system should show them.
  final List<CupertinoNativeAlertAction> actions;

  /// This alert as the native side reads it, presented under [id] and pinned
  /// to [brightness].
  NativeAlertRequest toNative({required int id, NativeBrightness? brightness}) {
    return NativeAlertRequest(
      id: id,
      style: switch (style) {
        CupertinoNativeAlertStyle.alert => NativeAlertStyle.alert,
        CupertinoNativeAlertStyle.actionSheet => NativeAlertStyle.actionSheet,
      },
      title: title,
      message: message,
      actions: actions.map((CupertinoNativeAlertAction a) => a.toNative()).toList(growable: false),
      brightness: brightness,
    );
  }
}

/// Presents native alerts and routes the taps back to Dart.
///
/// One [AlertApi] for the whole plugin rather than one per instance, and so no
/// `messageChannelSuffix`: an alert is presented by the application, not
/// embedded in a view, so there is no platform view id to key a channel by.
abstract final class CupertinoNativeAlertChannel {
  static final AlertApi _api = AlertApi();

  /// Presents [alert] and completes with the index of the button the user
  /// tapped, or null if it was dismissed without one.
  static Future<int?> present(
    int id,
    CupertinoNativeAlert alert, {

    /// The appearance the system modal is pinned to, or null to leave it alone.
    ///
    /// Null is the normal case and the point of it: the system's own alert
    /// follows the system's appearance, and forcing one on it because the app
    /// did not name a brightness is the kind of invented default that makes a
    /// native control stop looking native. Only a `CupertinoTheme` that was
    /// given an explicit brightness sends one.
    Brightness? brightness,
  }) {
    return _api.present(
      alert.toNative(
        id: id,
        brightness: brightness == null ? null : NativeCodec.brightness(brightness),
      ),
    );
  }

  /// Takes down the alert presented under [id], if it is still up.
  static Future<void> dismiss(int id) => _api.dismiss(id);
}

/// Presents [alert] as a real system alert for as long as it is in the tree,
/// and paints nothing itself.
///
/// This is how [CupertinoAlertDialog] and [CupertinoActionSheet] render
/// natively. The Flutter route stays exactly where it was, and this widget
/// stays inside it, so the dialog's [BuildContext] is real and its actions'
/// callbacks — which almost always pop that route — keep working unchanged.
/// What goes away is the Flutter-painted alert: UIKit draws it instead, with
/// the system's own material, typography, button metrics, keyboard handling
/// and, from iOS 26, its glass.
///
/// The enclosing route's barrier is suppressed through
/// [CupertinoNativeChromeRoute], because the system alert dims the background
/// itself and two dimmings are darker than one.
class NativeAlertPresenter extends StatefulWidget {
  /// Creates a presenter for [alert].
  const NativeAlertPresenter({super.key, required this.alert});

  /// The alert to present.
  final CupertinoNativeAlert alert;

  @override
  State<NativeAlertPresenter> createState() => _NativeAlertPresenterState();
}

class _NativeAlertPresenterState extends State<NativeAlertPresenter> {
  static int _nextId = 1;

  final int _id = _nextId++;
  bool _presented = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_presented) {
      return;
    }
    _presented = true;
    _present();
    // After the frame, not during it: the barrier is a separate overlay entry
    // and telling it to rebuild from inside a build is the one thing Flutter
    // will not allow. The route's barrier fades in over its own transition, so
    // by the time it would be visible this has already run.
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) {
        CupertinoNativeChromeRoute.suppressBarrier(context);
      }
    });
  }

  Future<void> _present() async {
    final int? index = await _presentOrReport();
    widget.alert.actions.elementAtOrNull(index ?? -1)?.onPressed?.call();
  }

  Future<int?> _presentOrReport() async {
    final int? index = await CupertinoNativeAlertChannel.present(
      _id,
      widget.alert,
      brightness: CupertinoTheme.maybeBrightnessOf(context),
    );
    // Not gated on `mounted`: the callback the index names is the user's, and
    // dropping it because this widget has already gone would swallow the tap.
    // Those callbacks are the ones that pop the route.
    return index;
  }

  @override
  void dispose() {
    // The route was popped from the Dart side — by a barrier tap, by the
    // system back gesture, or by an action's own callback. Whichever it was,
    // the native alert must come down with it.
    CupertinoNativeAlertChannel.dismiss(_id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// A modal route whose Flutter barrier steps aside when the system draws the
/// modal itself.
///
/// [CupertinoDialogRoute] and the route behind [showCupertinoModalPopup] mix
/// this in. A `UIAlertController` dims everything under it as part of its own
/// presentation, so leaving Flutter's [ModalBarrier] dimming as well would
/// double the darkness and make a native alert look wrong next to every other
/// alert on the device.
///
/// The barrier is only given up once something inside the route says the
/// system is drawing it, which is why the decision does not have to be made
/// before the route's content is built.
mixin CupertinoNativeChromeRoute<T> on ModalRoute<T> {
  bool _barrierSuppressed = false;

  /// Whether the system is drawing this modal, so Flutter should not dim.
  ///
  /// The routes that mix this in consult it from their own `barrierColor`.
  /// The mixin cannot override `barrierColor` itself: `ModalRoute` declares it
  /// abstract, so `super.barrierColor` from here has nothing to call, and one
  /// of the two routes satisfies it with a field rather than a getter.
  bool get isNativeChrome => _barrierSuppressed;

  /// Fully transparent, for a route whose modal the system is drawing.
  static const Color transparentBarrier = Color(0x00000000);

  /// Tells the route enclosing [context] that the system is drawing the modal.
  ///
  /// A no-op when there is no such route, so a [CupertinoAlertDialog] shown
  /// some other way — inside a [Stack], say — still works.
  static void suppressBarrier(BuildContext context) {
    final ModalRoute<Object?>? route = ModalRoute.of(context);
    if (route is! CupertinoNativeChromeRoute || route._barrierSuppressed) {
      return;
    }
    route._barrierSuppressed = true;
    // The barrier is an overlay entry of its own, so it has to be told to
    // rebuild; changedInternalState is Flutter's own hook for exactly this.
    route.changedInternalState();
  }
}

/// Whether a native alert can be presented here at all.
///
/// Separate from [CupertinoNativeBackend.shouldRenderNatively] because an
/// alert is not a platform view and so has no [CupertinoNativeControl] entry:
/// there is nothing to embed and nothing to size.
bool cupertinoNativeAlertsAvailable(BuildContext context) {
  if (!CupertinoNativeBackend.isAvailable) {
    return false;
  }
  final CupertinoNativeRendering? scope = CupertinoNativeRendering.maybeOf(context);
  return scope == null || scope.mode != CupertinoNativeRenderingMode.never;
}
