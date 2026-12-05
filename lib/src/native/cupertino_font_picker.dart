// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'native_presenter.dart';
library;

import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'generated/cupertino_native.g.dart';
import 'native_codec.dart';
import 'native_presenter.dart';

/// A font as the system's own picker describes it: names and numbers rather
/// than a font object.
///
/// Neither `UIFontDescriptor` nor `NSFont` has a Flutter counterpart, and a
/// [TextStyle] cannot be built from either without going through names and
/// numbers anyway, so this is the part of the selection Flutter can act on.
/// [toTextStyle] does the last step.
@immutable
class CupertinoFontSelection {
  /// Describes a font by the names and numbers a picker reports.
  const CupertinoFontSelection({
    this.familyName,
    this.postScriptName,
    this.size,
    this.bold = false,
    this.italic = false,
  });

  /// The family, which is the string [TextStyle.fontFamily] takes.
  ///
  /// This is the family and not the face: "Helvetica Neue Condensed Black" is
  /// reported here as `Helvetica Neue`, with `HelveticaNeue-CondensedBlack` in
  /// [postScriptName]. Measured on macOS 27 with `NSFont`: that face's
  /// `familyName` is `Helvetica Neue`, its `fontName` is
  /// `HelveticaNeue-CondensedBlack`, and `NSFontManager.availableMembers` lists
  /// fourteen faces under the one family.
  final String? familyName;

  /// The face within the family, as the system names it — the PostScript name.
  ///
  /// Carried because a family plus a weight does not identify a face. It is
  /// the only field that names exactly what the user picked, so a caller who
  /// cares about a condensed or a stretched face should store this one and
  /// hand it back as [CupertinoFontPicker.show]'s `initialFont` next time.
  ///
  /// It is deliberately *not* what [toTextStyle] puts in
  /// [TextStyle.fontFamily]; see that method.
  final String? postScriptName;

  /// Points, which is the same unit as a Flutter logical pixel on both
  /// platforms.
  ///
  /// Null when nothing named a size. That is the ordinary case on iOS:
  /// `UIFontPickerViewController` picks a family and a face and has no size
  /// control at all, so the native side can only echo back the size the
  /// request carried. `NSFontPanel` has a real size field, so on macOS this is
  /// always set.
  final double? size;

  /// Whether the face is bold, as the system classifies it.
  ///
  /// `NSFontTraitMask.boldFontMask` on macOS and
  /// `UIFontDescriptor.SymbolicTraits.traitBold` on iOS. Both are a
  /// classification of the face rather than a nine-step weight: measured on
  /// macOS 27, `HelveticaNeue-CondensedBlack` reports bold while
  /// `NSFontManager.weight(of:)` reports 11, and nothing in between survives
  /// the trip. [postScriptName] is what names the face exactly.
  final bool bold;

  /// Whether the face is italic or oblique.
  final bool italic;

  /// This selection as a [TextStyle].
  ///
  /// [TextStyle.fontFamily] is given [familyName], never [postScriptName], and
  /// the difference is not cosmetic. Flutter resolves a `fontFamily` that is
  /// not a bundled asset through the platform's font manager, which on Apple
  /// platforms matches on Core Text's family-name attribute. Measured with
  /// `CTFontDescriptorCreateMatchingFontDescriptor` on
  /// `kCTFontFamilyNameAttribute`: `Helvetica Neue` matches
  /// `HelveticaNeue`, while both `HelveticaNeue-CondensedBlack` and the full
  /// display name `Helvetica Neue Condensed Black` match nothing. A PostScript
  /// name in `fontFamily` would therefore render as the fallback font, which
  /// is a silent wrong answer rather than an error.
  ///
  /// So the face is the part that does not survive: a style built from
  /// "Helvetica Neue Condensed Black" asks for family `Helvetica Neue` at
  /// [FontWeight.bold], which Flutter resolves to `HelveticaNeue-Bold`.
  /// A caller who needs the exact face has to bundle it as an asset family and
  /// use [postScriptName] to decide which; there is no way to reach an
  /// arbitrary installed face through [TextStyle] alone.
  TextStyle toTextStyle() {
    return TextStyle(
      fontFamily: familyName,
      fontSize: size,
      // Null rather than w400 and FontStyle.normal, so a style merged onto an
      // existing one does not quietly undo the weight it was merged into.
      fontWeight: bold ? FontWeight.bold : null,
      fontStyle: italic ? FontStyle.italic : null,
    );
  }

  /// This selection as the native side reads it.
  NativeFontSelection toNative() {
    return NativeFontSelection(
      familyName: familyName,
      postScriptName: postScriptName,
      size: size,
      bold: bold,
      italic: italic,
    );
  }

  /// A selection from what the native side reported.
  static CupertinoFontSelection fromNative(NativeFontSelection font) {
    return CupertinoFontSelection(
      familyName: font.familyName,
      postScriptName: font.postScriptName,
      size: font.size,
      bold: font.bold ?? false,
      italic: font.italic ?? false,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is CupertinoFontSelection &&
        other.familyName == familyName &&
        other.postScriptName == postScriptName &&
        other.size == size &&
        other.bold == bold &&
        other.italic == italic;
  }

  @override
  int get hashCode => Object.hash(familyName, postScriptName, size, bold, italic);

  @override
  String toString() {
    return 'CupertinoFontSelection(${postScriptName ?? familyName}, '
        'size: $size, bold: $bold, italic: $italic)';
  }
}

/// A font picker that is open, and the one thing a caller can do to it.
///
/// Returned by [CupertinoFontPicker.show]. Hold it for as long as the picker
/// should stay up — nothing else does, and a caller that drops it has no way
/// to close what it opened.
class CupertinoFontPickerHandle {
  CupertinoFontPickerHandle._(this.id, this._onChanged, this._onClosed);

  /// The id this picker was opened under, and the suffix its event channel is
  /// bound to. Unique for the life of the process.
  final int id;

  final ValueChanged<CupertinoFontSelection> _onChanged;
  final VoidCallback? _onClosed;

  bool _open = true;

  /// Whether the picker is still up.
  ///
  /// False once the picker has reported that it closed — because the user
  /// dismissed it, because [dismiss] was called, or, on macOS only, because
  /// something else took the one shared `NSFontPanel` over. See
  /// [CupertinoFontPicker.show].
  bool get isOpen => _open;

  /// Closes the picker, if it is still up.
  ///
  /// Does not fire the `onClosed` callback by itself: the native side takes
  /// the picker down and then reports the close through the same path a user
  /// dismissal takes, so a caller sees one event either way.
  void dismiss() {
    if (!_open) {
      return;
    }
    CupertinoFontPicker._api.dismiss(id);
  }

  void _changed(NativeFontSelection font) {
    if (!_open) {
      return;
    }
    _onChanged(CupertinoFontSelection.fromNative(font));
  }

  void _closed() {
    if (!_open) {
      return;
    }
    _open = false;
    // Unbind the per-id channel. Ids are never reused, so leaving the handler
    // in place would leak one entry in the messenger's table per picker opened
    // for the life of the engine.
    FontPickerEvents.setUp(null, messageChannelSuffix: '$id');
    _onClosed?.call();
  }
}

/// The system's own font picker: `UIFontPickerViewController` on iOS,
/// `NSFontPanel` on macOS.
///
/// An addition to upstream's API — there is no `CupertinoFontPicker` in
/// `package:cupertino_ui` — and one of the four interfaces in this package
/// that is *presented* rather than embedded. It is not a widget, nothing goes
/// into the tree, and there is no Flutter-painted fallback: where the system
/// has no picker to open, [show] opens nothing and answers null. See
/// [isPresenterAvailable] for why, and ask it before offering the button if
/// the button should not be there at all.
///
/// ## `onChanged` fires once on iOS and repeatedly on macOS
///
/// This is the one thing to get right before writing a caller, because the two
/// platforms are not two spellings of the same interface:
///
/// * On iOS, `UIFontPickerViewController` is **modal**. The user browses,
///   taps a face, and the controller reports that one selection and closes.
///   `onChanged` fires **exactly once**, immediately before `onClosed`, and
///   never at all if the user cancels.
/// * On macOS, `NSFontPanel` is **modeless** — a floating panel that stays up
///   beside the app's window and sends `changeFont(_:)` every time the user
///   moves through the family list, the typeface list or the size field.
///   `onChanged` fires **many times**, once per change, and keeps firing until
///   the panel closes.
///
/// So a caller must treat `onChanged` as a live preview and not as a
/// commitment: set the value it carries, and treat `onClosed` — not the first
/// `onChanged` — as the user being finished. Code written the other way round
/// either commits a font the Mac user was only passing through, or waits on
/// iOS for a second event that never comes.
///
/// ## macOS shares one panel with the whole application
///
/// `NSFontPanel.shared` is a single object per process, like `NSColorPanel`.
/// Two concurrent [show] calls cannot both own it, so the second one wins: it
/// takes the panel over, and the first handle is told `onClosed` and reports
/// [CupertinoFontPickerHandle.isOpen] as false from then on. That is the same
/// thing that happens if another part of the application — including AppKit's
/// own Format menu — puts the panel up, except that this package cannot see
/// that case and so cannot report it. A caller that keeps a handle should
/// check `isOpen` rather than assume.
abstract final class CupertinoFontPicker {
  static final FontPickerApi _api = FontPickerApi();

  /// Whether [show] would open anything here.
  ///
  /// False under `flutter test`, on a platform with no native backend linked
  /// in, and inside a [CupertinoNativeRendering] scope pinned to
  /// [CupertinoNativeRenderingMode.never]. Ask this before offering a "choose
  /// a font" control, because the alternative is a button that does nothing.
  static bool isAvailable(BuildContext? context) => isPresenterAvailable(context);

  /// Opens the picker and returns a handle to it, or null if there is no
  /// system picker to open.
  ///
  /// Null is the no-fallback signal: nothing was presented, no callback will
  /// ever fire, and the caller should not have offered the control. It is not
  /// "the user cancelled" — a cancelled picker returns a handle and then calls
  /// [onClosed] without ever calling [onChanged].
  ///
  /// [initialFont] is the font to open on. Its [CupertinoFontSelection.size]
  /// seeds the panel's size field on macOS, and on iOS it is the size the
  /// reported selection carries back, since the iOS picker has no size control
  /// of its own. Null opens on whatever the system offers, which on macOS is
  /// whatever the shared panel was last left showing.
  ///
  /// [onChanged] fires once on iOS and repeatedly on macOS — see the class
  /// documentation, which is where the consequences are spelled out.
  /// [onClosed] fires exactly once, if at all, and nothing fires after it.
  ///
  /// [context] gives the picker its anchor, which iPad needs to point a
  /// popover at, and its brightness, which comes from an enclosing
  /// [CupertinoTheme] that was given an explicit one. `NSFontPanel` is a
  /// free-floating window and ignores the anchor.
  static CupertinoFontPickerHandle? show(
    BuildContext context, {
    CupertinoFontSelection? initialFont,
    required ValueChanged<CupertinoFontSelection> onChanged,
    VoidCallback? onClosed,
  }) {
    if (!isPresenterAvailable(context)) {
      return null;
    }
    final int id = nextPresenterId();
    final CupertinoFontPickerHandle handle = CupertinoFontPickerHandle._(id, onChanged, onClosed);
    // Bound before the request goes down, not after: `present` is a void host
    // method that returns as soon as the picker is up, and on macOS the panel
    // can send its first change before that reply has made it back to Dart.
    FontPickerEvents.setUp(_FontPickerEventSink(handle), messageChannelSuffix: '$id');
    final Brightness? brightness = CupertinoTheme.maybeBrightnessOf(context);
    _api.present(
      NativeFontPickerRequest(
        id: id,
        initialFont: initialFont?.toNative(),
        anchor: presenterAnchorOf(context),
        brightness: brightness == null ? null : NativeCodec.brightness(brightness),
      ),
    );
    return handle;
  }
}

/// Routes one picker's events to its handle.
///
/// A separate object rather than the handle itself, so that `onChanged` and
/// `onClosed` — which are the native side's vocabulary, not the caller's — stay
/// off [CupertinoFontPickerHandle]'s public surface.
class _FontPickerEventSink implements FontPickerEvents {
  _FontPickerEventSink(this._handle);

  final CupertinoFontPickerHandle _handle;

  @override
  void onChanged(NativeFontSelection font) => _handle._changed(font);

  @override
  void onClosed() => _handle._closed();
}
