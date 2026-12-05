// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport '../cupertino_search_bar.dart';
/// @docImport 'native_text_field.dart';
library;

import 'package:flutter/widgets.dart';

import '../cupertino_search_bar.dart';
import '../ffi/native_bindings.dart';
import '../generated/cupertino_native.g.dart';
import '../native_backend.dart';
import '../native_codec.dart';
import '../native_control.dart';
import '../native_measured_view.dart';
import '../native_view.dart';

/// The system `UISearchBar.isEnabled` first appeared on.
///
/// `UISearchBar.h`: `API_AVAILABLE(ios(16.4), tvos(16.4))`. The class itself is
/// iOS 2.0, so this is the one member of the schema that is newer than this
/// plugin's iOS 15 floor.
const CupertinoOSVersion _kIsEnabledMinimum = CupertinoOSVersion(16, 4);

/// Renders a [CupertinoSearchBar] as a real `UISearchBar`.
///
/// Not a public widget: [CupertinoSearchBar] builds it when the running system
/// can supply the bar, and composes one out of this package's own widgets
/// otherwise.
///
/// The division of labour is [NativeCupertinoTextField]'s, because the field
/// inside a `UISearchBar` is a `UISearchTextField` and the editing problem is
/// the same one: UIKit owns the caret, the keyboard, the selection toolbar,
/// dictation and the clear button, and Dart owns the value. Every edit is
/// reported up through `SearchBarEvents.onChanged`, written into
/// [controller], and pushed back down on the next build — guarded on the
/// native side, so the echo of the user's own keystroke never moves the caret.
///
/// Selection is the one piece of that contract this bar does not carry:
/// `SearchBarProperties` has no selection range, so Dart cannot place the
/// caret in a search bar the way it can in a text field. `UISearchBar` exposes
/// its `searchTextField` only from iOS 13 and this package does not reach
/// through it, so the caret is UIKit's alone here. A search query is a single
/// short line and nothing in this package wants to select inside one; if that
/// changes, the two fields belong in the schema rather than being worked
/// around.
class NativeCupertinoSearchBar extends StatefulWidget {
  /// Creates the native backing for a [CupertinoSearchBar].
  const NativeCupertinoSearchBar({
    super.key,
    required this.controller,
    required this.sizedBy,
    required this.placeholder,
    required this.prompt,
    required this.style,
    required this.showsCancelButton,
    required this.showsScopeBar,
    required this.scopeTitles,
    required this.selectedScopeIndex,
    required this.translucent,
    required this.tintColor,
    required this.barTintColor,
    required this.enabled,
    required this.onChanged,
    required this.onSubmitted,
    required this.onCancel,
    required this.onScopeChanged,
    required this.onFocusChange,
  });

  /// The controller that holds the query. Never null on this path:
  /// [CupertinoSearchBar] always has an effective controller.
  final TextEditingController controller;

  /// The composed bar, laid out and never painted, whose box this platform
  /// view fills.
  final Widget sizedBy;

  /// The grey text in the empty field. `UISearchBar.placeholder`.
  final String? placeholder;

  /// The line above the field. `UISearchBar.prompt`.
  final String? prompt;

  /// How the bar draws its background. `UISearchBar.searchBarStyle`.
  final CupertinoSearchBarStyle style;

  /// Whether a cancel button sits beside the field.
  /// `UISearchBar.showsCancelButton`.
  final bool showsCancelButton;

  /// Whether the scope bar is drawn. `UISearchBar.showsScopeBar`, which UIKit
  /// ignores for fewer than two [scopeTitles].
  final bool showsScopeBar;

  /// The scope buttons' titles, or null for none.
  /// `UISearchBar.scopeButtonTitles`.
  final List<String>? scopeTitles;

  /// Which scope is chosen. `UISearchBar.selectedScopeButtonIndex`.
  final int selectedScopeIndex;

  /// Whether the bar's background is translucent. `UISearchBar.isTranslucent`.
  final bool translucent;

  /// The tint of the bar's interactive parts. `UISearchBar.tintColor`.
  final Color? tintColor;

  /// The bar's background colour. `UISearchBar.barTintColor`.
  final Color? barTintColor;

  /// Whether the bar can be used. `UISearchBar.isEnabled`, iOS 16.4 — see
  /// [fallbackReason].
  final bool enabled;

  /// Called with the text after each edit. `searchBar(_:textDidChange:)`.
  final ValueChanged<String>? onChanged;

  /// Called when the keyboard's search key is pressed.
  /// `searchBarSearchButtonClicked(_:)`.
  final ValueChanged<String>? onSubmitted;

  /// Called when the cancel button is pressed.
  /// `searchBarCancelButtonClicked(_:)`.
  final VoidCallback? onCancel;

  /// Called with the scope the user chose.
  /// `searchBar(_:selectedScopeButtonIndexDidChange:)`.
  final ValueChanged<int>? onScopeChanged;

  /// Called when the bar starts or stops editing.
  /// `searchBarTextDidBeginEditing(_:)` and `searchBarTextDidEndEditing(_:)`.
  final ValueChanged<bool>? onFocusChange;

  /// Why this configuration cannot be rendered by a system bar, or null if it
  /// can.
  ///
  /// Thirteen of the fourteen properties land on a `UISearchBar` at this
  /// plugin's iOS 15 floor. The fourteenth is `isEnabled`, which is iOS 16.4:
  /// on an older system there is no property to set, and a bar asked to be
  /// disabled would reach UIKit and stay usable. So those instances keep the
  /// composed bar, where `enabled: false` does disable the field, the cancel
  /// button and the scope bar.
  ///
  /// An enabled bar is unaffected — `isEnabled` defaults to true, so there is
  /// nothing to express — which is why this depends on the value and not only
  /// on the system version.
  ///
  /// A null version reading is the FFI bridge not answering, and that counts
  /// as too old here: the composed bar works everywhere, where a `UISearchBar`
  /// whose `isEnabled` silently did nothing would not.
  static String? fallbackReason({required bool enabled}) {
    final CupertinoOSVersion? running = NativeBindings.osVersion;
    return CupertinoNativeBackend.describeFallback(<String, bool>{
      'enabled: false needs UISearchBar.isEnabled, which is iOS 16.4':
          !enabled && (running == null || running < _kIsEnabledMinimum),
    });
  }

  @override
  State<NativeCupertinoSearchBar> createState() => _NativeCupertinoSearchBarState();
}

class _NativeCupertinoSearchBarState extends State<NativeCupertinoSearchBar>
    implements SearchBarEvents {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(NativeCupertinoSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    super.dispose();
  }

  /// The height `UISearchBar` asked for at this bar's width, once it has been
  /// laid out at all.
  ///
  /// Null until the first layout pass, and that is not a flash: the box is the
  /// composed bar's until then, and the composed bar is what a machine without
  /// the native backend would have shown. See [onMeasured].
  double? _nativeHeight;

  NativePropertyPush<SearchBarProperties> _bind(String suffix) {
    SearchBarEvents.setUp(this, messageChannelSuffix: suffix);
    return SearchBarApi(messageChannelSuffix: suffix).setProperties;
  }

  void _unbind(String suffix) {
    SearchBarEvents.setUp(null, messageChannelSuffix: suffix);
  }

  void _handleControllerChanged() {
    // A rebuild pushes the new text down. The native side ignores a value the
    // bar already holds, so the echo of its own edit costs nothing and moves
    // no caret.
    setState(() {});
  }

  @override
  void onChanged(String text) {
    // Only a user edit reaches here: assigning `UISearchBar.text` does not
    // call the delegate. So a report that matches the controller is the echo
    // of a change that came from Dart, and the parent has already heard about
    // that one.
    if (widget.controller.text == text) {
      return;
    }
    widget.controller.text = text;
    widget.onChanged?.call(text);
  }

  @override
  void onSubmitted(String text) {
    // The controller is the source of truth and has already been given every
    // edit, including the one that was in flight when the search key landed.
    widget.onSubmitted?.call(widget.controller.text);
  }

  @override
  void onCancel() {
    // The native side has already cleared the field, resigned first responder
    // and reported the empty string through onChanged, in that order, so by
    // now the controller is empty and the parent has heard about it. This is
    // only the notification that it was the cancel button that did it.
    widget.onCancel?.call();
  }

  @override
  void onScopeChanged(int index) {
    // The index addresses the list this widget sent. A stale one can still
    // arrive if the titles changed while the bar was on screen, so it is
    // range-checked rather than trusted.
    final List<String>? titles = widget.scopeTitles;
    if (titles == null || index < 0 || index >= titles.length) {
      return;
    }
    widget.onScopeChanged?.call(index);
  }

  @override
  void onFocusChange(bool focused) {
    widget.onFocusChange?.call(focused);
  }

  @override
  void onMeasured(double height) {
    if (!mounted || _nativeHeight == height) {
      return;
    }
    setState(() => _nativeHeight = height);
  }

  @override
  Widget build(BuildContext context) {
    final SearchBarProperties properties = SearchBarProperties(
      theme: NativeCodec.theme(context),
      textDirection: NativeCodec.textDirection(Directionality.of(context)),
      text: widget.controller.text,
      placeholder: widget.placeholder,
      prompt: widget.prompt,
      style: switch (widget.style) {
        CupertinoSearchBarStyle.standard => NativeSearchBarStyle.standard,
        CupertinoSearchBarStyle.prominent => NativeSearchBarStyle.prominent,
        CupertinoSearchBarStyle.minimal => NativeSearchBarStyle.minimal,
      },
      showsCancelButton: widget.showsCancelButton,
      showsScopeBar: widget.showsScopeBar,
      scopeTitles: widget.scopeTitles,
      selectedScopeIndex: widget.selectedScopeIndex,
      translucent: widget.translucent,
      tintColor: NativeCodec.encodeColor(widget.tintColor, context),
      barTintColor: NativeCodec.encodeColor(widget.barTintColor, context),
      enabled: widget.enabled,
    );

    // No Semantics wrapper. A `UISearchBar` is several controls in a trench
    // coat — a field, a button and a segmented control — and it publishes an
    // accessibility element for each of them; declaring the platform view a
    // text field, the way a single native text field is declared one, would
    // flatten three elements into one wrong one.
    final Widget bar = NativeMeasuredView(
      sizedBy: widget.sizedBy,
      child: NativeControlView<SearchBarProperties>(
        control: CupertinoNativeControl.searchBar,
        properties: properties,
        bind: _bind,
        unbind: _unbind,
      ),
    );

    // A floor, not a height. The composed bar is still what fixes the box, so
    // a bar the system is happy to draw in the space upstream's widgets take
    // occupies exactly that space and nothing moves. This only stops the box
    // being *shorter* than UIKit needs, which is the one case `UISearchBar`
    // does not survive: see SearchBarEvents.onMeasured.
    if (_nativeHeight case final double height) {
      return ConstrainedBox(constraints: BoxConstraints(minHeight: height), child: bar);
    }
    return bar;
  }
}
