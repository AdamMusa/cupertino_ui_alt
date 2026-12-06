// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart';

/// One component in the showcase.
///
/// Every entry carries the three things this app exists to show at once: the
/// control running, the system class it is on each platform, and the code that
/// produced what you are looking at.
///
/// [iosClass] and [macosClass] are deliberately nullable, and a null is shown
/// rather than hidden. Several components here are a real system control on one
/// platform and this package's own composition on the other — there is no
/// `UIComboBox`, no UIKit token field, no iOS path control — and a showcase
/// that quietly dropped the row would be overstating what it is selling.
@immutable
class ComponentEntry {
  /// Describes one component.
  const ComponentEntry({
    required this.name,
    required this.summary,
    required this.iosClass,
    required this.macosClass,
    required this.code,
    required this.demo,
    this.note,
    this.wide = false,
    this.wellHeight = 88.0,
  });

  /// The widget's Dart name, as a caller types it.
  final String name;

  /// One line on what it is for. Not what it is made of — that is the badges.
  final String summary;

  /// The UIKit class behind it, or null where iOS has none and this package
  /// composes the widget instead.
  final String? iosClass;

  /// The AppKit class behind it, or null where macOS has none.
  final String? macosClass;

  /// The code that produces [demo], trimmed to the part worth reading.
  final String code;

  /// The live control.
  final WidgetBuilder demo;

  /// A measured fact about the real class, where there is one worth knowing.
  ///
  /// This is the showcase's best argument and it is why the field exists: the
  /// difference between a wrapper and a reimplementation is visible in exactly
  /// these details, and every one of them was probed on a real control rather
  /// than read out of a header.
  final String? note;

  /// Whether the card wants the full width of the grid rather than a column.
  ///
  /// For the components that are not a control but a surface — a map, a web
  /// view, a calendar, a sidebar — where a half-width card would show nothing.
  final bool wide;

  /// The smallest the demo well gets, for the few demos that need more room
  /// than a switch.
  final double wellHeight;
}

/// A group of components, and a page of the showcase.
@immutable
class ComponentCategory {
  /// Describes one group.
  const ComponentCategory({
    required this.id,
    required this.title,
    required this.blurb,
    required this.symbol,
    required this.components,
  });

  /// A stable key, used for the selected-page state.
  final String id;

  /// The page's title, and the sidebar row's label.
  final String title;

  /// A paragraph under the title saying what holds this group together.
  final String blurb;

  /// The SF Symbol on the sidebar row.
  final String symbol;

  /// What is in the group.
  final List<ComponentEntry> components;

  /// How many of these run on a real system class on at least one platform.
  int get nativeCount => components
      .where((ComponentEntry c) => c.iosClass != null || c.macosClass != null)
      .length;
}
