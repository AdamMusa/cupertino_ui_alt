// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'cupertino_color_well.dart';
/// @docImport 'cupertino_stepper.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../colors.dart';
import '../icons.dart';
import '../theme.dart';
import 'backends/native_path_control.dart';
import 'native_backend.dart';
import 'native_control.dart';
import 'native_measured_view.dart';

/// The separator the composed components are split on.
///
/// POSIX, on every platform, rather than the host's own. A [CupertinoPathControl]
/// takes the path `NSPathControl` takes — the string this package hands to
/// `URL(fileURLWithPath:)` — so splitting a Windows path on a backslash here
/// would make [CupertinoPathControl.onClicked] report a different shape of
/// string depending on which machine the widget happened to be built on.
const String _kPathSeparator = '/';

/// The composed row's own spacing: the gap on each side of a chevron, the
/// padding around a component's title, and the size of the chevron itself.
///
/// AppKit publishes no metrics for an `NSPathControl` — not its insets, not the
/// width of its arrows — and the native path never reads these: a real path
/// control spaces its own components inside the box this row produced. They are
/// only what keeps the composed row from running its titles together.
const double _kComponentGap = 4.0;
const double _kChevronSize = 11.0;
const EdgeInsets _kComponentPadding = EdgeInsets.symmetric(horizontal: 2.0, vertical: 3.0);

/// Called with the component a [CupertinoPathControl] click landed on: its
/// index from the root, and the path from the root up to and including it.
///
/// `NSPathControl.clickedPathItem`'s index in `pathItems`, and that item's own
/// `URL`.
typedef CupertinoPathComponentCallback = void Function(int index, String path);

/// How a [CupertinoPathControl] draws its path. `NSPathStyle`.
enum CupertinoPathControlStyle {
  /// Every component, with arrows between them, on a light blue field.
  ///
  /// `NSPathStyleStandard`, which is `NSPathControl.pathStyle`'s own default.
  /// A path too long for the control loses its middle components — AppKit
  /// decides which, as it lays the control out.
  standard,

  /// Only the last component, as a pop-up button that shows the whole path
  /// when it is clicked.
  ///
  /// `NSPathStylePopUp`. With [CupertinoPathControl.editable] on, that menu
  /// also carries a row that opens an `NSOpenPanel` for choosing somewhere
  /// else.
  popUp,
}

/// A file-system path drawn as clickable components, with the Finder's own
/// icons.
///
/// On macOS this is a real `NSPathControl`, and the two things that make it
/// worth a platform view are both things no Flutter widget can obtain. The
/// **icons are the file system's**: assigning the control's `url` makes AppKit
/// build one `NSPathControlItem` per component and fill in the image the Finder
/// shows for that path — the volume's disk, an application bundle's own icon, a
/// folder somebody dragged a custom icon onto. And the **truncation is the
/// system's**: a path too long for the control loses its middle components, in
/// the places and at the moment AppKit decides.
///
/// ```dart
/// CupertinoPathControl(
///   path: _directory,
///   onClicked: (int index, String path) => _reveal(path),
///   onChanged: (String path) => setState(() => _directory = path),
/// )
/// ```
///
/// There is no `CupertinoPathControl` in `package:cupertino_ui`, so this API is
/// this package's own. It is shaped like [CupertinoStepper]: the control holds
/// no state, and [onChanged] reports the path the control moved to for the
/// parent to accept and pass back down.
///
/// [path] is not validated and a path that does not exist is still drawn. AppKit
/// asks the file system only for the icons, so a path to something about to be
/// created, or to a volume that has been ejected, shows its components with
/// generic images rather than showing nothing.
///
/// ## Where there is no `NSPathControl`
///
/// AppKit has this control and UIKit has nothing like it: an iOS app browses
/// files through a `UIDocumentPickerViewController`, which is a screen rather
/// than a control. So on iOS, on every non-Apple platform, under `flutter test`,
/// and wherever [CupertinoNativeBackend] is turned off, this widget splits
/// [path] on `/` and lays the components out as a row of tappable segments with
/// chevrons between them. Tapping one reports the same [onClicked], with the
/// same index and the same component path.
///
/// **That row has no icons.** Flutter has no way to ask the file system for the
/// image it shows for a path — there is no channel for it in this package and no
/// equivalent in `dart:io` — and a generic folder glyph repeated down the whole
/// path would be worse than none: it would claim to be the Finder's answer while
/// being the same picture for a disk, an app, a document and a folder. The row
/// also shows the separator itself as the root component, where the real control
/// shows the volume's display name and its disk icon, and it ellipsises its
/// titles where the real control truncates whole components out of the middle.
/// Neither [editable] nor [CupertinoPathControlStyle.popUp]'s menu has a
/// composed equivalent either: the open panel is `NSOpenPanel`, so the composed
/// row never calls [onChanged].
///
/// See also:
///
///  * [CupertinoNativeControl.pathControl], the backend this widget renders
///    through.
///  * [CupertinoColorWell], the other control here whose composed fallback
///    cannot do what the system one does.
///  * <https://developer.apple.com/documentation/appkit/nspathcontrol>
class CupertinoPathControl extends StatelessWidget {
  /// Creates a path control.
  ///
  /// Every default is `NSPathControl`'s own: the standard style, editable, and
  /// enabled, with no background colour of this widget's own.
  const CupertinoPathControl({
    super.key,
    this.path,
    this.placeholder,
    this.style = CupertinoPathControlStyle.standard,
    this.backgroundColor,
    this.editable = true,
    this.enabled = true,
    this.onClicked,
    this.onChanged,
  });

  /// The path shown, as a file-system path rather than a URL string.
  ///
  /// `NSPathControl.url`, built with `URL(fileURLWithPath:)`. Null shows
  /// [placeholder].
  final String? path;

  /// What the control shows when there is no [path].
  ///
  /// `NSPathControl.placeholderString`. Null is the system's own: an empty
  /// control.
  final String? placeholder;

  /// Whether the whole path is drawn or only its last component.
  ///
  /// Defaults to [CupertinoPathControlStyle.standard], which is
  /// `NSPathControl.pathStyle`'s documented default.
  final CupertinoPathControlStyle style;

  /// The colour behind the components. `NSPathControl.backgroundColor`.
  ///
  /// Null leaves AppKit's own, which it picks per style: a light blue under
  /// [CupertinoPathControlStyle.standard] and nothing under the other. That
  /// blue is not a published `NSColor`, so it is not a colour this package can
  /// name — which is why the composed row draws no background when this is
  /// null, and why a control given a colour cannot later be put back to the
  /// system's by passing null again.
  final Color? backgroundColor;

  /// Whether the user may put another path on the control.
  ///
  /// Defaults to true, which is `NSPathControl.isEditable`'s documented
  /// default. An editable control accepts files and folders dropped onto it,
  /// and under [CupertinoPathControlStyle.popUp] its menu carries a row that
  /// opens an `NSOpenPanel`. Both arrive through [onChanged].
  ///
  /// An editable control with no [onChanged] can still be moved by the user —
  /// AppKit changes its own value and this widget is never told — so a control
  /// whose path must stay put wants `editable: false` rather than a missing
  /// callback.
  final bool editable;

  /// Whether the control can be used. `NSControl.isEnabled`.
  ///
  /// Defaults to true, which is every `NSControl`'s own default. Unlike most
  /// controls here this is a parameter of its own rather than being read off a
  /// null callback: a path control with no callbacks is still worth showing,
  /// because displaying a path *is* what it does.
  final bool enabled;

  /// Called with the component a click landed on.
  ///
  /// `NSPathControl`'s action, reading `clickedPathItem` — which the header
  /// says is valid only while the action is being sent — for the index of the
  /// clicked component in `pathItems` and the path from the root up to it.
  ///
  /// Under [CupertinoPathControlStyle.popUp] this is the row the user chose out
  /// of the menu, which is also a component of the path.
  final CupertinoPathComponentCallback? onClicked;

  /// Called with the path the control moved to on its own.
  ///
  /// That is a drop onto an editable control, or the path its `NSOpenPanel`
  /// came back with — the two cases where AppKit sends the action with no
  /// clicked item. The control keeps no state here: it reports the path it
  /// moved to and expects the parent to rebuild this widget with it, exactly as
  /// [CupertinoStepper] does with its value. A parent that ignores the report
  /// leaves the control showing a path the widget does not know about until the
  /// next push disagrees with it.
  ///
  /// Never called on the composed path: choosing a path there would mean
  /// composing a file browser, and the open panel is the system's.
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    _ComposedPathControl composed({required bool measuring}) {
      return _ComposedPathControl(
        path: path,
        placeholder: placeholder,
        style: style,
        backgroundColor: backgroundColor,
        enabled: enabled,
        onClicked: onClicked,
        measuring: measuring,
      );
    }

    if (!CupertinoNativeBackend.shouldRenderNatively(
      context,
      CupertinoNativeControl.pathControl,
    )) {
      return composed(measuring: false);
    }
    // The composed row is also the measure: it lays out, it is never painted,
    // and the real control fills the box it produced. A platform view has no
    // intrinsic size and AppKit publishes no metric for a path control, so
    // there is nothing to borrow here — but both paths then occupy the same
    // space, so whether a machine can run the control never moves anything
    // else on screen. The box matters more here than for most controls: its
    // width is what decides how much of the path AppKit can show before it
    // truncates.
    return NativeMeasuredView(
      sizedBy: composed(measuring: true),
      child: NativeCupertinoPathControl(
        path: path,
        placeholder: placeholder,
        style: style,
        backgroundColor: backgroundColor,
        editable: editable,
        enabled: enabled,
        onClicked: onClicked,
        onChanged: onChanged,
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(StringProperty('path', path, defaultValue: null));
    properties.add(EnumProperty<CupertinoPathControlStyle>('style', style));
    properties.add(FlagProperty('editable', value: editable, ifFalse: 'not editable'));
    properties.add(FlagProperty('enabled', value: enabled, ifFalse: 'disabled'));
  }
}

/// One component of a path: what it is called, and the path it stands for.
///
/// The second is what [CupertinoPathControl.onClicked] reports, and it matches
/// what `NSPathControlItem.URL` holds — the partial path from the root up to and
/// including this component.
@immutable
class _PathComponent {
  const _PathComponent({required this.title, required this.path});

  final String title;
  final String path;
}

/// The row of components this package composes where there is no
/// `NSPathControl`.
///
/// Not a painted `NSPathControl`: it has no file-system icons, no system
/// truncation, and no way to choose a path. See the class doc on
/// [CupertinoPathControl] — those are differences in what the row can know, not
/// in how carefully it is drawn.
class _ComposedPathControl extends StatelessWidget {
  const _ComposedPathControl({
    required this.path,
    required this.placeholder,
    required this.style,
    required this.backgroundColor,
    required this.enabled,
    required this.onClicked,
    required this.measuring,
  });

  final String? path;
  final String? placeholder;
  final CupertinoPathControlStyle style;
  final Color? backgroundColor;
  final bool enabled;
  final CupertinoPathComponentCallback? onClicked;

  /// Whether this tree exists only to be laid out.
  ///
  /// The measuring copy is never painted or hit-tested, so it is built without
  /// the gesture recognisers. The geometry is identical either way: the row's
  /// box is its titles, its chevrons and its padding, none of which depend on
  /// whether a segment can be tapped.
  final bool measuring;

  /// [path] split into the components a real control would show.
  ///
  /// The first component of an absolute path is the root, which the real control
  /// titles with the volume's display name; there is no way to ask for that
  /// name here, so the separator stands in for it. Empty runs between
  /// separators are dropped, which is what `URL(fileURLWithPath:)` does with
  /// them too.
  static List<_PathComponent> componentsOf(String path) {
    final bool absolute = path.startsWith(_kPathSeparator);
    final List<_PathComponent> components = <_PathComponent>[
      if (absolute) const _PathComponent(title: _kPathSeparator, path: _kPathSeparator),
    ];
    final List<String> walked = <String>[];
    for (final String part in path.split(_kPathSeparator)) {
      if (part.isEmpty) {
        continue;
      }
      walked.add(part);
      components.add(
        _PathComponent(
          title: part,
          path: (absolute ? _kPathSeparator : '') + walked.join(_kPathSeparator),
        ),
      );
    }
    return components;
  }

  @override
  Widget build(BuildContext context) {
    final TextStyle text = CupertinoTheme.of(context).textTheme.textStyle;
    final Color label = CupertinoColors.label.resolveFrom(context);
    final Color dimmed = CupertinoColors.secondaryLabel.resolveFrom(context);
    final List<_PathComponent> components = path == null
        ? const <_PathComponent>[]
        : componentsOf(path!);

    Widget title(_PathComponent component, int index) {
      // One line, ellipsised rather than wrapped: a path control is a single
      // row of components and one that wrapped would be taller than the
      // control it stands in for, which would move everything around it. The
      // real control truncates differently — it drops whole components out of
      // the middle — and that difference is in the class doc.
      final Widget content = Padding(
        padding: _kComponentPadding,
        child: Text(
          component.title,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: text.copyWith(color: enabled ? label : dimmed),
        ),
      );
      if (measuring || !enabled || onClicked == null) {
        return content;
      }
      return Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onClicked!(index, component.path),
          child: content,
        ),
      );
    }

    // The chevron follows the reading direction, as the real control's arrows
    // do: AppKit mirrors a path control through `userInterfaceLayoutDirection`,
    // which this package sends down with every push.
    final IconData chevron = Directionality.of(context) == TextDirection.rtl
        ? CupertinoIcons.left_chevron
        : CupertinoIcons.right_chevron;

    final List<Widget> children;
    if (components.isEmpty) {
      children = <Widget>[
        Padding(
          padding: _kComponentPadding,
          child: Text(
            placeholder ?? '',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: text.copyWith(
              color: CupertinoColors.placeholderText.resolveFrom(context),
            ),
          ),
        ),
      ];
    } else if (style == CupertinoPathControlStyle.popUp) {
      // The pop-up style shows the last component alone, so that is what the
      // row shows — and what it is sized to. Measuring a pop-up path control
      // by the whole path would give the platform view a box several times the
      // width of the control that goes in it.
      children = <Widget>[
        Flexible(child: title(components.last, components.length - 1)),
        const SizedBox(width: _kComponentGap),
        Icon(CupertinoIcons.chevron_down, size: _kChevronSize, color: dimmed),
      ];
    } else {
      children = <Widget>[
        for (final (int index, _PathComponent component) in components.indexed) ...<Widget>[
          if (index > 0) ...<Widget>[
            const SizedBox(width: _kComponentGap),
            Icon(chevron, size: _kChevronSize, color: dimmed),
            const SizedBox(width: _kComponentGap),
          ],
          Flexible(child: title(component, index)),
        ],
      ];
    }

    final Widget row = Row(mainAxisSize: MainAxisSize.min, children: children);
    if (backgroundColor == null) {
      // Nothing behind the components, because the system's own default under
      // the standard style is a light blue AppKit does not publish. Painting an
      // approximation of it would be this package inventing the one part of
      // this control it cannot see.
      return row;
    }
    return ColoredBox(
      color: CupertinoDynamicColor.maybeResolve(backgroundColor, context) ?? backgroundColor!,
      child: row,
    );
  }
}
