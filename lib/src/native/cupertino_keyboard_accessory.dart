// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'cupertino_toolbar.dart';

/// What a focused text field can ask of the accessory bar above it.
///
/// Handed to the field by [CupertinoKeyboardAccessory.maybeOf]. A field reads
/// [items] to send them down the wire, [claim]s the bar while it is drawing it
/// natively, and routes a tap back through [pressed].
///
/// The field holds this rather than the widget so that nothing downstream has
/// to know how the bar is drawn — which of the two ways it is drawn is the one
/// thing [CupertinoKeyboardAccessory] decides for itself.
abstract class CupertinoKeyboardAccessoryHandle {
  /// The slots the bar is made of, in order, spacers included.
  List<CupertinoToolbarItem> get items;

  /// The colour of the items. `UIToolbar.tintColor`.
  Color? get itemColor;

  /// Says that [token] is drawing the bar itself, so this widget must not.
  ///
  /// A native field whose `inputAccessoryView` is a real `UIToolbar` calls
  /// this while it has focus. Two claims from the same token count once.
  void claim(Object token);

  /// Takes back a [claim]. Releasing a token that never claimed does nothing.
  void release(Object token);

  /// Runs the callback of the item at [index] in [items].
  ///
  /// The index counts spacers, exactly as `UIToolbar.items` does, and is range
  /// checked rather than trusted: a tap can arrive from a bar built out of
  /// items that have since changed.
  void pressed(int index);
}

/// A bar of actions above the keyboard, for the text fields inside [child].
///
/// On iOS this is a real `UIToolbar` set as the focused `UITextField`'s
/// `inputAccessoryView`, which is what the Done, Next and Previous bar above an
/// iOS keyboard has always been. That matters more than it sounds: an
/// `inputAccessoryView` belongs to the *responder*, so UIKit moves it with the
/// keyboard, in the keyboard's own animation curve, and draws it on the
/// keyboard's own material. A bar a Flutter app positions above
/// `MediaQuery.viewInsets` cannot do any of that — it arrives a frame late on
/// every keyboard animation, which is why every Flutter form's "Done" bar
/// slides.
///
/// Where there is no `UITextField` to hang it on, the bar is composed by this
/// package instead: a [CupertinoToolbar] pinned above the keyboard in the
/// nearest [Overlay]. That covers macOS, every non-Apple platform, `flutter
/// test`, and — the case that matters most on iOS — a field that kept
/// upstream's painted implementation for one of the reasons in
/// `NativeCupertinoTextField.fallbackReason`. `inputFormatters` is on that
/// list, and a form field with an input formatter is an extremely ordinary
/// thing, so a native-only accessory would have been missing exactly where it
/// is most wanted.
///
/// So the bar is always there, and which of the two draws it is not something a
/// caller has to think about. The composed one is the same widget
/// [CupertinoToolbar] falls back to, so the items, the spacers, the disabled
/// states and the presses behave the same either way.
///
/// There is no `CupertinoKeyboardAccessory` in `package:cupertino_ui`, and no
/// way to reach `inputAccessoryView` from Flutter at all, so this API is this
/// package's own and is named for the Flutter caller rather than for UIKit.
///
/// ## There is no background colour, on purpose
///
/// [CupertinoToolbar] takes a `backgroundColor` and a `translucent` flag; this
/// does not, and the difference is not an omission. A bar above the keyboard
/// takes the *keyboard's* appearance, and UIKit hands it over for free:
/// measured, a field with `keyboardAppearance: Brightness.dark` on a light
/// system gets its accessory hosted in a `UITextEffectsWindow` whose trait
/// style is dark, and the bar resolves dark with nothing overridden. Pushing a
/// colour or a brightness of this package's own onto it is the one thing that
/// would break a dark keyboard's bar, so nothing is pushed.
///
/// ## macOS
///
/// A Mac has no keyboard for a bar to sit above, so nothing is drawn there and
/// the properties are not sent. That is not work left undone: a Mac form puts
/// the same affordances in the window — a toolbar, or a row of buttons — and
/// an accessory bar floating over the document would be a thing no Mac app
/// does. Wrapping a Mac screen in this widget is harmless and draws nothing.
///
/// {@tool snippet}
/// ```dart
/// CupertinoKeyboardAccessory(
///   items: <CupertinoToolbarItem>[
///     const CupertinoToolbarItem.flexibleSpace(),
///     CupertinoToolbarItem(
///       label: 'Done',
///       style: CupertinoToolbarItemStyle.done,
///       onPressed: () => FocusManager.instance.primaryFocus?.unfocus(),
///     ),
///   ],
///   child: CupertinoTextField(controller: controller),
/// )
/// ```
/// {@end-tool}
class CupertinoKeyboardAccessory extends StatefulWidget {
  /// Creates a bar of [items] above the keyboard for the fields in [child].
  const CupertinoKeyboardAccessory({
    super.key,
    required this.items,
    this.itemColor,
    required this.child,
  }) : assert(
         items.length > 0,
         'An accessory bar needs at least one item. An empty UIToolbar above '
         'the keyboard is a visible empty bar, not the absence of one — pass '
         'no CupertinoKeyboardAccessory at all for that.',
       );

  /// The slots, in order, spacers included.
  ///
  /// The same items a [CupertinoToolbar] takes, because the bar above the
  /// keyboard is a `UIToolbar` and so is the bar along the bottom of a screen.
  final List<CupertinoToolbarItem> items;

  /// The colour of the items' labels and icons.
  ///
  /// `UIToolbar.tintColor`. Null leaves the system default, which is the app's
  /// own accent colour.
  final Color? itemColor;

  /// The subtree whose text fields this bar belongs to.
  final Widget child;

  // Known limit, measured and left alone rather than worked around: the native
  // bar's height is whatever `sizeToFit` gives for the current items, which
  // UIKit honours exactly. If the user changes their text size while editing
  // and no property push follows, the bar keeps the height it had. Fixing it
  // means a trait observer on the platform view for a case nobody has seen,
  // and `UIToolbar`'s own metric moved in iOS 26 (see #78), so the honest
  // thing is to record it here and wait for a report.

  /// The handle for the nearest enclosing bar, or null when there is none.
  ///
  /// A text field calls this to find out whether it has been given an accessory
  /// bar to carry. It establishes a dependency, so a field rebuilds when the
  /// items change.
  static CupertinoKeyboardAccessoryHandle? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_AccessoryScope>()?.handle;
  }

  @override
  State<CupertinoKeyboardAccessory> createState() => _CupertinoKeyboardAccessoryState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IntProperty('items', items.length));
    properties.add(ColorProperty('itemColor', itemColor, defaultValue: null));
  }
}

class _CupertinoKeyboardAccessoryState extends State<CupertinoKeyboardAccessory>
    with WidgetsBindingObserver
    implements CupertinoKeyboardAccessoryHandle {
  /// The fields drawing the bar themselves, by identity.
  ///
  /// A set rather than a count so a field that claims twice — a rebuild while
  /// focused, say — releases once and is gone, and so a field that forgets to
  /// release cannot leave the composed bar suppressed for every other field
  /// forever.
  final Set<Object> _claimants = <Object>{};

  /// Whether anything is carrying the bar, as something the overlay child can
  /// listen to.
  ///
  /// A `setState` here would not do: the composed bar lives in an
  /// [OverlayPortal]'s overlay child, which is its own element subtree and is
  /// not rebuilt just because this state rebuilt. Measured -- the claim tests
  /// in `test/native/keyboard_accessory_test.dart` failed exactly that way
  /// before this notifier existed.
  final ValueNotifier<bool> _suppressed = ValueNotifier<bool>(false);

  /// How much of the bottom of the window the keyboard is covering, in logical
  /// pixels, as something the overlay child can listen to.
  ///
  /// Read from the *view* and not from an inherited `MediaQuery`, and watched
  /// here rather than in the overlay child, for two separate reasons that both
  /// had to be measured:
  ///
  ///  * a [CupertinoPageScaffold] above this widget consumes the bottom view
  ///    inset and removes it from its child's `MediaQuery`, so a read anywhere
  ///    below one is zero whether or not a keyboard is up — which is what made
  ///    #75's first probe report nothing at all;
  ///  * an [OverlayPortal]'s overlay child inherits from the portal's own
  ///    place in the tree and was measured not to rebuild when that
  ///    `MediaQuery` changed, so reading the inset there left the bar on
  ///    screen after the keyboard had gone. The test 'it goes away again when
  ///    the keyboard does' is that measurement.
  ///
  /// So the window is asked directly, and [didChangeMetrics] is what makes it
  /// live.
  final ValueNotifier<double> _keyboard = ValueNotifier<double>(0.0);

  /// Shown for this widget's whole life. Whether anything is *drawn* is
  /// decided inside [_buildComposed] rather than by toggling this: a
  /// controller must not be shown or hidden from `build`, and the two
  /// questions it would be toggled on -- is a native field carrying the bar,
  /// is a keyboard up -- are both answered in the overlay child's own build,
  /// one of them from a MediaQuery that is only correct there.
  final OverlayPortalController _portal = OverlayPortalController(
    debugLabel: 'CupertinoKeyboardAccessory',
  );

  @override
  List<CupertinoToolbarItem> get items => widget.items;

  @override
  Color? get itemColor => widget.itemColor;

  @override
  void claim(Object token) {
    if (_claimants.add(token)) {
      _suppressed.value = true;
    }
  }

  @override
  void release(Object token) {
    if (_claimants.remove(token)) {
      _suppressed.value = _claimants.isNotEmpty;
    }
  }

  @override
  void pressed(int index) {
    if (index < 0 || index >= widget.items.length) {
      return;
    }
    final CupertinoToolbarItem item = widget.items[index];
    if (item.kind != CupertinoToolbarItemKind.button) {
      return;
    }
    item.onPressed?.call();
  }

  @override
  void initState() {
    super.initState();
    _portal.show();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _readKeyboard();
  }

  @override
  void didChangeMetrics() {
    _readKeyboard();
  }

  void _readKeyboard() {
    if (!mounted) {
      return;
    }
    _keyboard.value = MediaQueryData.fromView(View.of(context)).viewInsets.bottom;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _suppressed.dispose();
    _keyboard.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _AccessoryScope(
      handle: this,
      // Snapshots, not reads through the handle. The handle is this State and
      // does not change across rebuilds, so a scope that asked it for the
      // items would be comparing the new list against itself in
      // `updateShouldNotify` and would never notify anything. Measured: the
      // 'a different label is a change' test failed exactly that way.
      items: widget.items,
      itemColor: widget.itemColor,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: _buildComposed,
        child: widget.child,
      ),
    );
  }

  /// The composed bar, or nothing.
  ///
  /// Nothing while a native field is carrying the bar itself — UIKit is
  /// already drawing it as that field's `inputAccessoryView`, and a second one
  /// here would be two bars. Nothing while no keyboard is up, which is also
  /// every frame on macOS and on every platform that has no keyboard at all.
  ///
  /// The inset is read here and not in [build]: this widget can sit inside a
  /// [CupertinoPageScaffold], which consumes the bottom view inset and removes
  /// it from its child's `MediaQuery`, so a read at that point in the tree is
  /// zero whether or not a keyboard is up. The [Overlay] is an ancestor of the
  /// scaffold, so the `MediaQuery` here still has it. That cost a probe run to
  /// find; see #75.
  Widget _buildComposed(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _suppressed,
      builder: (BuildContext context, bool suppressed, Widget? _) {
        if (suppressed) {
          return const SizedBox.shrink();
        }
        return ValueListenableBuilder<double>(
          valueListenable: _keyboard,
          builder: (BuildContext context, double inset, Widget? _) {
            if (inset <= 0.0) {
              return const SizedBox.shrink();
            }
            return Positioned(
              left: 0.0,
              right: 0.0,
              bottom: inset,
              child: CupertinoToolbar(items: widget.items, itemColor: widget.itemColor),
            );
          },
        );
      },
    );
  }
}

/// Carries the handle down to the fields.
class _AccessoryScope extends InheritedWidget {
  const _AccessoryScope({
    required this.handle,
    required this.items,
    required this.itemColor,
    required super.child,
  });

  final CupertinoKeyboardAccessoryHandle handle;

  /// What the bar was made of when this scope was built.
  ///
  /// Held here rather than read back off [handle], which is the State and the
  /// same object before and after a rebuild.
  final List<CupertinoToolbarItem> items;
  final Color? itemColor;

  @override
  bool updateShouldNotify(_AccessoryScope oldWidget) {
    if (itemColor != oldWidget.itemColor) {
      return true;
    }
    // Identity first, then element by element: a caller who writes the items
    // inline in `build` hands over a new list of equal items on every frame,
    // and that is not a change any field should push down the wire.
    if (identical(items, oldWidget.items)) {
      return false;
    }
    if (items.length != oldWidget.items.length) {
      return true;
    }
    for (int i = 0; i < items.length; i += 1) {
      if (!_sameSlot(items[i], oldWidget.items[i])) {
        return true;
      }
    }
    return false;
  }

  /// Whether two slots would reach UIKit as the same `UIBarButtonItem`.
  ///
  /// [CupertinoToolbarItem] does not override `==`, and comparing `onPressed`
  /// would make every closure written inline a change. What crosses the wire is
  /// the kind, the label, the icon, the style, the width, and whether the
  /// callback is null — so that is what is compared. A caller who swaps one
  /// callback for another without changing the item's appearance keeps the bar
  /// UIKit already built, and the tap still reaches the new callback, because
  /// [CupertinoKeyboardAccessoryHandle.pressed] reads `widget.items` at the
  /// moment of the press.
  static bool _sameSlot(CupertinoToolbarItem a, CupertinoToolbarItem b) {
    return a.kind == b.kind &&
        a.label == b.label &&
        a.icon == b.icon &&
        a.style == b.style &&
        a.width == b.width &&
        (a.onPressed == null) == (b.onPressed == null);
  }
}
