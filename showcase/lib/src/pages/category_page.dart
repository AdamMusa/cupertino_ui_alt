// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';

import '../catalog/model.dart';
import '../design/surfaces.dart';
import '../design/tokens.dart';
import 'component_card.dart';

/// One category of the catalog, as a page.
///
/// The grid is two columns where there is room and one where there is not, and
/// an entry marked [ComponentEntry.wide] always takes the full width — a map
/// or a date picker in a half-width column shows nothing useful.
class CategoryPage extends StatelessWidget {
  /// Creates the page for [category].
  const CategoryPage({super.key, required this.category});

  /// What to show.
  final ComponentCategory category;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final bool twoUp = width >= 760.0;
        final double columnWidth = twoUp
            ? (width - ShowcaseSpacing.lg) / 2
            : width;
        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: ShowcaseSpacing.hero),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SectionHeading(
                title: category.title,
                subtitle: category.blurb,
                trailing: Text(
                  '${category.nativeCount} of ${category.components.length} native',
                  style: ShowcaseText.caption(context),
                ),
              ),
              const SizedBox(height: ShowcaseSpacing.xl),
              Wrap(
                spacing: ShowcaseSpacing.lg,
                runSpacing: ShowcaseSpacing.lg,
                children: <Widget>[
                  for (final ComponentEntry entry in category.components)
                    SizedBox(
                      width: entry.wide ? width : columnWidth,
                      child: ComponentCard(entry: entry),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
