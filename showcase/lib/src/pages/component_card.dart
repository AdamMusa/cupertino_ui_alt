// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';

import '../catalog/model.dart';
import '../design/surfaces.dart';
import '../design/tokens.dart';

/// One component: the control running, the classes behind it, and the code.
///
/// The three are deliberately in that order down the card. A reader who only
/// looks at the top of it should still come away with the thing this app is
/// arguing, which is that the control they are looking at is the system's.
class ComponentCard extends StatefulWidget {
  /// Creates a card for [entry].
  const ComponentCard({super.key, required this.entry});

  /// The component.
  final ComponentEntry entry;

  @override
  State<ComponentCard> createState() => _ComponentCardState();
}

class _ComponentCardState extends State<ComponentCard> {
  bool _showCode = false;

  @override
  Widget build(BuildContext context) {
    final ComponentEntry entry = widget.entry;
    return ShowcaseCard(
      padding: const EdgeInsets.all(ShowcaseSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(entry.name, style: ShowcaseText.headline(context)),
          const SizedBox(height: ShowcaseSpacing.xs),
          Text(entry.summary, style: ShowcaseText.body(context)),
          const SizedBox(height: ShowcaseSpacing.md),
          Wrap(
            spacing: ShowcaseSpacing.sm,
            runSpacing: ShowcaseSpacing.xs,
            children: <Widget>[
              NativeClassBadge(platform: 'iOS', className: entry.iosClass),
              NativeClassBadge(platform: 'macOS', className: entry.macosClass),
            ],
          ),
          const SizedBox(height: ShowcaseSpacing.lg),
          ShowcaseWell(minHeight: entry.wellHeight, child: entry.demo(context)),
          if (entry.note != null) ...<Widget>[
            const SizedBox(height: ShowcaseSpacing.md),
            _MeasuredNote(entry.note!),
          ],
          const SizedBox(height: ShowcaseSpacing.md),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              onPressed: () => setState(() => _showCode = !_showCode),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CupertinoDisclosureButton(
                    expanded: _showCode,
                    semanticsLabel: 'Code',
                    // The chevron is a real NSButton and turns under the click
                    // on its own; the row around it only has to report the tap
                    // once, so the button itself takes no handler here.
                    onChanged: (bool _) => setState(() => _showCode = !_showCode),
                  ),
                  const SizedBox(width: ShowcaseSpacing.sm),
                  Text(
                    'Code',
                    style: ShowcaseText.caption(context).copyWith(
                      color: ShowcaseColors.accent(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_showCode) ...<Widget>[
            const SizedBox(height: ShowcaseSpacing.sm),
            CodeBlock(code: entry.code),
          ],
        ],
      ),
    );
  }
}

/// A measured fact about the real class, set off by a rule in the accent.
///
/// These are the showcase's argument, so they get a shape of their own rather
/// than being a third paragraph of body text.
class _MeasuredNote extends StatelessWidget {
  const _MeasuredNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    // A border rather than a Row of (rule, text) with CrossAxisAlignment
    // .stretch. The Row form reads better and does not work: a card lays out
    // under an unbounded height inside the page's scroll view, and a stretched
    // Row passes that unbounded height down as a tight constraint, which is an
    // infinite-height failure and a blank page.
    return DecoratedBox(
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(
            color: ShowcaseColors.accent(context).withValues(alpha: 0.45),
            width: 2.0,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          ShowcaseSpacing.md,
          ShowcaseSpacing.xs,
          0.0,
          ShowcaseSpacing.xs,
        ),
        child: Text(
          text,
          style: ShowcaseText.body(context).copyWith(fontSize: 13.0),
        ),
      ),
    );
  }
}
