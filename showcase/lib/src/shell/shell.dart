// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';

import '../catalog/catalog.dart';
import '../design/tokens.dart';
import '../pages/category_page.dart';
import '../pages/overview_page.dart';

/// The app's frame: a real system sidebar beside the page.
///
/// The frame is itself made of the package. [CupertinoDrawer] is an
/// `NSVisualEffectView` in the sidebar material on macOS and a
/// `UIVisualEffectView` on iOS, and on a window at least 768 points wide it
/// sits *beside* the content rather than over it — which is what
/// `UISplitViewController` does, and the reason that number is the breakpoint
/// rather than one this app picked.
class ShowcaseShell extends StatefulWidget {
  /// Creates the shell.
  const ShowcaseShell({super.key, required this.onBrightnessChanged});

  /// Called when the reader flips the appearance switch.
  final ValueChanged<Brightness?> onBrightnessChanged;

  @override
  State<ShowcaseShell> createState() => _ShowcaseShellState();
}

class _ShowcaseShellState extends State<ShowcaseShell> {
  /// -1 is the overview; anything else indexes [kCatalog].
  int _index = -1;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: ShowcaseColors.canvas(context),
      child: CupertinoDrawerScaffold(
        drawer: CupertinoDrawer(
          width: 256.0,
          child: _Sidebar(
            index: _index,
            onSelected: (int i) => setState(() => _index = i),
            onBrightnessChanged: widget.onBrightnessChanged,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: kShowcaseContentMaxWidth),
              child: Padding(
                // Top inset as in the sidebar: the page runs under the title
                // bar, so its heading starts below where the buttons are.
                padding: const EdgeInsets.fromLTRB(
                  ShowcaseSpacing.xxl,
                  _kTitleBarInset,
                  ShowcaseSpacing.xxl,
                  ShowcaseSpacing.xl,
                ),
                child: _index < 0
                    ? OverviewPage(onBrowse: () => setState(() => _index = 0))
                    // Keyed by category, so switching pages starts a fresh
                    // scroll view at the top rather than carrying the last
                    // page's offset into a page of a different length.
                    : CategoryPage(
                        key: ValueKey<String>(kCatalog[_index].id),
                        category: kCatalog[_index],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The sidebar's contents: the title, the categories, and the appearance
/// switch.
/// How far the sidebar's first row sits below the top of the window.
///
/// A standard Mac title bar is 28 points and the close/minimise/zoom buttons
/// are centred in it, so this is that plus the ordinary gap.
const double _kTitleBarInset = 34.0;

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.index,
    required this.onSelected,
    required this.onBrightnessChanged,
  });

  final int index;
  final ValueChanged<int> onSelected;
  final ValueChanged<Brightness?> onBrightnessChanged;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            // The top inset clears the traffic lights: the window is a
            // full-size content view, so the sidebar runs under the title bar
            // and the first row has to start below the buttons rather than
            // behind them.
            padding: const EdgeInsets.fromLTRB(
              ShowcaseSpacing.lg,
              _kTitleBarInset,
              ShowcaseSpacing.lg,
              ShowcaseSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('cupertino_ui_alt', style: ShowcaseText.headline(context)),
                const SizedBox(height: 2.0),
                Text('truly native', style: ShowcaseText.caption(context)),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: ShowcaseSpacing.sm),
              children: <Widget>[
                _SidebarRow(
                  symbol: 'house',
                  label: 'Overview',
                  selected: index < 0,
                  onPressed: () => onSelected(-1),
                ),
                const SizedBox(height: ShowcaseSpacing.md),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    ShowcaseSpacing.md,
                    0.0,
                    ShowcaseSpacing.md,
                    ShowcaseSpacing.sm,
                  ),
                  child: Text(
                    'COMPONENTS',
                    style: ShowcaseText.caption(context).copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                for (int i = 0; i < kCatalog.length; i += 1)
                  _SidebarRow(
                    symbol: kCatalog[i].symbol,
                    label: kCatalog[i].title,
                    count: kCatalog[i].components.length,
                    selected: index == i,
                    onPressed: () => onSelected(i),
                  ),
              ],
            ),
          ),
          Container(height: 0.5, color: ShowcaseColors.hairline(context)),
          Padding(
            padding: const EdgeInsets.all(ShowcaseSpacing.md),
            child: _AppearanceControl(onChanged: onBrightnessChanged),
          ),
        ],
      ),
    );
  }
}

/// One row of the sidebar.
class _SidebarRow extends StatelessWidget {
  const _SidebarRow({
    required this.symbol,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.count,
  });

  final String symbol;
  final String label;
  final bool selected;
  final VoidCallback onPressed;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final Color tint = selected
        ? ShowcaseColors.accent(context)
        : ShowcaseColors.label(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2.0),
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(
          horizontal: ShowcaseSpacing.md,
          vertical: ShowcaseSpacing.sm,
        ),
        minimumSize: Size.zero,
        borderRadius: ShowcaseRadius.smallAll,
        color: selected ? ShowcaseColors.accentWash(context) : null,
        onPressed: onPressed,
        child: Row(
          children: <Widget>[
            CupertinoIcon.symbol(symbol, size: 15.0, color: tint),
            const SizedBox(width: ShowcaseSpacing.md),
            Expanded(
              child: Text(
                label,
                style: ShowcaseText.body(context).copyWith(
                  fontSize: 13.0,
                  color: tint,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (count != null)
              Text('$count', style: ShowcaseText.caption(context)),
          ],
        ),
      ),
    );
  }
}

/// Light, dark, or whatever the system says.
///
/// The third option is the one worth having: `CupertinoNativeSystem` can ask
/// the OS what appearance it is in, which is the *system's* answer rather than
/// the app's overridden one, and that is a question Flutter has no API for.
class _AppearanceControl extends StatefulWidget {
  const _AppearanceControl({required this.onChanged});

  final ValueChanged<Brightness?> onChanged;

  @override
  State<_AppearanceControl> createState() => _AppearanceControlState();
}

class _AppearanceControlState extends State<_AppearanceControl> {
  int _mode = 0;

  static const List<Brightness?> _values = <Brightness?>[
    null,
    Brightness.light,
    Brightness.dark,
  ];

  @override
  Widget build(BuildContext context) {
    return CupertinoSlidingSegmentedControl<int>(
      groupValue: _mode,
      onValueChanged: (int? v) {
        setState(() => _mode = v ?? 0);
        widget.onChanged(_values[_mode]);
      },
      children: const <int, Widget>{
        0: Padding(
          padding: EdgeInsets.symmetric(vertical: 2.0),
          child: Text('Auto', style: TextStyle(fontSize: 12.0)),
        ),
        1: Padding(
          padding: EdgeInsets.symmetric(vertical: 2.0),
          child: Text('Light', style: TextStyle(fontSize: 12.0)),
        ),
        2: Padding(
          padding: EdgeInsets.symmetric(vertical: 2.0),
          child: Text('Dark', style: TextStyle(fontSize: 12.0)),
        ),
      },
    );
  }
}
