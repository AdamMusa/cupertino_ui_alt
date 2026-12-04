// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';

void main() => runApp(const ExampleApp());

/// Shows each native-backed control beside the Flutter-painted one it replaces,
/// so the two can be compared directly on a device.
class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  Brightness _brightness = Brightness.light;

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'cupertino_ui_alt',
      theme: CupertinoThemeData(brightness: _brightness),
      home: GalleryPage(
        brightness: _brightness,
        onBrightnessChanged: (Brightness value) => setState(() => _brightness = value),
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
  bool _thumbIconSwitch = true;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Text('cupertino_ui_alt')),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: <Widget>[
            const _BackendBanner(),
            _SettingsSection(
              brightness: widget.brightness,
              onBrightnessChanged: widget.onBrightnessChanged,
            ),
            _ComparisonSection(
              title: 'CupertinoSwitch',
              footer:
                  'The native row embeds a real UISwitch on iOS and a real '
                  'NSSwitch on macOS. The Dart row is what package:cupertino_ui '
                  'paints. Both rows lay out identically.',
              rows: <_ComparisonRow>[
                _ComparisonRow(
                  label: 'Default',
                  build: (BuildContext context) => CupertinoSwitch(
                    value: _plainSwitch,
                    onChanged: (bool value) => setState(() => _plainSwitch = value),
                  ),
                ),
                _ComparisonRow(
                  label: 'activeTrackColor',
                  build: (BuildContext context) => CupertinoSwitch(
                    value: _tintedSwitch,
                    activeTrackColor: CupertinoColors.systemPurple,
                    onChanged: (bool value) => setState(() => _tintedSwitch = value),
                  ),
                ),
                _ComparisonRow(
                  label: 'Disabled',
                  build: (BuildContext context) =>
                      CupertinoSwitch(value: _disabledSwitch, onChanged: null),
                ),
                _ComparisonRow(
                  label: 'thumbIcon set',
                  note:
                      'No UISwitch equivalent, so this one stays '
                      'Flutter-painted even in the native column.',
                  build: (BuildContext context) => CupertinoSwitch(
                    value: _thumbIconSwitch,
                    thumbIcon: const WidgetStatePropertyAll<Icon?>(
                      Icon(CupertinoIcons.check_mark),
                    ),
                    onChanged: (bool value) => setState(() => _thumbIconSwitch = value),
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

class _ComparisonRow {
  const _ComparisonRow({required this.label, required this.build, this.note});

  final String label;
  final _RowBuilder build;
  final String? note;
}

/// Renders each row twice: once with the native backend left to its default,
/// once pinned to the Flutter-painted implementation.
class _ComparisonSection extends StatelessWidget {
  const _ComparisonSection({required this.title, required this.rows, this.footer});

  final String title;
  final List<_ComparisonRow> rows;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return CupertinoListSection.insetGrouped(
      header: Text(title),
      footer: footer == null ? null : Text(footer!),
      children: <Widget>[
        const CupertinoListTile.notched(
          title: Text(
            'Variant',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          trailing: SizedBox(
            width: 160,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: <Widget>[Text('native'), Text('dart')],
            ),
          ),
        ),
        for (final _ComparisonRow row in rows)
          CupertinoListTile.notched(
            title: Text(row.label),
            subtitle: row.note == null ? null : Text(row.note!),
            trailing: SizedBox(
              width: 160,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: <Widget>[
                  Builder(builder: row.build),
                  CupertinoNativeRendering(
                    mode: CupertinoNativeRenderingMode.never,
                    child: Builder(builder: row.build),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
