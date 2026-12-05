// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'cupertino_color_well.dart';
/// @docImport 'native_backend.dart';
library;

import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'generated/cupertino_native.g.dart';
import 'native_codec.dart';
import 'native_presenter.dart';

/// A colour picker this package has opened, for as long as it is open.
///
/// Returned by [CupertinoColorPicker.show], which answers null where there is
/// no system picker to open. The handle is how a caller closes what it opened:
/// the picker is not in the widget tree, so nothing disposes of it on the
/// caller's behalf, and on macOS it is a free-floating panel that outlives any
/// route.
///
/// A handle is single-use. Once the picker has closed — by the user, by
/// [dismiss], or because something else closed the shared panel — [isOpen] is
/// false for good and [dismiss] does nothing.
class CupertinoColorPickerHandle {
  CupertinoColorPickerHandle._(this.id);

  /// The id the picker was presented under, and the suffix its event channel
  /// is bound to.
  ///
  /// Public because it is the one thing that identifies this picker in a log
  /// line; nothing else in the API takes it.
  final int id;

  /// One [ColorPickerApi] for the whole package, as [AlertApi] is one.
  ///
  /// `present` and `dismiss` both carry the id, so there is nothing for a
  /// per-picker channel suffix to disambiguate. Only the events channel is
  /// keyed by id, because it is the native side doing the calling and it has
  /// to reach one picker's callbacks rather than every picker's.
  static final ColorPickerApi _api = ColorPickerApi();

  bool _open = true;

  /// Whether the picker is still up.
  bool get isOpen => _open;

  /// Closes the picker, if it is still open.
  ///
  /// The caller's `onClosed` still runs: closing from here is a close like any
  /// other, and a caller that cleans up in `onClosed` should not have to
  /// repeat itself at every call to this method. Returns once the native side
  /// has been told, which is before the picker has finished going away.
  Future<void> dismiss() async {
    if (!_open) {
      return;
    }
    await _api.dismiss(id);
  }
}

/// The system's colour picker, opened over whatever is on screen.
///
/// `UIColorPickerViewController` on iOS, the shared `NSColorPanel` on macOS.
/// Neither is a widget and neither is embedded: this is a static method that
/// puts a system interface up and reports what the user does to it. There is
/// no equivalent in `package:cupertino_ui`.
///
/// ```dart
/// final CupertinoColorPickerHandle? picker = CupertinoColorPicker.show(
///   context,
///   initialColor: _strokeColor,
///   title: 'Stroke Color',
///   onChanged: (Color color) => setState(() => _strokeColor = color),
/// );
/// if (picker == null) {
///   // No system picker here. See below.
/// }
/// ```
///
/// ## The colours arrive as the user moves through them
///
/// `onChanged` is called for every colour the user passes over, not only the
/// one they settle on, because that is what both systems report:
/// `UIColorPickerViewController` sends a continuous stream while a finger is
/// dragging the spectrum, and `NSColorPanel` is modeless and has no "done"
/// to coalesce to. A caller painting a live preview needs them; a caller that
/// wants one value takes the last one before `onClosed`.
///
/// Nothing is reported for the colour the picker *opened* on. The caller
/// passed it in and already knows it.
///
/// ## Where there is no system picker
///
/// Off iOS and macOS, under `flutter test`, and wherever
/// [CupertinoNativeBackend] is turned off, this opens nothing and answers
/// null. Null means "there was no system interface here" — it is not the user
/// cancelling, which is `onClosed` after no `onChanged` at all.
///
/// There is deliberately no fallback. A `UIColorPickerViewController` carries
/// the system eyedropper and the user's own saved swatches, and a grid of
/// painted squares would silently lose both while wearing the same name. An
/// app that must let the user pick a colour on a third platform needs a picker
/// of its own.
///
/// See also:
///
///  * [CupertinoColorWell], the embedded control that opens the same system
///    picker from a swatch, and which does have a painted fallback — a swatch
///    is a drawing problem, a picker is not.
abstract final class CupertinoColorPicker {
  /// Whether there is a system colour picker to put up here.
  ///
  /// Worth asking before offering the control that opens it: a button that
  /// does nothing is worse than no button. See the class doc for when this is
  /// false.
  static bool isAvailable(BuildContext? context) => isPresenterAvailable(context);

  /// Opens the system colour picker, or answers null where there is none.
  ///
  /// [onChanged] is called with each colour the user moves through, and
  /// [onClosed] once when the picker goes away — including when it goes away
  /// because [CupertinoColorPickerHandle.dismiss] was called. Exactly one of
  /// the two outcomes happens to every picker this returns a handle for.
  ///
  /// [context] is read synchronously, for three things: whether a system
  /// picker can be presented at all, the rect an iPad popover points at, and
  /// the appearance to pin the picker to if the enclosing [CupertinoTheme] has
  /// named one. It is not held.
  static CupertinoColorPickerHandle? show(
    BuildContext context, {
    required ValueChanged<Color> onChanged,
    VoidCallback? onClosed,

    /// The colour to open on, or null to open on whatever the picker last had.
    ///
    /// Null is not white: on macOS the shared panel holds whatever colour the
    /// application last left in it, and reaching into that is the point of a
    /// shared panel.
    Color? initialColor,

    /// Whether the picker offers an opacity control, or null to leave the
    /// system's own setting alone.
    ///
    /// Null is the honest default and the useful one on macOS, where this is
    /// `NSColorPanel.showsAlpha` — a property of the one panel the whole
    /// application shares. Setting it changes the panel for every other part
    /// of the app until something sets it back, and nothing sets it back:
    /// there is no previous value to restore, because the panel does not say
    /// who set the current one. A caller who does not care about alpha should
    /// therefore pass nothing rather than `false`.
    bool? supportsAlpha,

    /// What the picker is picking a colour *for* — "Stroke Color".
    ///
    /// iOS only. `NSColorPanel`'s window title is the system's own, and this
    /// package does not retitle a window the rest of the application shares.
    String? title,
  }) {
    if (!isPresenterAvailable(context)) {
      return null;
    }
    final int id = nextPresenterId();
    final CupertinoColorPickerHandle handle = CupertinoColorPickerHandle._(id);
    final _ColorPickerCallbacks callbacks = _ColorPickerCallbacks(
      handle: handle,
      onChanged: onChanged,
      onClosed: onClosed,
    );
    // Bound before `present`, not after: the picker can report its first
    // colour the instant it is up, and on macOS taking the shared panel over
    // moves a colour into it straight away.
    ColorPickerEvents.setUp(callbacks, messageChannelSuffix: '$id');
    callbacks.present(
      NativeColorPickerRequest(
        id: id,
        initialColor: NativeCodec.encodeColor(initialColor, context),
        supportsAlpha: supportsAlpha,
        title: title,
        anchor: presenterAnchorOf(context),
        // Null unless the app named a brightness of its own, for the reason
        // CupertinoNativeAlertChannel.present gives: a system panel follows
        // the system's appearance, and forcing one on it because the app said
        // nothing is the invented default that stops a native interface
        // looking native.
        brightness: () {
          final Brightness? brightness = CupertinoTheme.maybeBrightnessOf(context);
          return brightness == null ? null : NativeCodec.brightness(brightness);
        }(),
      ),
    );
    return handle;
  }
}

/// The receiving end of one picker's [ColorPickerEvents] channel.
///
/// Separate from [CupertinoColorPickerHandle] so that `onChanged` and
/// `onClosed` are not public members of the handle: they are the native
/// side's entry points, and a caller invoking them would be telling the handle
/// about a colour the picker never reported.
class _ColorPickerCallbacks implements ColorPickerEvents {
  _ColorPickerCallbacks({
    required this.handle,
    required ValueChanged<Color> onChanged,
    required VoidCallback? onClosed,
  }) : _reportColor = onChanged,
       _reportClosed = onClosed;

  final CupertinoColorPickerHandle handle;

  /// The caller's callbacks, under names the generated interface's own
  /// `onChanged` and `onClosed` methods do not collide with.
  final ValueChanged<Color> _reportColor;
  final VoidCallback? _reportClosed;

  /// Opens the picker, and treats a failure to open as a picker that closed.
  ///
  /// `ColorPickerApi.present` is void by design — the colours come back
  /// through the events channel rather than out of this call — but its future
  /// still has to be watched. A channel error would otherwise surface as an
  /// unhandled async error with nothing tying it to the call that caused it,
  /// and the caller would be left holding a handle for a picker that never
  /// opened.
  void present(NativeColorPickerRequest request) {
    CupertinoColorPickerHandle._api.present(request).then<void>(
      (void _) {},
      onError: (Object error, StackTrace stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'cupertino_ui_alt',
            context: ErrorDescription('while opening the system colour picker'),
          ),
        );
        onClosed();
      },
    );
  }

  @override
  void onChanged(int color) {
    if (!handle.isOpen) {
      // A colour that crossed with the close. The picker is gone and the
      // caller has already been told so; reporting now would run onChanged
      // after onClosed, which the documented order rules out.
      return;
    }
    _reportColor(Color(color));
  }

  @override
  void onClosed() {
    if (!handle.isOpen) {
      return;
    }
    handle._open = false;
    // The id is never reused — see nextPresenterId — so the handler can go
    // for good rather than being left bound to a channel nothing will send on
    // again.
    ColorPickerEvents.setUp(null, messageChannelSuffix: '${handle.id}');
    _reportClosed?.call();
  }
}
