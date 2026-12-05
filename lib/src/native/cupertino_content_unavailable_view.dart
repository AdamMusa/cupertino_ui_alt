// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart';

import '../activity_indicator.dart';
import '../button.dart';
import '../colors.dart';
import '../icons.dart';
import '../text_theme.dart';
import '../theme.dart';
import 'backends/native_content_unavailable_view.dart';
import 'generated/cupertino_native.g.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';
import 'sf_symbols.dart';

/// The painted empty state's metrics.
///
/// `UIContentUnavailableConfiguration` publishes none of these. Its
/// `directionalLayoutMargins`, its `imageProperties.maximumSize`, its
/// `imageProperties.tintColor`, its two `textProperties` fonts and its four
/// paddings are all settable properties whose *factory* values the header does
/// not state — which is exactly why the native path never sets them. So these
/// are an approximation, each named after the property it stands in for, and
/// only the painted empty state uses them: a real `UIContentUnavailableView`
/// keeps UIKit's own.
const double _kLayoutMargin = 20.0;
const double _kSymbolSize = 52.0;
const double _kImageToTextPadding = 10.0;
const double _kTextToSecondaryTextPadding = 4.0;
const double _kTextToButtonPadding = 16.0;
const double _kButtonToSecondaryButtonPadding = 4.0;

/// Where a [CupertinoContentUnavailableView] puts its symbol, text and
/// buttons.
///
/// `UIContentUnavailableAlignment`.
enum CupertinoContentUnavailableAlignment {
  /// Everything is centred horizontally.
  center,

  /// Everything is pulled to the leading edge, which is the left in a
  /// left-to-right layout and the right in a right-to-left one.
  natural,
}

/// The system's own "nothing here" presentation: the screen a list shows
/// instead of rows.
///
/// On iOS 17 and later this is a real `UIContentUnavailableView`, so the
/// symbol's size and weight, the two fonts, the spacing between the elements,
/// the button's style and the way all of it reflows at the larger Dynamic Type
/// sizes are UIKit's rather than this package's. There is no
/// `CupertinoContentUnavailableView` in `package:cupertino_ui`, so this
/// widget's API is this package's own.
///
/// ```dart
/// CupertinoContentUnavailableView(
///   icon: CupertinoIcons.tray,
///   text: 'No Drafts',
///   secondaryText: 'Drafts you save appear here.',
///   actionLabel: 'New Draft',
///   onAction: _newDraft,
/// )
/// ```
///
/// ## The three presentations
///
/// There is no bare `UIContentUnavailableConfiguration` to configure: the
/// class has no `init` at all, and a configuration can only come from
/// `.empty()`, `.loading()` or `.search()`. Those are not three styles over
/// one set of defaults — each carries its own. `.loading()` carries a spinner
/// where the others carry an image, and `.search()` carries the system's own
/// localised "No Results" wording and its magnifying glass. Starting from the
/// right one is how the view gets UIKit's metrics and UIKit's words instead of
/// this package's guess at them, which is why the presentation is picked by
/// constructor — the default one for `.empty()`,
/// [CupertinoContentUnavailableView.loading] and
/// [CupertinoContentUnavailableView.search] — and not by a property that could
/// be left unset.
///
/// Anything this widget does not give is left at whatever the factory put
/// there, so [CupertinoContentUnavailableView.search] with no [text] shows the
/// system's own "No Results" in the user's own language.
///
/// ## Unlike the rest of this package
///
/// Every other native control here sits at an intrinsic size inside the box it
/// is given. This one *is* the box: it fills the space it is offered and
/// centres its content in it, the same way the Flutter-painted form below does.
///
/// ## Where there is no system view
///
/// `UIContentUnavailableView` arrived in iOS 17 and AppKit has no counterpart
/// at all, so under `flutter test`, on macOS, on every non-Apple platform and
/// on an iPhone below iOS 17, the symbol, the text and the buttons are painted
/// by this package. That form is complete — the buttons work, the spinner
/// spins, [scrollEnabled] scrolls — with one thing it cannot reach: the
/// localised strings the system keeps for `.search()`. Flutter has no access
/// to them, so a [CupertinoContentUnavailableView.search] view with no [text]
/// of its own has a title on iOS 17 and no title in the painted form. Pass
/// your own [text] wherever the fallback matters.
///
/// Only [CupertinoIcons] glyphs that map to an SF Symbol reach the system
/// view; one that does not keeps its glyph in the painted form and leaves the
/// native view on the factory's own image. See [CupertinoSfSymbols.nameFor].
///
/// See also:
///
///  * [CupertinoNativeControl.contentUnavailableView], which records what this
///    needs.
///  * <https://developer.apple.com/design/human-interface-guidelines/loading>
class CupertinoContentUnavailableView extends StatelessWidget {
  /// Creates the "nothing here yet" presentation, from
  /// `UIContentUnavailableConfiguration.empty()`.
  const CupertinoContentUnavailableView({
    super.key,
    this.icon,
    this.text,
    this.secondaryText,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.alignment,
    this.scrollEnabled = false,
  }) : _preset = NativeContentUnavailablePreset.empty,
       assert(
         (actionLabel == null) == (onAction == null),
         'An action button needs both a label and a callback: the schema has no '
         'way to say that a titled button is disabled, so a label without a '
         'callback would be a button that looks live and does nothing.',
       ),
       assert(
         (secondaryActionLabel == null) == (onSecondaryAction == null),
         'A secondary action button needs both a label and a callback, for the '
         'same reason the primary one does.',
       );

  /// Creates the loading presentation, from
  /// `UIContentUnavailableConfiguration.loading()`.
  ///
  /// There is no [icon] here: `.loading()` carries a `UIActivityIndicatorView`
  /// where the other two carry an image, and that spinner is the whole point
  /// of this presentation.
  ///
  /// ```dart
  /// CupertinoContentUnavailableView.loading(text: 'Loading Messages')
  /// ```
  const CupertinoContentUnavailableView.loading({
    super.key,
    this.text,
    this.secondaryText,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.alignment,
    this.scrollEnabled = false,
  }) : _preset = NativeContentUnavailablePreset.loading,
       icon = null,
       assert(
         (actionLabel == null) == (onAction == null),
         'An action button needs both a label and a callback.',
       ),
       assert(
         (secondaryActionLabel == null) == (onSecondaryAction == null),
         'A secondary action button needs both a label and a callback.',
       );

  /// Creates the no-results presentation, from
  /// `UIContentUnavailableConfiguration.search()`.
  ///
  /// This is the one to put behind an empty search result, because the
  /// configuration arrives already carrying the system's own magnifying glass
  /// and its own "No Results" wording, localised — strings this package cannot
  /// get at and would otherwise be asking every app to retype.
  ///
  /// ```dart
  /// CupertinoContentUnavailableView.search()
  /// ```
  ///
  /// A [text] of your own replaces that wording, which is what to do when the
  /// view has to read the same on a machine with no `UIContentUnavailableView`
  /// to lend.
  const CupertinoContentUnavailableView.search({
    super.key,
    this.icon,
    this.text,
    this.secondaryText,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.alignment,
    this.scrollEnabled = false,
  }) : _preset = NativeContentUnavailablePreset.search,
       assert(
         (actionLabel == null) == (onAction == null),
         'An action button needs both a label and a callback.',
       ),
       assert(
         (secondaryActionLabel == null) == (onSecondaryAction == null),
         'A secondary action button needs both a label and a callback.',
       );

  /// Which configuration factory this view is built from.
  ///
  /// Chosen by constructor rather than taken as a property: see "The three
  /// presentations".
  final NativeContentUnavailablePreset _preset;

  /// The large symbol above the text, resolved to an SF Symbol.
  ///
  /// Null leaves the factory's own image, which for
  /// [CupertinoContentUnavailableView.search] is the system's magnifying
  /// glass. `UIContentUnavailableConfiguration.image`.
  final IconData? icon;

  /// The title.
  ///
  /// Null leaves the factory's own, which is nothing for the default
  /// constructor and the localised "No Results" for
  /// [CupertinoContentUnavailableView.search].
  /// `UIContentUnavailableConfiguration.text`.
  final String? text;

  /// The sentence under the title, explaining what would put content here.
  ///
  /// `UIContentUnavailableConfiguration.secondaryText`.
  final String? secondaryText;

  /// The action button's label, or null for no action button.
  ///
  /// Only the label comes from here: the button's style is the one the factory
  /// already put on `UIContentUnavailableConfiguration.button`, so it is
  /// UIKit's button and not a button this package assembled.
  ///
  /// Must be given together with [onAction].
  final String? actionLabel;

  /// Called when the action button is pressed.
  ///
  /// `UIContentUnavailableConfiguration.buttonProperties.primaryAction`.
  final VoidCallback? onAction;

  /// A second button's label, below the first, or null for no second button.
  ///
  /// `UIContentUnavailableConfiguration.secondaryButton`. Must be given
  /// together with [onSecondaryAction].
  final String? secondaryActionLabel;

  /// Called when the secondary button is pressed.
  final VoidCallback? onSecondaryAction;

  /// Where the content sits inside the view.
  ///
  /// `UIContentUnavailableConfiguration.alignment`. Null leaves the factory's
  /// own, which the header does not state — so a view that names no alignment
  /// is never pushed onto a guess. The painted form centres in that case.
  final CupertinoContentUnavailableAlignment? alignment;

  /// Whether the content scrolls when it does not fit.
  ///
  /// Defaults to false, which is `UIContentUnavailableView.scrollEnabled`'s
  /// own default. True needs a bounded height, as any scrollable does.
  final bool scrollEnabled;

  @override
  Widget build(BuildContext context) {
    final String? symbol = CupertinoSfSymbols.nameFor(icon);

    _PaintedContentUnavailableView painted({required bool measuring}) {
      return _PaintedContentUnavailableView(
        preset: _preset,
        icon: icon,
        text: text,
        secondaryText: secondaryText,
        actionLabel: actionLabel,
        onAction: onAction,
        secondaryActionLabel: secondaryActionLabel,
        onSecondaryAction: onSecondaryAction,
        alignment: alignment,
        scrollEnabled: scrollEnabled,
        measuring: measuring,
      );
    }

    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.contentUnavailableView,
    )) {
      return painted(measuring: false);
    }
    // A platform view has no intrinsic size, and this one has no metric to
    // borrow either: it fills what it is given. The painted empty state is
    // the measure — it lays out, it is never painted, and the system view
    // fills the box it produced — so both paths occupy the same space and
    // whether a machine can run the view never moves anything else on screen.
    return NativeMeasuredView(
      sizedBy: painted(measuring: true),
      child: NativeCupertinoContentUnavailableView(
        preset: _preset,
        symbol: symbol,
        text: text,
        secondaryText: secondaryText,
        actionLabel: actionLabel,
        onAction: onAction,
        secondaryActionLabel: secondaryActionLabel,
        onSecondaryAction: onSecondaryAction,
        alignment: alignment,
        scrollEnabled: scrollEnabled,
      ),
    );
  }
}

/// The empty state, painted by this package where there is no system view.
///
/// This is the whole presentation and not a sketch of one: the buttons fire,
/// the spinner spins, and [scrollEnabled] gives the content somewhere to go
/// when it does not fit. It runs under `flutter test`, on macOS and on an
/// iPhone below iOS 17, so it has to work.
class _PaintedContentUnavailableView extends StatelessWidget {
  const _PaintedContentUnavailableView({
    required this.preset,
    required this.icon,
    required this.text,
    required this.secondaryText,
    required this.actionLabel,
    required this.onAction,
    required this.secondaryActionLabel,
    required this.onSecondaryAction,
    required this.alignment,
    required this.scrollEnabled,
    required this.measuring,
  });

  final NativeContentUnavailablePreset preset;
  final IconData? icon;
  final String? text;
  final String? secondaryText;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;
  final CupertinoContentUnavailableAlignment? alignment;
  final bool scrollEnabled;

  /// Whether this tree exists only to be laid out.
  ///
  /// The measuring copy is never painted or hit-tested, so it is built with
  /// the buttons dead and the spinner stopped — a `CupertinoActivityIndicator`
  /// that is never drawn should not be driving a ticker. Neither changes the
  /// geometry: a disabled [CupertinoButton] is the size of a live one, and a
  /// stopped indicator is the size of a spinning one.
  final bool measuring;

  /// The glyph the painted form draws above the text.
  ///
  /// `.search()` carries the system's magnifying glass when no image was
  /// given, so the painted form draws the same glyph rather than nothing.
  /// `.empty()` carries no image, and `.loading()` carries a spinner instead
  /// of one.
  IconData? get _glyph {
    if (icon case final IconData icon) {
      return icon;
    }
    return preset == NativeContentUnavailablePreset.search ? CupertinoIcons.search : null;
  }

  /// How the content is aligned across the view.
  ///
  /// A null [alignment] leaves the native view on the factory's own, which the
  /// header does not state; the painted form has to draw something, and every
  /// system empty state is centred.
  bool get _centred => alignment != CupertinoContentUnavailableAlignment.natural;

  @override
  Widget build(BuildContext context) {
    final CupertinoTextThemeData textTheme = CupertinoTheme.of(context).textTheme;
    final TextAlign textAlign = _centred ? TextAlign.center : TextAlign.start;
    final List<Widget> children = <Widget>[];

    switch (preset) {
      case NativeContentUnavailablePreset.loading:
        children.add(CupertinoActivityIndicator(animating: !measuring));
      case NativeContentUnavailablePreset.empty:
      case NativeContentUnavailablePreset.search:
        if (_glyph case final IconData glyph) {
          children.add(
            Icon(
              glyph,
              size: _kSymbolSize,
              color: CupertinoColors.secondaryLabel.resolveFrom(context),
            ),
          );
        }
    }

    // The four paddings are gated the way `UIContentUnavailableConfiguration`
    // documents its own: each applies only when both of the things it sits
    // between are there.
    if (text case final String title) {
      if (children.isNotEmpty) {
        children.add(const SizedBox(height: _kImageToTextPadding));
      }
      children.add(Text(title, style: textTheme.navTitleTextStyle, textAlign: textAlign));
    }
    if (secondaryText case final String subtitle) {
      if (text != null) {
        children.add(const SizedBox(height: _kTextToSecondaryTextPadding));
      }
      children.add(
        Text(
          subtitle,
          textAlign: textAlign,
          style: textTheme.textStyle.copyWith(
            color: CupertinoColors.secondaryLabel.resolveFrom(context),
          ),
        ),
      );
    }
    if (actionLabel case final String label) {
      if (text != null) {
        children.add(const SizedBox(height: _kTextToButtonPadding));
      }
      children.add(_button(label, onAction));
    }
    if (secondaryActionLabel case final String label) {
      if (actionLabel != null) {
        children.add(const SizedBox(height: _kButtonToSecondaryButtonPadding));
      }
      children.add(_button(label, onSecondaryAction));
    }

    final Widget content = Padding(
      padding: const EdgeInsets.all(_kLayoutMargin),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: _centred ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: children,
      ),
    );

    if (!scrollEnabled) {
      // Centre in whatever box this is given, and shrink to the content when
      // the box is unbounded. That is what the system view does with the
      // configuration's margins, and it is what makes this tree usable as the
      // native view's own measure.
      return Center(child: content);
    }
    // `UIContentUnavailableView.scrollEnabled` scrolls content that does not
    // fit and leaves content that does fit centred. A sliver that fills the
    // remainder without taking a scroll body of its own is exactly that, where
    // a SingleChildScrollView would pin short content to the top.
    return CustomScrollView(
      slivers: <Widget>[
        SliverFillRemaining(hasScrollBody: false, child: Center(child: content)),
      ],
    );
  }

  /// One of the two buttons.
  ///
  /// A plain [CupertinoButton], because the configuration's own
  /// `UIButtonConfiguration` draws tinted text with no border in all three
  /// presentations.
  Widget _button(String label, VoidCallback? onPressed) {
    return Align(
      alignment: _centred ? Alignment.center : AlignmentDirectional.centerStart,
      child: CupertinoButton(onPressed: measuring ? null : onPressed, child: Text(label)),
    );
  }
}
