// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';

void main() => runApp(const ExampleApp());

/// Pins the whole app to the Flutter-painted implementation when set.
///
/// Only for measuring: running the same showcase with and without the native
/// layer is what turns "does embedding system controls cost anything?" into a
/// number. Nothing in the app reads this otherwise.
///
/// ```sh
/// flutter run --dart-define=paint_only=true --trace-startup
/// ```
const bool kPaintOnly = bool.fromEnvironment('paint_only');

/// Shows every control this package renders with a real system control.
class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  Brightness _brightness = Brightness.light;
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'cupertino_ui_alt',
      theme: CupertinoThemeData(brightness: _brightness),
      builder: (BuildContext context, Widget? child) {
        if (!kPaintOnly) {
          return child!;
        }
        return CupertinoNativeRendering(
          mode: CupertinoNativeRenderingMode.never,
          child: child!,
        );
      },
      home: Builder(
        builder: (BuildContext context) {
          return CupertinoDrawerScaffold(
            drawer: const CupertinoDrawer(child: _DrawerContents()),
            body: CupertinoTabScaffold(
              // On iOS this bar is a real UITabBar, so from iOS 26 it is the
              // floating glass bar the system draws for every other app,
              // selection pill included, without this package asking for it.
              // AppKit has no bottom tab bar, so on macOS the same widget
              // stays Flutter-painted.
              tabBar: CupertinoTabBar(
                currentIndex: _tab,
                onTap: (int index) => setState(() => _tab = index),
                items: const <BottomNavigationBarItem>[
                  BottomNavigationBarItem(
                    icon: CupertinoIcon(CupertinoIcons.slider_horizontal_3),
                    label: 'Controls',
                  ),
                  BottomNavigationBarItem(
                    icon: CupertinoIcon(CupertinoIcons.square_grid_2x2),
                    label: 'Icons',
                  ),
                  BottomNavigationBarItem(
                    icon: CupertinoIcon(CupertinoIcons.calendar),
                    label: 'Pickers',
                  ),
                ],
              ),
              tabBuilder: (BuildContext context, int index) {
                return CupertinoTabView(
                  builder: (BuildContext context) => switch (index) {
                    0 => GalleryPage(
                      brightness: _brightness,
                      onBrightnessChanged: (Brightness value) =>
                          setState(() => _brightness = value),
                    ),
                    1 => const IconsPage(),
                    _ => const PickersPage(),
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/// A leading nav-bar button that opens the sidebar.
class _DrawerButton extends StatelessWidget {
  const _DrawerButton();

  @override
  Widget build(BuildContext context) {
    final CupertinoDrawerScaffoldState? drawer =
        CupertinoDrawerScaffold.maybeOf(context);
    if (drawer == null) {
      return const SizedBox.shrink();
    }
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: drawer.toggleDrawer,
      child: const CupertinoIcon(CupertinoIcons.sidebar_left),
    );
  }
}

/// What the sidebar holds. Drawn over a real sidebar material.
class _DrawerContents extends StatelessWidget {
  const _DrawerContents();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Sidebar',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text(
              'CupertinoDrawer. The panel has no colour of its own: the '
              'background is a real NSVisualEffectView in the sidebar '
              'material on macOS, and a UIVisualEffectView on iOS. On a '
              'window at least 768pt wide it sits beside the content instead '
              'of over it, which is what UISplitViewController does.',
              style: TextStyle(fontSize: 13),
            ),
          ),
          CupertinoListSection.insetGrouped(
            children: const <Widget>[
              CupertinoListTile.notched(
                leading: CupertinoIcon(CupertinoIcons.house),
                title: Text('Home'),
              ),
              CupertinoListTile.notched(
                leading: CupertinoIcon(CupertinoIcons.star),
                title: Text('Favourites'),
              ),
              CupertinoListTile.notched(
                leading: CupertinoIcon(CupertinoIcons.gear),
                title: Text('Settings'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The gallery itself.
class GalleryPage extends StatefulWidget {
  const GalleryPage({
    super.key,
    required this.brightness,
    required this.onBrightnessChanged,
  });

  final Brightness brightness;
  final ValueChanged<Brightness> onBrightnessChanged;

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  bool _plainSwitch = true;
  bool _tintedSwitch = false;
  final bool _disabledSwitch = true;
  double _slider = 0.4;
  double _steppedSlider = 2;
  bool? _checkbox = true;
  bool? _tristateCheckbox;
  String _radio = 'a';
  final double _progress = 0.35;
  int _taps = 0;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        leading: _DrawerButton(),
        middle: Text('cupertino_ui_alt'),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: <Widget>[
            const _BackendBanner(),
            _SettingsSection(
              brightness: widget.brightness,
              onBrightnessChanged: widget.onBrightnessChanged,
            ),
            _ShowcaseSection(
              title: 'CupertinoSwitch',
              footer:
                  'A real UISwitch on iOS and a real NSSwitch on macOS, '
                  'following the Flutter theme rather than the process '
                  'appearance.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Default',
                  build: (BuildContext context) => CupertinoSwitch(
                    value: _plainSwitch,
                    onChanged: (bool value) => setState(() => _plainSwitch = value),
                  ),
                ),
                _ShowcaseRow(
                  label: 'activeTrackColor',
                  build: (BuildContext context) => CupertinoSwitch(
                    value: _tintedSwitch,
                    activeTrackColor: CupertinoColors.systemPurple,
                    onChanged: (bool value) => setState(() => _tintedSwitch = value),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Disabled',
                  build: (BuildContext context) =>
                      CupertinoSwitch(value: _disabledSwitch, onChanged: null),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'CupertinoSlider',
              footer:
                  'UISlider on iOS, NSSlider on macOS. A stepped slider is '
                  'quantised in Swift on iOS, which has no tick-mark support, '
                  'and uses NSSlider.numberOfTickMarks on macOS.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Continuous',
                  wide: true,
                  build: (BuildContext context) => CupertinoSlider(
                    value: _slider,
                    onChanged: (double value) => setState(() => _slider = value),
                  ),
                ),
                _ShowcaseRow(
                  label: '4 divisions',
                  wide: true,
                  build: (BuildContext context) => CupertinoSlider(
                    value: _steppedSlider,
                    max: 4,
                    divisions: 4,
                    onChanged: (double value) => setState(() => _steppedSlider = value),
                  ),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'Activity indicators',
              footer:
                  'UIActivityIndicatorView and UIProgressView on iOS; spinning '
                  'and bar NSProgressIndicator on macOS.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Spinning',
                  build: (BuildContext context) => const CupertinoActivityIndicator(),
                ),
                _ShowcaseRow(
                  label: 'Stopped',
                  build: (BuildContext context) =>
                      const CupertinoActivityIndicator(animating: false),
                ),
                _ShowcaseRow(
                  label: 'radius 16',
                  build: (BuildContext context) =>
                      const CupertinoActivityIndicator(radius: 16),
                ),
                _ShowcaseRow(
                  label: 'Partially revealed',
                  note: 'UIActivityIndicatorView has no partial reveal.',
                  build: (BuildContext context) =>
                      const CupertinoActivityIndicator.partiallyRevealed(progress: 0.5),
                ),
                _ShowcaseRow(
                  label: 'Linear',
                  wide: true,
                  build: (BuildContext context) =>
                      CupertinoLinearActivityIndicator(progress: _progress),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'CupertinoButton',
              footer:
                  'A real UIButton on iOS and NSButton on macOS, with the '
                  'title drawn by the system in the real SF font and the '
                  'background, the press feedback and — from iOS 26 — the '
                  'glass coming from the system control itself. The box is '
                  'measured by Flutter from the same child, padding and text '
                  'style upstream uses, so nothing moves on screen.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Plain',
                  wide: true,
                  build: (BuildContext context) => CupertinoButton(
                    onPressed: () => setState(() => _taps += 1),
                    child: const Text('Tap'),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Tinted',
                  wide: true,
                  build: (BuildContext context) => CupertinoButton.tinted(
                    onPressed: () => setState(() => _taps += 1),
                    child: const Text('Tap'),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Filled',
                  wide: true,
                  build: (BuildContext context) => CupertinoButton.filled(
                    onPressed: () => setState(() => _taps += 1),
                    child: const Text('Tap'),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Icon child',
                  wide: true,
                  note: 'The child is an SF Symbol, so it becomes the '
                      'button\'s image.',
                  build: (BuildContext context) => CupertinoButton.filled(
                    onPressed: () => setState(() => _taps += 1),
                    child: const CupertinoIcon(CupertinoIcons.share),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Disabled',
                  wide: true,
                  build: (BuildContext context) => const CupertinoButton(
                    onPressed: null,
                    child: Text('Tap'),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Row child',
                  wide: true,
                  note: 'An icon beside a label becomes the button\'s own '
                      'image and title, laid out by the system.',
                  build: (BuildContext context) => CupertinoButton.filled(
                    onPressed: () => setState(() => _taps += 1),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        CupertinoIcon(CupertinoIcons.share, size: 18),
                        SizedBox(width: 6),
                        Text('Share'),
                      ],
                    ),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Taps so far',
                  build: (BuildContext context) => Text('$_taps'),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'Checkbox and radio (macOS only)',
              footer:
                  'Real NSButtons on macOS. UIKit has no checkbox or radio '
                  'control at all — iOS expresses both as a list-row '
                  'checkmark — so there is nothing more faithful to render '
                  'there. Selection stays with RawRadio, so group behaviour is '
                  'unchanged.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Checkbox',
                  build: (BuildContext context) => CupertinoCheckbox(
                    value: _checkbox,
                    onChanged: (bool? value) => setState(() => _checkbox = value),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Tristate',
                  build: (BuildContext context) => CupertinoCheckbox(
                    value: _tristateCheckbox,
                    tristate: true,
                    onChanged: (bool? value) => setState(() => _tristateCheckbox = value),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Radio group',
                  build: (BuildContext context) => RadioGroup<String>(
                    groupValue: _radio,
                    onChanged: (String? value) =>
                        setState(() => _radio = value ?? _radio),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        CupertinoRadio<String>(value: 'a'),
                        SizedBox(width: 8),
                        CupertinoRadio<String>(value: 'b'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Reports what the native backend decided for this process.
class _BackendBanner extends StatelessWidget {
  const _BackendBanner();

  @override
  Widget build(BuildContext context) {
    final bool available = CupertinoNativeBackend.isAvailable;
    final List<String> supported = CupertinoNativeBackend.supportedControls
        .map((CupertinoNativeControl control) => control.name)
        .toList()
      ..sort();
    return CupertinoListSection.insetGrouped(
      header: const Text('Native backend'),
      children: <Widget>[
        CupertinoListTile.notched(
          title: const Text('Available'),
          additionalInfo: Text(available ? 'yes' : 'no'),
        ),
        CupertinoListTile.notched(
          title: const Text('FFI bridge'),
          additionalInfo: Text(CupertinoNativeSystem.isAvailable ? 'linked' : 'not linked'),
        ),
        CupertinoListTile.notched(
          title: const Text('System accent'),
          additionalInfo: Text(
            CupertinoNativeSystem.accentColor?.toARGB32().toRadixString(16) ?? 'unavailable',
          ),
          trailing: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: CupertinoNativeSystem.accentColor ?? CupertinoColors.inactiveGray,
              shape: BoxShape.circle,
            ),
          ),
        ),
        CupertinoListTile.notched(
          title: const Text('Controls with a backend'),
          subtitle: Text(supported.isEmpty ? 'none on this platform' : supported.join(', ')),
        ),
      ],
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.brightness, required this.onBrightnessChanged});

  final Brightness brightness;
  final ValueChanged<Brightness> onBrightnessChanged;

  @override
  Widget build(BuildContext context) {
    return CupertinoListSection.insetGrouped(
      header: const Text('Theme'),
      footer: const Text(
        'Native controls follow the Flutter theme, not the process appearance: '
        'switching this to dark darkens the embedded UISwitch/NSSwitch even '
        'when the system is in light mode.',
      ),
      children: <Widget>[
        CupertinoListTile.notched(
          title: const Text('Dark'),
          trailing: CupertinoSwitch(
            value: brightness == Brightness.dark,
            onChanged: (bool value) =>
                onBrightnessChanged(value ? Brightness.dark : Brightness.light),
          ),
        ),
        CupertinoListTile.notched(
          title: const Text('Haptic (iOS)'),
          trailing: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => CupertinoNativeSystem.triggerHaptic(CupertinoHapticStyle.medium),
            child: const Text('Tap'),
          ),
        ),
      ],
    );
  }
}

typedef _RowBuilder = Widget Function(BuildContext context);

class _ShowcaseRow {
  const _ShowcaseRow({
    required this.label,
    required this.build,
    this.note,
    this.wide = false,
  });

  final String label;
  final _RowBuilder build;
  final String? note;

  /// Whether the control needs the full row width rather than a trailing slot.
  final bool wide;
}

/// A group of controls, each one drawn by the system.
class _ShowcaseSection extends StatelessWidget {
  const _ShowcaseSection({required this.title, required this.rows, this.footer});

  final String title;
  final List<_ShowcaseRow> rows;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return CupertinoListSection.insetGrouped(
      header: Text(title),
      footer: footer == null ? null : Text(footer!),
      children: <Widget>[
        for (final _ShowcaseRow row in rows)
          if (row.wide)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(row.label),
                  if (row.note != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(row.note!, style: const TextStyle(fontSize: 12)),
                    ),
                  const SizedBox(height: 8),
                  Builder(builder: row.build),
                ],
              ),
            )
          else
            CupertinoListTile.notched(
              title: Text(row.label),
              subtitle: row.note == null ? null : Text(row.note!),
              trailing: Builder(builder: row.build),
            ),
      ],
    );
  }
}

/// SF Symbols, drawn by the system at every size.
class IconsPage extends StatefulWidget {
  const IconsPage({super.key});

  @override
  State<IconsPage> createState() => _IconsPageState();
}

class _IconsPageState extends State<IconsPage> {
  static const List<IconData> _samples = <IconData>[
    CupertinoIcons.share,
    CupertinoIcons.heart_fill,
    CupertinoIcons.bell,
    CupertinoIcons.cloud_download,
    CupertinoIcons.gear_alt,
    CupertinoIcons.person_crop_circle,
    CupertinoIcons.trash,
    CupertinoIcons.paperplane_fill,
    CupertinoIcons.folder,
    CupertinoIcons.camera,
    CupertinoIcons.location_fill,
    CupertinoIcons.chart_bar,
  ];

  double _size = 34;

  /// How many of the resolved symbols the grid below draws. The whole set
  /// would be well over a thousand platform views on one page, which is a
  /// statement about platform views rather than about the icons.
  static const int _gridCount = 180;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        leading: _DrawerButton(),
        middle: Text('Icons'),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: <Widget>[
            CupertinoListSection.insetGrouped(
              header: const Text('CupertinoIcon'),
              footer: Text(
                'CupertinoIcon takes the same arguments as Icon and lays out '
                'identically, but asks the system for the SF Symbol rather '
                'than drawing a glyph from the font bundled in '
                'package:cupertino_icons, which was traced from SF Symbols 1.0 '
                'in 2019 and has not changed since. '
                '${CupertinoSfSymbols.resolvedCount} of the 1234 glyphs '
                'CupertinoIcons names resolve to a symbol. Drag the slider: '
                'the symbol is redrawn at each size rather than scaled.',
              ),
              children: <Widget>[
                CupertinoListTile.notched(
                  title: const Text('Size'),
                  subtitle: Text(_size.toStringAsFixed(0)),
                  trailing: SizedBox(
                    width: 160,
                    child: CupertinoSlider(
                      value: _size,
                      min: 16,
                      max: 64,
                      onChanged: (double value) => setState(() => _size = value),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: <Widget>[
                          for (final IconData icon in _samples)
                            CupertinoIcon(icon, size: _size),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            CupertinoListSection.insetGrouped(
              header: const Text('Symbols the font never had'),
              footer: const Text(
                'CupertinoIcon.symbol reaches the whole SF Symbols catalogue, '
                'not just the part cupertino_icons traced: any symbol the '
                'running OS knows, by name. Give it a fallback glyph for the '
                'platforms that cannot draw it.',
              ),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: <Widget>[
                      for (final String symbol in <String>[
                        'figure.walk',
                        'sparkles',
                        'wand.and.stars',
                        'brain.head.profile',
                        'shippingbox.fill',
                        'bolt.horizontal.circle.fill',
                      ])
                        CupertinoIcon.symbol(
                          symbol,
                          size: 34,
                          fallback: CupertinoIcons.question_circle,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            CupertinoListSection.insetGrouped(
              header: const Text('Resolution'),
              children: <Widget>[
                for (final IconData icon in _samples.take(6))
                  CupertinoListTile.notched(
                    leading: CupertinoIcon(icon),
                    title: Text(CupertinoSfSymbols.nameFor(icon) ?? 'no symbol'),
                  ),
              ],
            ),
            CupertinoListSection.insetGrouped(
              header: const Text('The whole set'),
              footer: Text(
                'Every one of the ${CupertinoSfSymbols.resolvedCount} symbols '
                'a CupertinoIcons glyph resolves to, each drawn by the system. '
                'Showing the first $_gridCount.',
              ),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: <Widget>[
                      for (final String symbol
                          in CupertinoSfSymbols.names.take(_gridCount))
                        CupertinoIcon.symbol(symbol, size: 24),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The date, time and countdown pickers.
class PickersPage extends StatefulWidget {
  const PickersPage({super.key});

  @override
  State<PickersPage> createState() => _PickersPageState();
}

class _PickersPageState extends State<PickersPage> {
  DateTime _dateTime = DateTime(2026, 12, 4, 9, 41);
  DateTime _date = DateTime(2026, 12, 4);
  DateTime _time = DateTime(2026, 12, 4, 9, 41);
  Duration _countdown = const Duration(hours: 1, minutes: 30);

  Widget _picker(String label, String footer, Widget Function() build) {
    return CupertinoListSection.insetGrouped(
      header: Text(label),
      footer: Text(footer),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(8),
          child: SizedBox(height: 200, child: build()),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        leading: _DrawerButton(),
        middle: Text('Pickers'),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: <Widget>[
            _picker(
              'CupertinoDatePicker.dateAndTime',
              'A real UIDatePicker in its wheels style on iOS. On macOS it is '
                  'an NSDatePicker, which is a stepper field rather than a '
                  'wheel — that is the Mac control, and showing an iPhone '
                  'wheel in a Mac window is the thing a faithful port gets '
                  'wrong. Selected: $_dateTime',
              () => CupertinoDatePicker(
                initialDateTime: _dateTime,
                onDateTimeChanged: (DateTime value) => setState(() => _dateTime = value),
              ),
            ),
            _picker(
              'CupertinoDatePicker.date',
              'minimumYear and maximumYear fold into UIDatePicker\'s date '
                  'range. Selected: $_date',
              () => CupertinoDatePicker(
                mode: CupertinoDatePickerMode.date,
                initialDateTime: _date,
                minimumYear: 2020,
                maximumYear: 2030,
                onDateTimeChanged: (DateTime value) => setState(() => _date = value),
              ),
            ),
            _picker(
              'CupertinoDatePicker.time',
              'use24hFormat has to agree with the system clock setting: '
                  'UIDatePicker takes the format from the user and cannot be '
                  'told otherwise, so a picker that disagrees keeps the '
                  'painter. Selected: ${_time.hour}:'
                  '${_time.minute.toString().padLeft(2, '0')}',
              () => CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                initialDateTime: _time,
                use24hFormat: MediaQuery.of(context).alwaysUse24HourFormat,
                onDateTimeChanged: (DateTime value) => setState(() => _time = value),
              ),
            ),
            _picker(
              'CupertinoTimerPicker.hm',
              'UIDatePicker.countDownTimer has an hour wheel and a minute '
                  'wheel and no seconds wheel, so only the hm mode maps; hms '
                  'and ms keep upstream\'s columns. AppKit has no countdown '
                  'picker at all. Selected: $_countdown',
              () => CupertinoTimerPicker(
                mode: CupertinoTimerPickerMode.hm,
                initialTimerDuration: _countdown,
                onTimerDurationChanged: (Duration value) =>
                    setState(() => _countdown = value),
              ),
            ),
            _picker(
              'CupertinoTimerPicker.hms',
              'UIDatePicker.countDownTimer has no seconds wheel, so this one '
                  'keeps upstream\'s columns.',
              () => CupertinoTimerPicker(
                initialTimerDuration: _countdown,
                onTimerDurationChanged: (Duration value) =>
                    setState(() => _countdown = value),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
