// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'backends/native_material.dart';
/// @docImport '../text_field.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../button.dart';
import '../colors.dart';
import '../localizations.dart';
import '../search_field.dart';
import '../sliding_segmented_control.dart';
import 'backends/native_search_bar.dart';
import 'native_backend.dart';
import 'native_control.dart';

/// The gap this package leaves around and between the parts of a composed
/// search bar.
///
/// UIKit publishes no metric for any of them: a `UISearchBar` lays its field,
/// its cancel button, its prompt and its scope bar out itself and exposes only
/// nudges (`searchFieldBackgroundPositionAdjustment` and the rest). So this is
/// an approximation of the chrome a `UISearchBar` draws, and it is one
/// constant rather than four because UIKit draws those four gaps alike —
/// guessing each of them separately would be guessing four times instead of
/// once.
///
/// It only decides the *box*. On the native path UIKit lays the real bar out
/// inside that box with its own metrics, whatever they are; this is what fixes
/// the box so that both paths occupy the same space. See
/// [NativeCupertinoSearchBar].
const double _kBarInset = 8.0;

/// The size the prompt line is drawn at.
///
/// `UIFont.smallSystemFontSize`, which is 12 points on iOS. The prompt is the
/// one piece of a search bar that is plain text rather than a control, so this
/// is the only type metric the composed bar needs.
const double _kPromptFontSize = 12.0;

/// How a [CupertinoSearchBar] draws its background. `UISearchBarStyle`.
enum CupertinoSearchBarStyle {
  /// `UISearchBarStyle.default`, spelled out because Dart reserves the word.
  ///
  /// UIKit's own header says this is currently [prominent]; it is a separate
  /// case because "whatever the system does here" is not the same promise as
  /// "prominent", and a future iOS is free to move it.
  standard,

  /// The bar draws its own background behind the field.
  /// `UISearchBarStyle.prominent`, which Mail, Messages and Contacts use.
  prominent,

  /// No bar background at all, only the field.
  /// `UISearchBarStyle.minimal`, which Calendar, Notes and Music use.
  minimal,
}

/// An iOS search bar: a search field with the bar's chrome around it.
///
/// On iOS this is a real `UISearchBar`, so the field's editing, the cancel
/// button's appearance and disappearance, the prompt line, the scope bar and
/// the whole control's accessibility are UIKit's.
///
/// There is no `CupertinoSearchBar` in `package:cupertino_ui` — iOS has the
/// control and upstream has no widget for it — so this widget's API is this
/// package's own.
///
/// ## This is the bar, not the field
///
/// [CupertinoSearchTextField] is the other one, and it is the one most apps
/// want: it renders a `UISearchTextField`, which is the rounded field with the
/// magnifier and the clear button and *nothing else*. A `UISearchBar` is the
/// whole bar built around that field — the field itself, plus an optional
/// cancel button beside it, an optional [prompt] line above it and an optional
/// scope bar below it. Reach for this widget when you want those; reach for
/// [CupertinoSearchTextField] when you want a search field to put wherever you
/// like.
///
/// ```dart
/// CupertinoSearchBar(
///   controller: _query,
///   placeholder: 'Search Mail',
///   showsCancelButton: true,
///   showsScopeBar: true,
///   scopeTitles: const <String>['All', 'Unread', 'Flagged'],
///   selectedScopeIndex: _scope,
///   onScopeChanged: (int index) => setState(() => _scope = index),
/// )
/// ```
///
/// Every default here is `UISearchBar`'s own, from `UISearchBar.h`: no
/// placeholder and no prompt, [CupertinoSearchBarStyle.standard], no cancel
/// button, no scope bar, scope 0 selected, translucent, no bar tint and
/// enabled.
///
/// ## iOS only
///
/// AppKit has no equivalent of the bar. A Mac searches from an `NSSearchField`
/// in the window's toolbar, which is [CupertinoSearchTextField] plus
/// `NSToolbar` and not one embeddable view, so there is nothing for a macOS
/// half of this control to wrap. See [CupertinoNativeControl.searchBar].
///
/// ## The text belongs to Dart
///
/// Like [CupertinoTextField], this widget is driven by a
/// [TextEditingController]: the system bar reports every edit, the edit is
/// written into the controller, and the controller's value is pushed back down
/// on the next build. A parent that rejects an edit — by writing a different
/// value into the controller — holds the field where it wants it.
///
/// ## Where there is no system bar
///
/// Off iOS, and wherever [CupertinoNativeBackend] is turned off, the bar is
/// *composed* rather than imitated: a real [CupertinoSearchTextField] for the
/// field, a real [CupertinoButton] for the cancel button and a real
/// [CupertinoSlidingSegmentedControl] for the scope bar, laid out at the
/// metrics above. Nothing here is a repainting of a system control — each
/// piece is the widget this package already has for that piece.
///
/// Three properties reach `UISearchBar` and are inert in that composed bar,
/// which is stated here rather than left to be discovered:
///
///  * [style], because [CupertinoSearchBarStyle.prominent] is a system
///    material behind the field and this package does not imitate those; where
///    one is wanted deliberately, [CupertinoNativeMaterial] is the real thing.
///    The composed bar always draws [CupertinoSearchTextField]'s own box.
///  * [translucent], for the same reason: there is no bar background in the
///    composed bar for it to be translucent against.
///  * [enabled] below iOS 16.4 — see [NativeCupertinoSearchBar.fallbackReason],
///    which sends those instances to the composed bar instead, where
///    [enabled] does work.
///
/// ## The composed bar is also what sizes the real one
///
/// That same composed subtree is handed to [NativeMeasuredView] as `sizedBy`,
/// so it fixes the box on iOS too and the real `UISearchBar` fills it. The
/// bar is therefore only ever as right as the composition is, and the
/// composition was measured against the control rather than assumed.
///
/// Both were put on a screen and read at four text sizes, the Flutter box
/// being the laid-out `RenderBox` and the UIKit one a `UISearchBar` in a
/// window at the screen's width. Plain bar, then the bar with a cancel button
/// and a two-title scope bar:
///
/// | runtime, device        | text size | `UISearchBar`   | this widget     |
/// | ---------------------- | --------- | --------------- | --------------- |
/// | 18.5, iPhone 16 Pro    | L         | 56.0 / 103.0    | 56.0 / 103.0    |
/// | 18.5, iPhone 16 Pro    | AX XXXL   | 121.33 / 168.33 | 121.33 / 168.33 |
/// | 26.0, iPhone 17 Pro    | S         | 60.0 / 107.0    | 60.0 / 107.0    |
/// | 26.0, iPhone 17 Pro    | L         | 64.0 / 111.0    | 64.0 / 111.0    |
/// | 26.0, iPhone 17 Pro    | XXXL      | 78.0 / 125.0    | 78.0 / 125.0    |
/// | 26.0, iPhone 17 Pro    | AX XXXL   | 144.0 / 191.0   | 144.0 / 191.0   |
/// | 27.0, iPhone 17e       | L         | 64.0 / 111.0    | 64.0 / 111.0    |
/// | 27.0, iPhone 17e       | AX XXXL   | 144.0 / 191.0   | 144.0 / 191.0   |
/// | 27.0, iPad Pro 11" M5  | L         | 64.0 / 111.0    | 64.0 / 111.0    |
/// | 27.0, iPad Pro 11" M5  | AX XXXL   | 144.0 / 191.0   | 144.0 / 191.0   |
///
/// Exactly, the thirds included, across the 56 → 64 step the bar took at iOS
/// 26 and across both idioms (#83). The composition tracks Dynamic Type
/// because every piece of it does: the field is a [CupertinoSearchTextField]
/// reading [MediaQuery.textScalerOf], and the insets around it are the fixed
/// part the system also keeps fixed.
///
/// Two things about `UISearchBar` are worth recording here, because they are
/// easy to measure wrongly:
///
///  * A **detached** bar does see the user's text size. It is only blind to a
///    `traitOverrides.preferredContentSizeCategory` set on some *other* view,
///    which cannot reach a bar that is in no hierarchy — the two are not the
///    same thing, and a bar in no window still inherits the process's own
///    trait collection, which is what a user changing their text size moves.
///  * The height the bar takes as `navigationItem.searchController`'s bar is
///    a different number again — 44 on iPad, and 54 rather than 60 on iOS
///    27 — because the navigation bar lays it out itself. That configuration
///    is not this one: here the bar is given a box and fills it.
///
/// See also:
///
///  * [CupertinoSearchTextField], the field on its own.
///  * [CupertinoNativeControl.searchBar], which records what this embeds.
///  * <https://developer.apple.com/design/human-interface-guidelines/search-fields/>
class CupertinoSearchBar extends StatefulWidget {
  /// Creates an iOS search bar.
  const CupertinoSearchBar({
    super.key,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.onCancel,
    this.onFocusChange,
    this.placeholder,
    this.prompt,
    this.style = CupertinoSearchBarStyle.standard,
    this.showsCancelButton = false,
    this.showsScopeBar = false,
    this.scopeTitles = const <String>[],
    this.selectedScopeIndex = 0,
    this.onScopeChanged,
    this.translucent = true,
    this.tintColor,
    this.barTintColor,
    this.enabled = true,
  });

  /// Controls the text in the field. `UISearchBar.text`.
  ///
  /// Defaults to a controller this widget owns, as [CupertinoTextField]'s does.
  /// Pass one to read the query, to prefill it, or to clear it.
  final TextEditingController? controller;

  /// Called with the text after each edit the user makes.
  ///
  /// The controller has already been given the new text when this fires, so
  /// this is a notification and not the place the text is stored.
  final ValueChanged<String>? onChanged;

  /// Called when the keyboard's search key is pressed.
  /// `searchBarSearchButtonClicked(_:)`.
  final ValueChanged<String>? onSubmitted;

  /// Called when the cancel button is pressed.
  ///
  /// The field has already been cleared and has already given up focus by the
  /// time this fires, on both paths, so a search bar whose cancel button only
  /// has to clear the query needs no callback here at all. [onChanged] fires
  /// with the empty string first, as it would for any other edit.
  final VoidCallback? onCancel;

  /// Called when the field starts or stops editing.
  /// `searchBarTextDidBeginEditing(_:)` and `searchBarTextDidEndEditing(_:)`.
  ///
  /// There is no [FocusNode] here, and no way to move focus *into* the bar
  /// from Dart: a `UISearchBar` owns its own first-responder status and
  /// `SearchBarApi` has no method to tell it otherwise, so this reports and
  /// does not drive. [CupertinoSearchTextField] takes a focus node and can be
  /// focused programmatically; a bar cannot.
  final ValueChanged<bool>? onFocusChange;

  /// The grey text in the empty field. `UISearchBar.placeholder`.
  ///
  /// Defaults to null, which is `UISearchBar`'s own default: an empty bar says
  /// nothing. That is not [CupertinoSearchTextField]'s default, which is the
  /// localized 'Search' — `UISearchTextField` and `UISearchBar` disagree here
  /// and this follows the class it wraps.
  final String? placeholder;

  /// A line of guidance drawn above the field. `UISearchBar.prompt`.
  ///
  /// Defaults to null, which is `UISearchBar.prompt`'s default. A prompt makes
  /// the bar taller; both paths grow by the same amount.
  final String? prompt;

  /// How the bar draws its background. `UISearchBar.searchBarStyle`.
  ///
  /// Defaults to [CupertinoSearchBarStyle.standard], which is
  /// `UISearchBarStyle.default`'s own value. Inert in the composed bar — see
  /// the class documentation.
  final CupertinoSearchBarStyle style;

  /// Whether a cancel button sits beside the field.
  /// `UISearchBar.showsCancelButton`.
  ///
  /// Defaults to false, which is the property's own default.
  final bool showsCancelButton;

  /// Whether the scope bar is drawn below the field.
  /// `UISearchBar.showsScopeBar`.
  ///
  /// Defaults to false, which is the property's own default.
  ///
  /// `UISearchBar` draws **no scope bar at all for fewer than two
  /// [scopeTitles]**, whatever this says — the header is explicit about it, and
  /// a one-scope bar would be a segmented control with nothing to choose
  /// between. The composed bar does the same, so a bar with one scope title is
  /// the same height on every platform.
  final bool showsScopeBar;

  /// The scope buttons' titles, in order. `UISearchBar.scopeButtonTitles`.
  ///
  /// Defaults to none. Two or more are needed before [showsScopeBar] can draw
  /// anything.
  final List<String> scopeTitles;

  /// Which scope is chosen, as an index into [scopeTitles].
  /// `UISearchBar.selectedScopeButtonIndex`.
  ///
  /// Defaults to 0, which is the property's own default. An index outside
  /// [scopeTitles] selects nothing, which is what `UISearchBar` does with one:
  /// the header says it is ignored when out of range.
  final int selectedScopeIndex;

  /// Called with the index of the scope the user chose.
  /// `searchBar(_:selectedScopeButtonIndexDidChange:)`.
  ///
  /// The bar is controlled, like every other native-backed control here: the
  /// chosen index is reported and [selectedScopeIndex] is what is shown.
  final ValueChanged<int>? onScopeChanged;

  /// Whether the bar's background is translucent. `UISearchBar.isTranslucent`.
  ///
  /// Defaults to true, which is the property's own default on iOS 7 and later.
  /// Inert in the composed bar — see the class documentation.
  final bool translucent;

  /// The colour of the bar's interactive parts — the cancel button, the caret,
  /// the scope bar's selection. `UISearchBar.tintColor`.
  ///
  /// Defaults to null, which leaves the inherited tint alone. Since iOS 7 this
  /// behaves as `UIView.tintColor` and does *not* colour the bar's background;
  /// [barTintColor] is the one that does.
  final Color? tintColor;

  /// The bar's own background colour. `UISearchBar.barTintColor`.
  ///
  /// Defaults to null, which is the property's own default: the bar uses the
  /// system background for its style.
  final Color? barTintColor;

  /// Whether the bar can be used. `UISearchBar.isEnabled`.
  ///
  /// Defaults to true, which is the property's own default.
  ///
  /// `UISearchBar.isEnabled` is **iOS 16.4**, above this package's iOS 15
  /// floor. A disabled bar on iOS 15 or 16.0 to 16.3 therefore keeps the
  /// composed bar, where this works, rather than reaching a `UISearchBar` that
  /// would quietly stay usable. See [NativeCupertinoSearchBar.fallbackReason].
  final bool enabled;

  @override
  State<CupertinoSearchBar> createState() => _CupertinoSearchBarState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(StringProperty('placeholder', placeholder, defaultValue: null));
    properties.add(StringProperty('prompt', prompt, defaultValue: null));
    properties.add(EnumProperty<CupertinoSearchBarStyle>('style', style));
    properties.add(
      FlagProperty('showsCancelButton', value: showsCancelButton, ifTrue: 'cancel button'),
    );
    properties.add(IterableProperty<String>('scopeTitles', scopeTitles, ifEmpty: null));
    properties.add(IntProperty('selectedScopeIndex', selectedScopeIndex));
    properties.add(FlagProperty('enabled', value: enabled, ifFalse: 'disabled'));
  }
}

class _CupertinoSearchBarState extends State<CupertinoSearchBar> {
  /// The controller this widget owns, when the caller passed none.
  TextEditingController? _controller;

  /// The focus node the *composed* bar's field uses.
  ///
  /// Only the composed bar has one. The native bar's first-responder status
  /// belongs to `UISearchBar` and arrives through
  /// `SearchBarEvents.onFocusChange`; see [CupertinoSearchBar.onFocusChange].
  final FocusNode _composedFocusNode = FocusNode();

  TextEditingController get _effectiveController => widget.controller ?? _controller!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _controller = TextEditingController();
    }
    _composedFocusNode.addListener(_handleComposedFocusChanged);
  }

  @override
  void didUpdateWidget(CupertinoSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller == null && oldWidget.controller != null) {
      // The caller took their controller away; carry its value into ours so
      // the query the user typed does not vanish on a rebuild.
      _controller = TextEditingController.fromValue(oldWidget.controller!.value);
    } else if (widget.controller != null && _controller != null) {
      _controller!.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _composedFocusNode.removeListener(_handleComposedFocusChanged);
    _composedFocusNode.dispose();
    _controller?.dispose();
    super.dispose();
  }

  void _handleComposedFocusChanged() {
    widget.onFocusChange?.call(_composedFocusNode.hasFocus);
  }

  /// What the cancel button does in the composed bar.
  ///
  /// The same three things `NativeSearchBarView` does before it reports, in the
  /// same order: clear the field and report that edit, give up focus, then
  /// [CupertinoSearchBar.onCancel]. Clearing the controller does not go through
  /// [CupertinoSearchBar.onChanged] by itself — upstream's text field reports
  /// user edits and not programmatic ones — so the report is made here, which
  /// is what the native side has to do for the same reason.
  void _handleComposedCancel() {
    if (_effectiveController.text.isNotEmpty) {
      _effectiveController.clear();
      widget.onChanged?.call('');
    }
    // The focus node's own listener turns this into onFocusChange(false),
    // exactly as `searchBarTextDidEndEditing` does on the native path.
    _composedFocusNode.unfocus();
    widget.onCancel?.call();
  }

  /// Whether a scope bar is drawn at all.
  ///
  /// `UISearchBar.scopeButtonTitles`' header: "no scope bar shown unless 2 or
  /// more items". The composed bar has to agree with that, or the two paths
  /// would be different heights for a one-scope bar.
  bool get _showsScopeBar => widget.showsScopeBar && widget.scopeTitles.length >= 2;

  /// The scope titles as the native side should read them.
  ///
  /// Empty becomes null rather than an empty array, because nil is
  /// `scopeButtonTitles`' own default and this widget sends the control's
  /// defaults rather than near-misses of them.
  List<String>? get _wireScopeTitles =>
      widget.scopeTitles.isEmpty ? null : List<String>.unmodifiable(widget.scopeTitles);

  /// The bar built out of this package's own widgets.
  ///
  /// This is both the fallback and, in its [measuring] form, the subtree whose
  /// layout fixes the platform view's box. The two differ only in whether they
  /// are wired up: the geometry is identical, which is the whole point — a bar
  /// with a prompt and a scope bar is taller, and it has to be taller by the
  /// same amount on a machine that renders natively and one that does not.
  ///
  /// The measuring copy holds no controller, no focus node and no callbacks,
  /// and is pinned to [CupertinoNativeRenderingMode.never] so that none of its
  /// three native-backed pieces embeds a platform view of its own.
  Widget _composed(BuildContext context, {required bool measuring}) {
    final CupertinoLocalizations localizations = CupertinoLocalizations.of(context);
    final Color? tintColor = widget.tintColor == null
        ? null
        : CupertinoDynamicColor.resolve(widget.tintColor!, context);

    final List<Widget> rows = <Widget>[];

    if (widget.prompt case final String prompt) {
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: _kBarInset),
          child: Text(
            prompt,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: _kPromptFontSize,
              color: CupertinoColors.secondaryLabel.resolveFrom(context),
            ),
          ),
        ),
      );
    }

    // The real field, not a drawing of one: CupertinoSearchTextField is this
    // package's UISearchTextField, and a UISearchBar's field is a
    // UISearchTextField. The measuring copy gets no controller of ours, so the
    // query is never held by a subtree that is only being laid out.
    final Widget field = CupertinoSearchTextField(
      controller: measuring ? null : _effectiveController,
      focusNode: measuring ? null : _composedFocusNode,
      // '' rather than null: null means UISearchBar's own default, which is no
      // placeholder, where CupertinoSearchTextField's null means 'Search'.
      placeholder: widget.placeholder ?? '',
      enabled: widget.enabled,
      cursorColor: tintColor,
      onChanged: measuring ? null : widget.onChanged,
      onSubmitted: measuring ? null : widget.onSubmitted,
    );

    rows.add(
      widget.showsCancelButton
          ? Row(
              children: <Widget>[
                Expanded(child: field),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: _kBarInset),
                  child: CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    foregroundColor: tintColor,
                    onPressed: measuring || !widget.enabled ? null : _handleComposedCancel,
                    child: Text(localizations.cancelButtonLabel, maxLines: 1),
                  ),
                ),
              ],
            )
          : field,
    );

    if (_showsScopeBar) {
      final int selected = widget.selectedScopeIndex;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(top: _kBarInset),
          child: CupertinoSlidingSegmentedControl<int>(
            children: <int, Widget>{
              for (final (int index, String title) in widget.scopeTitles.indexed)
                index: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
            },
            // An index UIKit would ignore selects nothing here too.
            groupValue: selected >= 0 && selected < widget.scopeTitles.length ? selected : null,
            thumbColor: tintColor ?? CupertinoColors.secondarySystemBackground,
            onValueChanged: (int? index) {
              if (measuring || !widget.enabled || index == null) {
                return;
              }
              widget.onScopeChanged?.call(index);
            },
          ),
        ),
      );
    }

    Widget bar = Padding(
      padding: const EdgeInsets.all(_kBarInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      ),
    );

    // barTintColor is a plain colour rather than a material, so the composed
    // bar can honour it exactly. style and translucent cannot be — see the
    // class documentation.
    if (widget.barTintColor case final Color color) {
      bar = ColoredBox(color: CupertinoDynamicColor.resolve(color, context), child: bar);
    }

    if (!measuring) {
      return bar;
    }
    // Every piece of this bar is itself native-backed — the field, the cancel
    // button and the scope bar all have entries in [CupertinoNativeControl] —
    // so a measuring copy left on `auto` would embed three platform views
    // inside the invisible subtree whose only job is to be laid out. Pinned to
    // `never`, it is three Flutter-painted widgets instead, and the box does
    // not move: each of them occupies the same space either way, which is the
    // invariant [NativeMeasuredView] exists to keep.
    return CupertinoNativeRendering(
      mode: CupertinoNativeRenderingMode.never,
      child: bar,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.searchBar,
      fallback: NativeCupertinoSearchBar.fallbackReason(enabled: widget.enabled),
    )) {
      return _composed(context, measuring: false);
    }
    return NativeCupertinoSearchBar(
      controller: _effectiveController,
      sizedBy: _composed(context, measuring: true),
      placeholder: widget.placeholder,
      prompt: widget.prompt,
      style: widget.style,
      showsCancelButton: widget.showsCancelButton,
      showsScopeBar: widget.showsScopeBar,
      scopeTitles: _wireScopeTitles,
      selectedScopeIndex: widget.selectedScopeIndex,
      translucent: widget.translucent,
      tintColor: widget.tintColor,
      barTintColor: widget.barTintColor,
      enabled: widget.enabled,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      onCancel: widget.onCancel,
      onScopeChanged: widget.onScopeChanged,
      onFocusChange: widget.onFocusChange,
    );
  }
}
