// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io' show Platform;

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';

import '../catalog/catalog.dart';
import '../catalog/model.dart';
import '../design/surfaces.dart';
import '../design/tokens.dart';

/// The landing page: the claim, the proof that it is running, and the numbers.
class OverviewPage extends StatelessWidget {
  /// Creates the overview.
  const OverviewPage({super.key, required this.onBrowse});

  /// Called when the reader wants to start looking at components.
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: ShowcaseSpacing.hero),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _Hero(onBrowse: onBrowse),
          const SizedBox(height: ShowcaseSpacing.xxl),
          const _BackendPanel(),
          const SizedBox(height: ShowcaseSpacing.xxl),
          const _DropInPanel(),
          const SizedBox(height: ShowcaseSpacing.xxl),
          const _DifferencePanel(),
        ],
      ),
    );
  }
}

/// The headline, a live strip of real controls, and the counts.
class _Hero extends StatelessWidget {
  const _Hero({required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final int componentCount = kAllComponents.length;
    final int nativeCount = kAllComponents
        .where((ComponentEntry c) => c.iosClass != null || c.macosClass != null)
        .length;
    return ShowcaseCard(
      radius: ShowcaseRadius.largeAll,
      padding: const EdgeInsets.all(ShowcaseSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'cupertino_ui_alt',
            style: ShowcaseText.mono(
              context,
              color: ShowcaseColors.accent(context),
              size: 13.0,
            ).copyWith(letterSpacing: 0.4),
          ),
          const SizedBox(height: ShowcaseSpacing.md),
          Text('Cupertino, rendered\nby Cupertino.', style: ShowcaseText.display(context)),
          const SizedBox(height: ShowcaseSpacing.lg),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620.0),
            child: Text(
              'A drop-in replacement for package:cupertino_ui that puts the real '
              'UIKit and AppKit controls behind the same API. Change one line in '
              'your pubspec and the switch in your app becomes a UISwitch, the '
              'slider becomes an NSSlider, and the date picker starts speaking '
              "the user's own calendar. Everything below is running right now, "
              'on the system that drew it.',
              style: ShowcaseText.body(context).copyWith(fontSize: 15.0),
            ),
          ),
          const SizedBox(height: ShowcaseSpacing.xl),
          const _LiveStrip(),
          const SizedBox(height: ShowcaseSpacing.xl),
          Wrap(
            spacing: ShowcaseSpacing.page,
            runSpacing: ShowcaseSpacing.lg,
            children: <Widget>[
              StatTile(value: '$componentCount', label: 'components here'),
              StatTile(value: '$nativeCount', label: 'on a real system class'),
              const StatTile(value: '38', label: 'platform-view controls'),
              const StatTile(value: '7828', label: 'API declarations matched'),
              const StatTile(value: '1964', label: "upstream's own tests, passing"),
            ],
          ),
          const SizedBox(height: ShowcaseSpacing.xl),
          Row(
            children: <Widget>[
              CupertinoButton.filled(
                onPressed: onBrowse,
                child: const Text('Browse the components'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A handful of real controls on the landing page, because the fastest way to
/// make this argument is to let someone touch one.
class _LiveStrip extends StatefulWidget {
  const _LiveStrip();

  @override
  State<_LiveStrip> createState() => _LiveStripState();
}

class _LiveStripState extends State<_LiveStrip> {
  bool _on = true;
  double _value = 0.68;
  int _segment = 1;

  @override
  Widget build(BuildContext context) {
    return ShowcaseWell(
      minHeight: 104.0,
      padding: const EdgeInsets.symmetric(
        horizontal: ShowcaseSpacing.xl,
        vertical: ShowcaseSpacing.lg,
      ),
      child: Wrap(
        spacing: ShowcaseSpacing.page,
        runSpacing: ShowcaseSpacing.lg,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.center,
        children: <Widget>[
          CupertinoSwitch(value: _on, onChanged: (bool v) => setState(() => _on = v)),
          SizedBox(
            width: 180.0,
            child: CupertinoSlider(
              value: _value,
              onChanged: (double v) => setState(() => _value = v),
            ),
          ),
          SizedBox(
            width: 220.0,
            child: CupertinoSlidingSegmentedControl<int>(
              groupValue: _segment,
              onValueChanged: (int? v) => setState(() => _segment = v ?? 0),
              children: const <int, Widget>{
                0: Text('Real'),
                1: Text('Native'),
                2: Text('Both'),
              },
            ),
          ),
          const CupertinoActivityIndicator(),
        ],
      ),
    );
  }
}

/// What the bridge says about itself, read live.
///
/// This panel is the one place the showcase stops arguing and simply reports:
/// whether the native backend is linked in, how many controls this platform
/// has a real class for, and the accent colour read straight out of the
/// operating system — a value Flutter cannot see at all.
class _BackendPanel extends StatelessWidget {
  const _BackendPanel();

  @override
  Widget build(BuildContext context) {
    final bool available = CupertinoNativeBackend.isAvailable;
    final Set<CupertinoNativeControl> supported =
        CupertinoNativeBackend.supportedControls;
    final Color? accent = CupertinoNativeSystem.accentColor;
    final String platform = Platform.isMacOS
        ? 'macOS'
        : Platform.isIOS
        ? 'iOS'
        : Platform.operatingSystem;
    return ShowcaseCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('The bridge, right now', style: ShowcaseText.headline(context)),
          const SizedBox(height: ShowcaseSpacing.xs),
          Text(
            'Not a claim on a page — these are read out of the running process. '
            'A control falls back to this package’s own drawing whenever the '
            'answer here is no, per instance, and never silently.',
            style: ShowcaseText.body(context),
          ),
          const SizedBox(height: ShowcaseSpacing.lg),
          _Fact(
            label: 'Native backend',
            value: available ? 'linked in' : 'not available',
            good: available,
          ),
          _Fact(label: 'Platform', value: platform, good: true),
          _Fact(
            label: 'Controls with a real class here',
            value: '${supported.length} of ${CupertinoNativeControl.values.length}',
            good: supported.isNotEmpty,
          ),
          _Fact(
            label: 'System accent colour',
            value: accent == null
                ? 'nothing to ask'
                : '#${(accent.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
            good: accent != null,
            swatch: accent,
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.label,
    required this.value,
    required this.good,
    this.swatch,
  });

  final String label;
  final String value;
  final bool good;
  final Color? swatch;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ShowcaseSpacing.sm),
      child: Row(
        children: <Widget>[
          CupertinoIcon.symbol(
            good ? 'checkmark.circle.fill' : 'minus.circle',
            size: 16.0,
            color: good
                ? ShowcaseColors.accent(context)
                : ShowcaseColors.tertiaryLabel(context),
          ),
          const SizedBox(width: ShowcaseSpacing.md),
          Expanded(child: Text(label, style: ShowcaseText.body(context))),
          if (swatch != null) ...<Widget>[
            Container(
              width: 14.0,
              height: 14.0,
              decoration: BoxDecoration(
                color: swatch,
                borderRadius: BorderRadius.circular(4.0),
                border: Border.all(color: ShowcaseColors.hairline(context), width: 0.5),
              ),
            ),
            const SizedBox(width: ShowcaseSpacing.sm),
          ],
          Text(value, style: ShowcaseText.mono(context, size: 12.0)),
        ],
      ),
    );
  }
}

/// The one-line change, because that is the whole adoption story.
class _DropInPanel extends StatelessWidget {
  const _DropInPanel();

  @override
  Widget build(BuildContext context) {
    return ShowcaseCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('A drop-in replacement', style: ShowcaseText.headline(context)),
          const SizedBox(height: ShowcaseSpacing.xs),
          Text(
            'Not a new API to learn. This package is a fork of cupertino_ui 1.1.7 '
            'with the same public surface — 7828 declarations, checked against '
            "the upstream baseline on every build — so your existing widget tree "
            'compiles unchanged and starts rendering natively.',
            style: ShowcaseText.body(context),
          ),
          const SizedBox(height: ShowcaseSpacing.lg),
          const CodeBlock(
            code: '''
dependencies:
  # cupertino_ui: ^1.1.7
  cupertino_ui_alt: ^0.2.0

# Your code does not change:
import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';

CupertinoSwitch(value: on, onChanged: onChanged)   // now a UISwitch
CupertinoSlider(value: v, onChanged: onChanged)    // now an NSSlider''',
          ),
        ],
      ),
    );
  }
}

/// The three things that are different, stated plainly.
class _DifferencePanel extends StatelessWidget {
  const _DifferencePanel();

  static const List<(String, String, String)> _points = <(String, String, String)>[
    (
      'wand.and.stars',
      'It is the control, not a drawing of it',
      'Every one of these is a platform view holding a real UIKit or AppKit '
          'object. That is not a fidelity argument about pixels: it is how you '
          'get AutoFill, dictation, the system emoji picker, Services, the '
          'accessibility tree the OS already knows how to read, and behaviour '
          'that keeps matching the system through an OS update you did not ship '
          'for.',
    ),
    (
      'ruler',
      'Every number was measured, not assumed',
      'Apple documents almost none of this, and what gets guessed is wrong often '
          'enough to be the main source of bugs. So each metric and default this '
          'package depends on was probed against the real class on a real '
          'machine, and the number is cited in a comment next to the code that '
          'uses it.',
    ),
    (
      'arrow.uturn.backward',
      'And it says so when it cannot',
      'A control that cannot render natively — an older OS, an unsupported '
          'platform, a configuration the system class will not take — falls back '
          'to this package’s own drawing per instance, and can tell you why. '
          'No silent degradation, and no pretending a painted panel is a system '
          'panel.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Why this and not cupertino_ui', style: ShowcaseText.title(context)),
        const SizedBox(height: ShowcaseSpacing.lg),
        for (final (String symbol, String title, String body) point in _points)
          Padding(
            padding: const EdgeInsets.only(bottom: ShowcaseSpacing.md),
            child: ShowcaseCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 2.0),
                    child: CupertinoIcon.symbol(
                      point.$1,
                      size: 20.0,
                      color: ShowcaseColors.accent(context),
                    ),
                  ),
                  const SizedBox(width: ShowcaseSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(point.$2, style: ShowcaseText.headline(context)),
                        const SizedBox(height: ShowcaseSpacing.xs),
                        Text(point.$3, style: ShowcaseText.body(context)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
