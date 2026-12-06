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
    this.scrollController,
  });

  final Brightness brightness;
  final ValueChanged<Brightness> onBrightnessChanged;

  /// Drives the gallery's own list. Only the benchmark passes one, so that it
  /// can scroll the whole page from code; the app itself leaves it null and
  /// lets the list make its own.
  final ScrollController? scrollController;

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
  int _segment = 1;
  int _borderedSegment = 0;
  final TextEditingController _text = TextEditingController(text: 'Native field');
  final TextEditingController _password = TextEditingController();
  final TextEditingController _search = TextEditingController();
  final TextEditingController _tintedSearch = TextEditingController();
  String _lastAnswer = 'none yet';
  String _lastCombo = 'none yet';
  double _stepper = 4;
  int _page = 1;
  Color _wellColor = const Color(0xFF34C759);
  int _popUpIndex = 1;
  final TextEditingController _searchBar = TextEditingController();
  int _scope = 0;
  String _lastPaste = 'nothing yet';
  String _lastToolbarItem = 'none yet';
  final TextEditingController _comboBox = TextEditingController(text: 'Helvetica');
  int _comboIndex = 1;
  List<String> _tokens = <String>['ada@example.com', 'grace@example.com'];
  String _clickedComponent = 'none yet';
  double _capacity = 62;
  String _lastHelp = 'none yet';
  bool _advancedOpen = false;
  double _glassSpacing = 0.0;
  int _scrubberIndex = 2;
  int _scrubberSymbol = 0;

  // The presenters. Each reports what came back so the row says what the
  // system actually did, which for these four is the whole point: there is no
  // composed form to compare against, so an empty row and a working row look
  // the same until the result is on screen.
  String _shared = 'nothing yet';
  Color _picked = CupertinoColors.systemBlue;
  CupertinoColorPickerHandle? _colorPicker;
  CupertinoFontSelection? _font;
  CupertinoFontPickerHandle? _fontPicker;
  String _filePicked = 'nothing yet';

  // The framework views. The web view and the map view are embedded, so what
  // they report is the only way to tell a live one from a placeholder that
  // happens to be the right size; the photo picker is a presenter like the
  // four above it.
  final CupertinoWebViewController _web = CupertinoWebViewController();
  String _webStatus = 'not loaded yet';
  double _webProgress = 0;
  CupertinoMapType _mapType = CupertinoMapType.standard;
  String _tappedPin = 'none yet';
  String _photoPicked = 'nothing yet';

  // The editing model. A multiline field is a different system control behind
  // the same upstream API, so the interesting thing about this row is that
  // there is nothing special about it: it is a CupertinoTextField with a
  // maxLines.
  final TextEditingController _notes = TextEditingController(
    text: 'A real UITextView on iOS and a real NSTextView on macOS.\n'
        'Same CupertinoTextField, two system controls.',
  );
  final TextEditingController _comment = TextEditingController();
  DateTime? _day = DateTime.now();

  /// Rows for the pop-up and pull-down buttons. No callbacks: a pop-up
  /// button reports the chosen row through `onSelected`, which is the whole
  /// point of it.
  static const List<CupertinoNativeMenuItem> _popUpItems = <CupertinoNativeMenuItem>[
    CupertinoNativeMenuItem(title: 'Name', symbol: 'textformat'),
    CupertinoNativeMenuItem(title: 'Date Modified', symbol: 'calendar'),
    CupertinoNativeMenuItem(title: 'Size', symbol: 'doc'),
  ];

  /// The same rows for both combo buttons, so the two styles differ only in
  /// how they present them.
  late final List<CupertinoNativeMenuItem> _comboItems = <CupertinoNativeMenuItem>[
    CupertinoNativeMenuItem(
      title: 'Save As\u2026',
      symbol: 'square.and.arrow.down',
      onPressed: () => setState(() => _lastCombo = 'Save As'),
    ),
    CupertinoNativeMenuItem(
      title: 'Export\u2026',
      subtitle: 'PDF, PNG or SVG',
      symbol: 'arrow.up.doc',
      onPressed: () => setState(() => _lastCombo = 'Export'),
    ),
    const CupertinoNativeMenuItem.separator(),
    CupertinoNativeMenuItem(
      title: 'Discard Changes',
      symbol: 'trash',
      destructive: true,
      onPressed: () => setState(() => _lastCombo = 'Discard'),
    ),
  ];
  final MenuController _menu = MenuController();

  @override
  void dispose() {
    _text.dispose();
    _password.dispose();
    _search.dispose();
    _tintedSearch.dispose();
    _searchBar.dispose();
    _comboBox.dispose();
    _notes.dispose();
    _comment.dispose();
    // A panel this page opened is this page's to close: NSColorPanel and
    // NSFontPanel are the application's, so one left open outlives the widget
    // that opened it and would go on reporting to a dead callback.
    _colorPicker?.dismiss();
    _fontPicker?.dismiss();
    super.dispose();
  }

  Future<void> _showAlert(BuildContext context) async {
    final String? answer = await showCupertinoDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) => CupertinoAlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('This cannot be undone.'),
        actions: <CupertinoDialogAction>[
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(context, 'Keep'),
            child: const Text('Keep editing'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, 'Discard'),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (mounted) {
      setState(() => _lastAnswer = answer ?? 'dismissed');
    }
  }

  Future<void> _showActionSheet(BuildContext context) async {
    final String? answer = await showCupertinoModalPopup<String>(
      context: context,
      builder: (BuildContext context) => CupertinoActionSheet(
        title: const Text('Export'),
        message: const Text('Pick a format.'),
        actions: <CupertinoActionSheetAction>[
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context, 'PDF'),
            child: const Text('PDF'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context, 'PNG'),
            child: const Text('PNG'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (mounted) {
      setState(() => _lastAnswer = answer ?? 'dismissed');
    }
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        leading: _DrawerButton(),
        middle: Text('cupertino_ui_alt'),
      ),
      child: SafeArea(
        child: ListView(
          controller: widget.scrollController,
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
                  'appearance. The tinted one is the exception, and the '
                  'clearest case of a fallback that depends on the platform: '
                  'UISwitch has onTintColor, NSSwitch draws in the system '
                  'accent colour and takes no colour at all, so on a Mac that '
                  'row is Flutter-painted and keeps its purple.',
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
              title: 'Segmented controls',
              footer:
                  'A real UISegmentedControl on iOS and a real '
                  'NSSegmentedControl on macOS. The size still comes from '
                  "upstream's own render object — it measures every segment "
                  'and takes the widest — which is laid out and not painted, '
                  'so nothing on screen moves. AppKit still draws the '
                  'bordered look CupertinoSegmentedControl is named for; iOS '
                  '13 removed it from the system control, so there it is the '
                  'current one.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Sliding',
                  wide: true,
                  build: (BuildContext context) => CupertinoSlidingSegmentedControl<int>(
                    groupValue: _segment,
                    onValueChanged: (int? value) => setState(() => _segment = value ?? _segment),
                    children: const <int, Widget>{
                      0: Text('Day'),
                      1: Text('Week'),
                      2: Text('Month'),
                    },
                  ),
                ),
                _ShowcaseRow(
                  label: 'Symbols',
                  wide: true,
                  build: (BuildContext context) => CupertinoSlidingSegmentedControl<int>(
                    groupValue: _segment.clamp(0, 2),
                    onValueChanged: (int? value) => setState(() => _segment = value ?? _segment),
                    children: const <int, Widget>{
                      0: Icon(CupertinoIcons.list_bullet),
                      1: Icon(CupertinoIcons.square_grid_2x2),
                      2: Icon(CupertinoIcons.map),
                    },
                  ),
                ),
                _ShowcaseRow(
                  label: 'Bordered',
                  wide: true,
                  build: (BuildContext context) => CupertinoSegmentedControl<int>(
                    groupValue: _borderedSegment,
                    onValueChanged: (int value) => setState(() => _borderedSegment = value),
                    children: const <int, Widget>{0: Text('One'), 1: Text('Two')},
                  ),
                ),
              ],
            ),
            // The one place in this app with a bar above the keyboard. On
            // iOS it is a real UIToolbar set as the focused UITextField's
            // inputAccessoryView, which is why it moves with the keyboard in
            // the keyboard's own curve rather than a frame behind it. The
            // field with inputFormatters below keeps upstream's painted
            // implementation and gets the composed bar instead -- same items,
            // same presses, positioned above the keyboard by Flutter.
            CupertinoKeyboardAccessory(
              items: <CupertinoToolbarItem>[
                CupertinoToolbarItem(
                  icon: CupertinoIcons.chevron_up,
                  onPressed: () => FocusManager.instance.primaryFocus?.previousFocus(),
                ),
                CupertinoToolbarItem(
                  icon: CupertinoIcons.chevron_down,
                  onPressed: () => FocusManager.instance.primaryFocus?.nextFocus(),
                ),
                const CupertinoToolbarItem.flexibleSpace(),
                CupertinoToolbarItem(
                  label: 'Done',
                  style: CupertinoToolbarItemStyle.done,
                  onPressed: () => FocusManager.instance.primaryFocus?.unfocus(),
                ),
              ],
              child: _ShowcaseSection(
                  title: 'Text fields',
                  footer:
                      'A real UITextField on iOS and a real NSTextField on macOS. '
                      'The system field owns the caret, the selection, the edit '
                      'menu, dictation and the password manager\'s AutoFill sheet; '
                      'the TextEditingController and the FocusNode stay exactly '
                      'what they are upstream. A field with inputFormatters keeps '
                      "upstream's EditableText, because UITextField accepts or "
                      'rejects an edit synchronously and nothing can run Dart '
                      'there. The bar above the keyboard is this section\'s '
                      'CupertinoKeyboardAccessory: a real UIToolbar set as the '
                      'focused field\'s inputAccessoryView, which is why it moves '
                      'in the keyboard\'s own animation rather than a frame '
                      'behind it. Previous and Next work because the FocusNode of '
                      'a native field is in the focus tree.',
                  rows: <_ShowcaseRow>[
                    _ShowcaseRow(
                      label: 'Rounded',
                      wide: true,
                      build: (BuildContext context) => CupertinoTextField(
                        controller: _text,
                        placeholder: 'Name',
                        clearButtonMode: OverlayVisibilityMode.editing,
                        autofillHints: const <String>[AutofillHints.name],
                      ),
                    ),
                    _ShowcaseRow(
                      label: 'Password',
                      note: 'textContentType is what offers the AutoFill sheet.',
                      wide: true,
                      build: (BuildContext context) => CupertinoTextField(
                        controller: _password,
                        placeholder: 'Password',
                        obscureText: true,
                        autofillHints: const <String>[AutofillHints.password],
                      ),
                    ),
                    _ShowcaseRow(
                      label: 'Search',
                      note: 'UISearchTextField / NSSearchField.',
                      wide: true,
                      build: (BuildContext context) =>
                          CupertinoSearchTextField(controller: _search),
                    ),
                    _ShowcaseRow(
                      label: 'Search, tinted',
                      note: 'Painted. A system search field draws its own box and '
                          'reads no colour of yours, so a backgroundColor keeps '
                          'the Flutter painter rather than being dropped.',
                      wide: true,
                      build: (BuildContext context) => CupertinoSearchTextField(
                        controller: _tintedSearch,
                        backgroundColor: CupertinoColors.systemYellow.withValues(alpha: 0.35),
                      ),
                    ),
                  ],
                ),
            ),
            _ShowcaseSection(
              title: 'Beyond cupertino_ui',
              footer:
                  'Four controls the Cupertino widget set has no name for. '
                  'The stepper and the colour well are on both platforms; the '
                  'page control is iOS only, because a Mac does not page '
                  'through content with dots and AppKit has no control to '
                  'embed. The pop-up button is the one place UIKit will hand '
                  'this package a system menu: a menu cannot be popped at a '
                  'rectangle, which is why CupertinoMenuAnchor stays painted '
                  'on iOS, but a UIButton with showsMenuAsPrimaryAction '
                  'presents a genuine UIMenu.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Stepper',
                  note: 'UIStepper / NSStepper. Value: ${_stepper.toInt()}',
                  build: (BuildContext context) => CupertinoStepper(
                    value: _stepper,
                    min: 0,
                    max: 10,
                    onChanged: (double value) => setState(() => _stepper = value),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Page control',
                  note:
                      'UIPageControl. Page ${_page + 1} of 5. The dots are '
                      'tinted here because UIKit\u2019s own defaults are '
                      'white \u2014 a page control is meant to sit over '
                      'content, not on a white row.',
                  build: (BuildContext context) => CupertinoPageControl(
                    count: 5,
                    page: _page,
                    dotColor: CupertinoColors.systemGrey3.resolveFrom(context),
                    currentDotColor: CupertinoColors.activeBlue.resolveFrom(context),
                    onPageChanged: (int page) => setState(() => _page = page),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Colour well',
                  note: 'UIColorWell / NSColorWell opens the system picker.',
                  build: (BuildContext context) => CupertinoColorWell(
                    color: _wellColor,
                    title: 'Accent',
                    onChanged: (Color color) => setState(() => _wellColor = color),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Pop-up button',
                  note: 'NSPopUpButton / UIButton + UIMenu.',
                  build: (BuildContext context) => CupertinoPopUpButton(
                    items: _popUpItems,
                    selectedIndex: _popUpIndex,
                    onSelected: (int index) => setState(() => _popUpIndex = index),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Pull-down',
                  note: 'The same control under a fixed title.',
                  build: (BuildContext context) => CupertinoPopUpButton(
                    title: 'Sort',
                    icon: CupertinoIcons.sort_down,
                    pullsDown: true,
                    items: _popUpItems,
                    onSelected: (int index) => setState(() => _popUpIndex = index),
                  ),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'Bars and views',
              footer:
                  'Four more iOS classes with no cupertino_ui widget. A '
                  'UISearchBar is the whole bar — field, cancel button and '
                  'scope bar — where CupertinoSearchTextField is the field '
                  'alone. UIToolbar holds real UIBarButtonItems. The last two '
                  'are the first controls here that need a system newer than '
                  'the plugin floor: UIPasteControl is iOS 16 and '
                  'UIContentUnavailableView is iOS 17, so '
                  'CupertinoNativeControl now carries a minimumIOS beside its '
                  'minimumMacOS and the same gate answers for both. Tapping '
                  'the paste button is itself the consent, so the paste '
                  'arrives with no "Allow Paste?" banner — which is the one '
                  'thing its fallback cannot do.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Search bar',
                  note: 'Scope: ${_scope == 0 ? 'All' : 'Titles'}',
                  wide: true,
                  build: (BuildContext context) => CupertinoSearchBar(
                    controller: _searchBar,
                    placeholder: 'Search',
                    showsCancelButton: true,
                    showsScopeBar: true,
                    scopeTitles: const <String>['All', 'Titles'],
                    selectedScopeIndex: _scope,
                    onScopeChanged: (int index) => setState(() => _scope = index),
                    onChanged: (String _) => setState(() {}),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Toolbar',
                  note: 'Last item: $_lastToolbarItem',
                  wide: true,
                  build: (BuildContext context) => CupertinoToolbar(
                    items: <CupertinoToolbarItem>[
                      CupertinoToolbarItem(
                        icon: CupertinoIcons.share,
                        onPressed: () => setState(() => _lastToolbarItem = 'Share'),
                      ),
                      const CupertinoToolbarItem.flexibleSpace(),
                      CupertinoToolbarItem(
                        icon: CupertinoIcons.trash,
                        onPressed: () => setState(() => _lastToolbarItem = 'Delete'),
                      ),
                      const CupertinoToolbarItem.flexibleSpace(),
                      CupertinoToolbarItem(
                        label: 'Done',
                        style: CupertinoToolbarItemStyle.done,
                        onPressed: () => setState(() => _lastToolbarItem = 'Done'),
                      ),
                    ],
                  ),
                ),
                _ShowcaseRow(
                  label: 'Paste button',
                  note: 'Last paste: $_lastPaste',
                  build: (BuildContext context) => CupertinoPasteButton(
                    onPasted: (List<String> text) => setState(() {
                      _lastPaste = text.isEmpty ? 'nothing textual' : text.join(', ');
                    }),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Content unavailable',
                  note: 'The system\'s own empty state, iOS 17 and later.',
                  wide: true,
                  build: (BuildContext context) => SizedBox(
                    height: 220,
                    child: CupertinoContentUnavailableView(
                      icon: CupertinoIcons.tray,
                      text: 'No Drafts',
                      secondaryText: 'Drafts you save appear here.',
                      actionLabel: 'New Draft',
                      onAction: () => setState(() => _lastToolbarItem = 'New Draft'),
                    ),
                  ),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'The presenters',
              footer:
                  'These four are presented rather than embedded, and none of '
                  'them has a composed form to fall back on — which is the '
                  'opposite of every other row in this app. A share sheet is '
                  "the system's list of what the user has installed that can "
                  'take this content; a package cannot know it. A file picker '
                  'reaches outside the sandbox, which only the system can '
                  'authorise. So where there is no system interface these do '
                  'nothing and answer null, and that is distinct from the '
                  'user cancelling. The two panels stream: NSColorPanel and '
                  'NSFontPanel are one shared, modeless window each for the '
                  'whole application, so they report every change until they '
                  'close and hand back a handle rather than a result.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Share sheet',
                  note: 'UIActivityViewController / NSSharingServicePicker. '
                      'Last: $_shared',
                  build: (BuildContext context) => CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () async {
                      final CupertinoShareResult? result = await CupertinoShareSheet.show(
                        context,
                        items: <CupertinoShareItem>[
                          const CupertinoShareItem.text('From cupertino_ui_alt'),
                          CupertinoShareItem.link(Uri.parse('https://pub.dev/packages/cupertino_ui')),
                        ],
                        subject: 'A real share sheet',
                      );
                      if (!context.mounted) {
                        return;
                      }
                      setState(() {
                        // Three outcomes, and the row shows which: no system
                        // sheet at all, a sheet the user walked away from, and
                        // a share that happened.
                        _shared = switch (result) {
                          null => 'no system sheet here',
                          CupertinoShareResult(completed: false) => 'dismissed',
                          CupertinoShareResult(:final String? activityType) =>
                            activityType ?? 'shared',
                        };
                      });
                    },
                    child: const Text('Share'),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Colour picker',
                  note: 'UIColorPickerViewController / NSColorPanel. Streams '
                      'every colour, not just the last.',
                  build: (BuildContext context) => CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      _colorPicker?.dismiss();
                      _colorPicker = CupertinoColorPicker.show(
                        context,
                        initialColor: _picked,
                        title: 'Pick a colour',
                        onChanged: (Color color) => setState(() => _picked = color),
                        onClosed: () => setState(() => _colorPicker = null),
                      );
                      setState(() {});
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: _picked,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: CupertinoColors.separator.resolveFrom(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(_colorPicker == null ? 'Pick' : 'Close'),
                      ],
                    ),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Font picker',
                  note: 'UIFontPickerViewController / NSFontPanel. '
                      '${_font?.familyName ?? 'no font chosen'}'
                      '${_font?.size == null ? '' : ' at ${_font!.size!.round()}pt'}',
                  build: (BuildContext context) => CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      _fontPicker?.dismiss();
                      _fontPicker = CupertinoFontPicker.show(
                        context,
                        initialFont: _font,
                        onChanged: (CupertinoFontSelection font) =>
                            setState(() => _font = font),
                        onClosed: () => setState(() => _fontPicker = null),
                      );
                      setState(() {});
                    },
                    child: Text(
                      _fontPicker == null ? 'Pick' : 'Close',
                      // The point of the picker, shown rather than described:
                      // the family it came back with is what TextStyle takes.
                      style: _font?.toTextStyle(),
                    ),
                  ),
                ),
                _ShowcaseRow(
                  label: 'File picker',
                  note: 'UIDocumentPickerViewController / NSOpenPanel. '
                      'Last: $_filePicked',
                  build: (BuildContext context) => CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () async {
                      final List<String>? paths = await CupertinoFilePicker.openFiles(
                        context,
                        allowsMultiple: true,
                        allowedExtensions: const <String>['png', 'jpg', 'pdf', 'txt'],
                      );
                      if (!context.mounted) {
                        return;
                      }
                      setState(() {
                        // Null and empty are different answers, and this is
                        // the row that proves it: null means there was no
                        // picker, empty means the user closed one.
                        _filePicked = switch (paths) {
                          null => 'no system picker here',
                          <String>[] => 'cancelled',
                          final List<String> chosen => chosen
                              .map((String p) => p.split('/').last)
                              .join(', '),
                        };
                      });
                    },
                    child: const Text('Choose files'),
                  ),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'The editing model',
              footer:
                  'A CupertinoTextField with a maxLines that is not 1 is a '
                  'real UITextView on iOS and a real NSTextView in an '
                  'NSScrollView on macOS — the same upstream API, a different '
                  'system control behind it, and no code change to ask for '
                  'it. The system view owns the caret, the selection, the '
                  'edit menu and dictation, exactly as the single-line field '
                  'does. The placeholder is the one part drawn by this '
                  'package: neither UITextView nor NSTextView has one, so it '
                  'is a label pinned where the first glyph goes. '
                  'CupertinoCalendarView is UICalendarView on iOS 16 and up, '
                  'and NSDatePicker in its calendar style on macOS — a '
                  'counterpart rather than an equivalent, with a painted '
                  'month grid everywhere else.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Multiline',
                  note: 'maxLines: 4. A UITextView / NSTextView.',
                  wide: true,
                  build: (BuildContext context) => CupertinoTextField(
                    controller: _notes,
                    maxLines: 4,
                  ),
                ),
                _ShowcaseRow(
                  label: 'Growing',
                  note: 'maxLines: null, minLines: 2 — the box grows with the '
                      'text rather than scrolling.',
                  wide: true,
                  build: (BuildContext context) => CupertinoTextField(
                    controller: _comment,
                    placeholder: 'Write a comment...',
                    maxLines: null,
                    minLines: 2,
                  ),
                ),
                _ShowcaseRow(
                  label: 'Calendar',
                  note: 'Picked: ${_day == null ? 'nothing' : '${_day!.year}-'
                      '${_day!.month.toString().padLeft(2, '0')}-'
                      '${_day!.day.toString().padLeft(2, '0')}'}',
                  wide: true,
                  build: (BuildContext context) => Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: CupertinoCalendarView(
                      selected: _day,
                      onSelected: (DateTime? day) => setState(() => _day = day),
                    ),
                  ),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'The framework views',
              footer:
                  'A real WKWebView, a real MKMapView and a real '
                  'PHPickerViewController. These three bring a whole Apple '
                  'framework with them rather than a control, and none of them '
                  'has a composed form: a painted web page is not a thing '
                  'that can exist, so off iOS and macOS the two embedded ones '
                  'say so in the box and the picker answers null. They also '
                  'have no intrinsic size, so the box is whatever you give '
                  'them — both assert in an unbounded one rather than laying '
                  'out at zero and looking broken. For anything past this '
                  'scope, use webview_flutter, the maps plugins or '
                  'image_picker; these exist so an app already on this '
                  'package can drop a page or a map in without taking another '
                  'dependency, not to compete with them.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Web view',
                  note: 'WKWebView. $_webStatus '
                      '(${(_webProgress * 100).round()}%)',
                  wide: true,
                  build: (BuildContext context) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // An explicit height, because a wide row is a Column in
                      // a scroll view and so hands down an unbounded one.
                      SizedBox(
                        height: 220,
                        child: CupertinoWebView(
                          url: Uri.parse('https://flutter.dev/'),
                          controller: _web,
                          allowsBackForwardGestures: true,
                          onProgress: (double progress) {
                            setState(() => _webProgress = progress);
                          },
                          onNavigationFinished: (String url, String? title) {
                            setState(() => _webStatus = title ?? url);
                          },
                          onNavigationFailed: (String url, String description) {
                            setState(() => _webStatus = 'failed: $description');
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            // goBack answers false where there was nowhere to
                            // go, which is a real answer and not an error.
                            onPressed: () => _web.goBack(),
                            child: const Icon(CupertinoIcons.back),
                          ),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: () => _web.goForward(),
                            child: const Icon(CupertinoIcons.forward),
                          ),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: () => _web.reload(),
                            child: const Icon(CupertinoIcons.refresh),
                          ),
                          const Spacer(),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: () async {
                              // isAttached is the gate this needs:
                              // evaluateJavaScript throws rather than
                              // answering null when there is no page, because
                              // null is already what a script evaluating to
                              // nothing returns.
                              if (!_web.isAttached) {
                                setState(() => _webStatus = 'no web view to run it in');
                                return;
                              }
                              final String? title = await _web.evaluateJavaScript(
                                'document.title',
                              );
                              setState(() => _webStatus = title ?? 'no title');
                            },
                            child: const Text('Read title'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _ShowcaseRow(
                  label: 'Map view',
                  note: 'MKMapView. Tapped: $_tappedPin',
                  wide: true,
                  build: (BuildContext context) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SizedBox(
                        height: 220,
                        child: CupertinoMapView(
                          region: const CupertinoMapRegion(
                            center: CupertinoMapCoordinate(
                              latitude: 37.3349,
                              longitude: -122.0090,
                            ),
                            latitudeSpan: 0.02,
                            longitudeSpan: 0.02,
                          ),
                          mapType: _mapType,
                          annotations: const <CupertinoMapAnnotation>[
                            CupertinoMapAnnotation(
                              id: 'park',
                              coordinate: CupertinoMapCoordinate(
                                latitude: 37.3349,
                                longitude: -122.0090,
                              ),
                              title: 'Apple Park',
                              subtitle: 'One Apple Park Way',
                            ),
                            CupertinoMapAnnotation(
                              id: 'infinite',
                              coordinate: CupertinoMapCoordinate(
                                latitude: 37.3318,
                                longitude: -122.0312,
                              ),
                              title: 'Infinite Loop',
                            ),
                          ],
                          onAnnotationTapped: (String id) {
                            setState(() => _tappedPin = id);
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      CupertinoSlidingSegmentedControl<CupertinoMapType>(
                        groupValue: _mapType,
                        onValueChanged: (CupertinoMapType? type) {
                          setState(() => _mapType = type ?? _mapType);
                        },
                        children: const <CupertinoMapType, Widget>{
                          CupertinoMapType.standard: Text('Standard'),
                          CupertinoMapType.satellite: Text('Satellite'),
                          CupertinoMapType.hybrid: Text('Hybrid'),
                        },
                      ),
                    ],
                  ),
                ),
                _ShowcaseRow(
                  label: 'Photo picker',
                  note: 'PHPickerViewController. Last: $_photoPicked',
                  build: (BuildContext context) => CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () async {
                      final List<String>? paths = await CupertinoPhotoPicker.pick(
                        context,
                        selectionLimit: 3,
                        filters: const <CupertinoPhotoFilter>[CupertinoPhotoFilter.images],
                      );
                      if (!context.mounted) {
                        return;
                      }
                      setState(() {
                        // The same three-way answer the file picker row makes:
                        // null is "there was no picker", empty is "the user
                        // closed one".
                        _photoPicked = switch (paths) {
                          null => 'no system picker here',
                          <String>[] => 'cancelled',
                          final List<String> chosen => chosen
                              .map((String p) => p.split('/').last)
                              .join(', '),
                        };
                      });
                    },
                    child: const Text('Choose photos'),
                  ),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'AppKit controls',
              footer:
                  'Four AppKit controls UIKit has no answer to at all, so on '
                  'iOS every one of these is the composed form rather than a '
                  'fallback from a failed attempt. A combo box is a text '
                  'field that is also a list, and the user may type a value '
                  'the list has never held. A token field turns text into '
                  'discrete objects: on a Mac the arrow keys walk between '
                  'them and Delete removes a whole one, which chips in a Wrap '
                  'cannot do and the widget says so. NSPathControl draws the '
                  "Finder's own icons and truncates out of the middle, "
                  'neither of which Flutter can ask for. NSLevelIndicator is '
                  'four indicators behind one class, and the capacity styles '
                  'colour themselves at the warning and critical thresholds '
                  'in system colours a caller does not choose.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Combo box',
                  note: 'NSComboBox. Typed or chosen: '
                      '${_comboIndex < 0 ? 'typed' : 'row $_comboIndex'}',
                  wide: true,
                  build: (BuildContext context) => CupertinoComboBox(
                    controller: _comboBox,
                    items: const <String>['Courier', 'Helvetica', 'Menlo', 'Times'],
                    selectedIndex: _comboIndex,
                    completes: true,
                    placeholder: 'Font',
                    // A typed value has no selection: that is the widget's
                    // contract, kept here rather than in the control.
                    onChanged: (String _) => setState(() => _comboIndex = -1),
                    onSelected: (int index) => setState(() => _comboIndex = index),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Token field',
                  note: '${_tokens.length} tokens. Type a comma to commit one.',
                  wide: true,
                  build: (BuildContext context) => CupertinoTokenField(
                    tokens: _tokens,
                    completions: const <String>[
                      'ada@example.com',
                      'alan@example.com',
                      'grace@example.com',
                    ],
                    onChanged: (List<String> tokens) => setState(() => _tokens = tokens),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Path control',
                  note: 'Last clicked: $_clickedComponent',
                  wide: true,
                  build: (BuildContext context) => CupertinoPathControl(
                    path: '/System/Library/CoreServices',
                    onClicked: (int index, String path) =>
                        setState(() => _clickedComponent = path),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Level indicator',
                  note: 'Capacity: ${_capacity.round()} of 100. Drag it.',
                  wide: true,
                  build: (BuildContext context) => CupertinoLevelIndicator(
                    style: CupertinoLevelIndicatorStyle.continuousCapacity,
                    value: _capacity,
                    max: 100,
                    warningValue: 70,
                    criticalValue: 90,
                    onChanged: (double value) => setState(() => _capacity = value),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Rating',
                  note: 'The same class, drawing stars.',
                  wide: true,
                  build: (BuildContext context) => const CupertinoLevelIndicator(
                    style: CupertinoLevelIndicatorStyle.rating,
                    value: 3,
                    max: 5,
                  ),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'Grouping box',
              footer:
                  'A real NSBox on macOS: AppKit draws the border, the title '
                  'band and the separator rule, and a System Settings pane is '
                  'built out of these. A platform view cannot be the parent of '
                  'a Flutter subtree, so the box is drawn behind what it holds '
                  'and the child is padded into the content area a real '
                  'subview would have been given — five points on each edge, '
                  'and seventeen at the top once there is a title, read from '
                  'the box rather than written down. UIKit has no counterpart '
                  'at all, so on iOS CupertinoBox paints the same geometry '
                  'itself.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Titled',
                  note: 'NSBoxPrimary, title on the top border.',
                  wide: true,
                  build: (BuildContext context) => const CupertinoBox(
                    title: 'Appearance',
                    child: Padding(
                      padding: EdgeInsets.all(8.0),
                      child: Text('Grouped controls go here.'),
                    ),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Untitled',
                  note: 'No title, so no band is reserved.',
                  wide: true,
                  build: (BuildContext context) => const CupertinoBox(
                    child: Padding(
                      padding: EdgeInsets.all(8.0),
                      child: Text('A plain group.'),
                    ),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Custom',
                  note: 'NSBoxCustom, drawn from fill, border and radius.',
                  wide: true,
                  build: (BuildContext context) => const CupertinoBox(
                    style: CupertinoBoxStyle.custom,
                    fillColor: CupertinoColors.systemFill,
                    borderColor: CupertinoColors.systemBlue,
                    borderWidth: 2.0,
                    cornerRadius: 10.0,
                    child: Padding(
                      padding: EdgeInsets.all(8.0),
                      child: Text('A custom box makes no title band.'),
                    ),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Separator',
                  note: 'NSBoxSeparator: one point, and it holds nothing.',
                  wide: true,
                  build: (BuildContext context) =>
                      const CupertinoBox(style: CupertinoBoxStyle.separator),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'Help and disclosure',
              footer:
                  'Two more bezel styles on a real NSButton, and the reason '
                  'neither needs a SwiftUI host: AppKit has no help-button '
                  'class and no disclosure class, only NSBezelStyleHelpButton '
                  'and NSBezelStyleDisclosure. Both ignore their title — '
                  'measured, each reports the same intrinsic size for a title '
                  'of 0, 1, 8 and 40 characters — so the string is an '
                  'accessibility label and the size is the system\'s: 24 '
                  'points for the help button, a flat 13 for the bare '
                  'chevron. The chevron turns under the click rather than a '
                  'frame later, because the button is a pushOnPushOff and '
                  'AppKit flips the state itself. UIKit has neither control, '
                  'so on iOS both are painted, in the direction a real '
                  'NSButton draws them.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Help',
                  note: 'Last press: $_lastHelp',
                  build: (BuildContext context) => CupertinoHelpButton(
                    semanticsLabel: 'Help with the showcase',
                    onPressed: () => setState(
                      () => _lastHelp = DateTime.now().toIso8601String().substring(11, 19),
                    ),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Disclosure',
                  note: _advancedOpen ? 'Open: the chevron points down.' : 'Closed.',
                  build: (BuildContext context) => CupertinoDisclosureButton(
                    expanded: _advancedOpen,
                    semanticsLabel: 'Advanced',
                    onChanged: (bool open) => setState(() => _advancedOpen = open),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Bezeled',
                  note: 'The same chevron inside a push button.',
                  build: (BuildContext context) => CupertinoDisclosureButton(
                    expanded: _advancedOpen,
                    style: CupertinoDisclosureButtonStyle.bezeled,
                    semanticsLabel: 'Advanced',
                    onChanged: (bool open) => setState(() => _advancedOpen = open),
                  ),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'Glass container',
              footer:
                  'A real UIGlassContainerEffect on iOS 26 and '
                  'NSGlassEffectContainerView on macOS 26: the class the '
                  'system groups its own floating controls with, so that '
                  'panels close together bridge into one shape instead of '
                  'overlapping as two lenses. The whole cluster is one '
                  'platform view, because the system only merges glass that '
                  'shares a native view tree and each platform view is its '
                  'own surface — so the panels are placed from measured '
                  'Flutter rects and the buttons are composited over them. '
                  'Drag the slider: spacing is the distance at which '
                  'neighbours begin to merge, and its default of zero is '
                  'AppKit\'s own, which still batches the panels into one '
                  'render pass while refusing to distort them. Below iOS 26 '
                  'and macOS 26 each child keeps a painted panel and loses '
                  'only the grouping.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Cluster',
                  note: 'spacing ${_glassSpacing.toStringAsFixed(0)}, '
                      'gap 8 — they merge once spacing passes the gap.',
                  build: (BuildContext context) => CupertinoGlassContainer(
                    spacing: _glassSpacing,
                    childSpacing: 8.0,
                    cornerRadius: 22.0,
                    panelPadding: const EdgeInsets.all(10.0),
                    children: <Widget>[
                      const Icon(CupertinoIcons.back, size: 22.0),
                      const Icon(CupertinoIcons.forward, size: 22.0),
                      const Icon(CupertinoIcons.refresh, size: 22.0),
                    ],
                  ),
                ),
                _ShowcaseRow(
                  label: 'Spacing',
                  note: 'The merge threshold, 0 to 40 points.',
                  build: (BuildContext context) => CupertinoSlider(
                    value: _glassSpacing,
                    max: 40.0,
                    onChanged: (double value) => setState(() => _glassSpacing = value),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Clear',
                  note: 'Glass with no colour of its own.',
                  build: (BuildContext context) => CupertinoGlassContainer(
                    spacing: 30.0,
                    childSpacing: 6.0,
                    cornerRadius: 18.0,
                    style: CupertinoGlassStyle.clear,
                    panelPadding: const EdgeInsets.all(8.0),
                    children: <Widget>[
                      const Text('One'),
                      const Text('Two'),
                    ],
                  ),
                ),
                _ShowcaseRow(
                  label: 'Stacked',
                  note: 'The same cluster running down instead of across.',
                  build: (BuildContext context) => CupertinoGlassContainer(
                    direction: Axis.vertical,
                    spacing: 24.0,
                    childSpacing: 4.0,
                    cornerRadius: 16.0,
                    panelPadding: const EdgeInsets.symmetric(
                      horizontal: 12.0,
                      vertical: 6.0,
                    ),
                    children: <Widget>[
                      const Icon(CupertinoIcons.plus, size: 18.0),
                      const Icon(CupertinoIcons.minus, size: 18.0),
                    ],
                  ),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'Scrubber',
              footer:
                  'A real NSScrubber on macOS: the row you flick through, '
                  'best known from the Touch Bar and perfectly usable in a '
                  'window. This is the only data-source-driven control in the '
                  'package, which is the shape that keeps NSTableView out of '
                  'it — the difference is that a scrubber item is one of '
                  'exactly two AppKit classes holding a string or an image, '
                  'where a table row is any view the caller writes, so the '
                  'items reduce to a struct and the control does not. Both '
                  'layouts are here: the flow layout gives every item a fixed '
                  'width and scrolls, the proportional one divides the row by '
                  'a visible count. Note that a fresh NSScrubber marks its '
                  'selection in no way at all — both selection styles are nil '
                  'out of the box — so CupertinoScrubber declares a default '
                  'of its own and says so. The default is the ring and not '
                  'the fill, because the fill is the Touch Bar\'s: a row '
                  'asking for roundedBackground and nothing else shows no '
                  'mark at all in a window, checked on screen. UIKit has no '
                  'counterpart, so iOS '
                  'and flutter test get the composed row, which has no arrow '
                  'buttons and no free-scrubbing mode.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  wide: true,
                  label: 'Flow',
                  note: 'Fixed 56-point items, 4-point gaps. '
                      'Picked: day $_scrubberIndex.',
                  build: (BuildContext context) => CupertinoScrubber(
                    items: const <CupertinoScrubberItem>[
                      CupertinoScrubberItem.text('Sun'),
                      CupertinoScrubberItem.text('Mon'),
                      CupertinoScrubberItem.text('Tue'),
                      CupertinoScrubberItem.text('Wed'),
                      CupertinoScrubberItem.text('Thu'),
                      CupertinoScrubberItem.text('Fri'),
                      CupertinoScrubberItem.text('Sat'),
                    ],
                    itemWidth: 56.0,
                    itemSpacing: 4.0,
                    selectedIndex: _scrubberIndex,
                    onSelectedIndexChanged: (int index) =>
                        setState(() => _scrubberIndex = index),
                  ),
                ),
                _ShowcaseRow(
                  wide: true,
                  label: 'Symbols',
                  note: 'SF Symbol items, five across a row that '
                      'divides itself by the count.',
                  build: (BuildContext context) => CupertinoScrubber(
                    items: const <CupertinoScrubberItem>[
                      CupertinoScrubberItem.symbol('sun.max'),
                      CupertinoScrubberItem.symbol('cloud'),
                      CupertinoScrubberItem.symbol('cloud.rain'),
                      CupertinoScrubberItem.symbol('snowflake'),
                      CupertinoScrubberItem.symbol('wind'),
                    ],
                    layout: CupertinoScrubberLayout.proportional,
                    visibleItems: 5,
                    selectedIndex: _scrubberSymbol,
                    onSelectedIndexChanged: (int index) =>
                        setState(() => _scrubberSymbol = index),
                  ),
                ),
                _ShowcaseRow(
                  wide: true,
                  label: 'Free',
                  note: 'The row scrolls under the pointer, with the '
                      'selection held at the centre and the arrow buttons on.',
                  build: (BuildContext context) => CupertinoScrubber(
                    items: const <CupertinoScrubberItem>[
                      CupertinoScrubberItem.text('1'),
                      CupertinoScrubberItem.text('2'),
                      CupertinoScrubberItem.text('3'),
                      CupertinoScrubberItem.text('4'),
                      CupertinoScrubberItem.text('5'),
                      CupertinoScrubberItem.text('6'),
                      CupertinoScrubberItem.text('7'),
                      CupertinoScrubberItem.text('8'),
                      CupertinoScrubberItem.text('9'),
                      CupertinoScrubberItem.text('10'),
                      CupertinoScrubberItem.text('11'),
                      CupertinoScrubberItem.text('12'),
                    ],
                    itemWidth: 36.0,
                    mode: CupertinoScrubberMode.free,
                    itemAlignment: CupertinoScrubberItemAlignment.center,
                    showsArrowButtons: true,
                    showsAdditionalContentIndicators: true,
                    selectedIndex: _scrubberIndex,
                    onSelectedIndexChanged: (int index) =>
                        setState(() => _scrubberIndex = index),
                  ),
                ),
                _ShowcaseRow(
                  wide: true,
                  label: 'Tall',
                  note: 'The 30 points NSScrubber reports is advice, not a '
                      'constraint: this one is 56 and lays its items out to '
                      'match.',
                  build: (BuildContext context) => CupertinoScrubber(
                    items: const <CupertinoScrubberItem>[
                      CupertinoScrubberItem.symbol('square.grid.2x2'),
                      CupertinoScrubberItem.symbol('list.bullet'),
                      CupertinoScrubberItem.symbol('rectangle.grid.1x2'),
                    ],
                    itemWidth: 72.0,
                    itemHeight: 56.0,
                    itemSpacing: 8.0,
                    selectedIndex: 1,
                    onSelectedIndexChanged: (int _) {},
                  ),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'Combo button',
              footer:
                  'A real NSComboButton on macOS 13 and later: AppKit draws '
                  'the divider, the chevron segment and the pressed state of '
                  'each half, and runs its own menu. There is no UIKit split '
                  'button at all — a UIButton can hold a UIMenu, but '
                  'showsMenuAsPrimaryAction is all-or-nothing, so setting it '
                  'means the primary action never fires. On iOS, and on macOS '
                  '11 and 12, CupertinoComboButton composes the two halves '
                  'itself and says so in its doc comment rather than quietly '
                  'presenting a menu-only button.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Split',
                  note: 'Last choice: $_lastCombo',
                  build: (BuildContext context) => CupertinoComboButton(
                    title: 'Save',
                    icon: CupertinoIcons.cloud_download,
                    onPressed: () => setState(() => _lastCombo = 'Save'),
                    items: _comboItems,
                  ),
                ),
                _ShowcaseRow(
                  label: 'Unified',
                  note: 'The whole button opens the menu.',
                  build: (BuildContext context) => CupertinoComboButton(
                    title: 'Actions',
                    style: CupertinoComboButtonStyle.unified,
                    items: _comboItems,
                  ),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'Alerts and menus',
              footer:
                  'A real UIAlertController on iOS and a real NSAlert sheet on '
                  'macOS. The Flutter route stays in the tree with nothing to '
                  "draw, so each action's own callback — and the Navigator.pop "
                  'it makes — works unchanged, while the system draws the '
                  'modal and dims behind it. From iOS 26 an action sheet with '
                  'no anchor is centred and keeps its Cancel button instead of '
                  'rising from the bottom edge — that is UIKit\'s own change, '
                  'and showCupertinoModalPopup has no anchor to give it. '
                  'CupertinoMenuAnchor becomes a real NSMenu on macOS; UIKit '
                  'has no way to pop a menu up at a point, so on iOS that one '
                  'keeps its painted menu.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Alert',
                  note: 'Last answer: $_lastAnswer',
                  build: (BuildContext context) => CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => _showAlert(context),
                    child: const Text('Show'),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Action sheet',
                  build: (BuildContext context) => CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => _showActionSheet(context),
                    child: const Text('Show'),
                  ),
                ),
                _ShowcaseRow(
                  label: 'Menu',
                  build: (BuildContext context) => CupertinoMenuAnchor(
                    controller: _menu,
                    menuChildren: <Widget>[
                      CupertinoMenuItem(
                        leading: const Icon(CupertinoIcons.doc_on_doc),
                        onPressed: () => setState(() => _lastAnswer = 'Duplicate'),
                        child: const Text('Duplicate'),
                      ),
                      CupertinoMenuItem(
                        leading: const Icon(CupertinoIcons.square_arrow_up),
                        onPressed: () => setState(() => _lastAnswer = 'Share'),
                        child: const Text('Share'),
                      ),
                      const CupertinoMenuDivider(),
                      CupertinoMenuItem(
                        leading: const Icon(CupertinoIcons.delete),
                        isDestructiveAction: true,
                        onPressed: () => setState(() => _lastAnswer = 'Delete'),
                        child: const Text('Delete'),
                      ),
                    ],
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => _menu.isOpen ? _menu.close() : _menu.open(),
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ],
            ),
            _ShowcaseSection(
              title: 'Checkbox and radio',
              footer: CupertinoNativeBackend.isAppKit
                  ? 'Real NSButtons. Selection stays with RawRadio, so group '
                        'behaviour is unchanged.'
                  : 'UIKit has no checkbox and no radio control at all, so '
                        'there is nothing here to render natively. iOS says '
                        'the same thing with a checked row, which is what '
                        'these are — the same three pieces of state, in the '
                        'idiom the platform actually has.',
              rows: <_ShowcaseRow>[
                _ShowcaseRow(
                  label: 'Checkbox',
                  build: (BuildContext context) => CupertinoNativeBackend.isAppKit
                      ? CupertinoCheckbox(
                          value: _checkbox,
                          onChanged: (bool? value) => setState(() => _checkbox = value),
                        )
                      : _CheckmarkToggle(
                          value: _checkbox ?? false,
                          onChanged: (bool? value) => setState(() => _checkbox = value),
                        ),
                ),
                _ShowcaseRow(
                  label: 'Tristate',
                  build: (BuildContext context) => CupertinoNativeBackend.isAppKit
                      ? CupertinoCheckbox(
                          value: _tristateCheckbox,
                          tristate: true,
                          onChanged: (bool? value) =>
                              setState(() => _tristateCheckbox = value),
                        )
                      // The dash is how iOS shows a partial selection — Mail's
                      // mailbox list draws exactly this for a half-checked
                      // group — so the third state has an idiom here too.
                      : _CheckmarkToggle(
                          value: _tristateCheckbox,
                          tristate: true,
                          onChanged: (bool? value) =>
                              setState(() => _tristateCheckbox = value),
                        ),
                ),
                _ShowcaseRow(
                  label: 'Radio group',
                  build: (BuildContext context) => CupertinoNativeBackend.isAppKit
                      ? RadioGroup<String>(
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
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            for (final String option in const <String>['a', 'b'])
                              _CheckedOption(
                                label: option.toUpperCase(),
                                selected: _radio == option,
                                onTap: () => setState(() => _radio = option),
                              ),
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
          title: const Text('Haptic'),
          subtitle: Text(
            CupertinoNativeBackend.isAppKit
                ? 'NSHapticFeedbackManager, which a Force Touch trackpad plays.'
                : 'UIImpactFeedbackGenerator.',
          ),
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

/// A checked row, which is what iOS has in place of a checkbox.
///
/// Not a reimplementation of `CupertinoCheckbox`: UIKit genuinely has no
/// checkbox control, and the showcase's point is to show what each platform
/// does, not to paint a Mac control on an iPhone.
class _CheckmarkToggle extends StatelessWidget {
  const _CheckmarkToggle({
    required this.onChanged,
    this.value,
    this.tristate = false,
  });

  final bool? value;
  final bool tristate;
  final ValueChanged<bool?> onChanged;

  bool? get _next {
    if (!tristate) {
      return !(value ?? false);
    }
    return switch (value) {
      false => null,
      null => true,
      true => false,
    };
  }

  @override
  Widget build(BuildContext context) {
    final IconData? glyph = switch (value) {
      true => CupertinoIcons.checkmark,
      null when tristate => CupertinoIcons.minus,
      _ => null,
    };
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size.square(28),
      onPressed: () => onChanged(_next),
      child: SizedBox.square(
        dimension: 22,
        child: glyph == null
            ? null
            : CupertinoIcon(glyph, size: 20, color: CupertinoTheme.of(context).primaryColor),
      ),
    );
  }
}

/// One option of a group, marked the way iOS marks the chosen row.
class _CheckedOption extends StatelessWidget {
  const _CheckedOption({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color accent = CupertinoTheme.of(context).primaryColor;
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      minimumSize: const Size.square(28),
      onPressed: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox.square(
            dimension: 18,
            child: selected ? CupertinoIcon(CupertinoIcons.checkmark, size: 16, color: accent) : null,
          ),
          const SizedBox(width: 2),
          Text(
            label,
            style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
              color: selected ? accent : CupertinoColors.secondaryLabel.resolveFrom(context),
            ),
          ),
        ],
      ),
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
  final FixedExtentScrollController _fruit = FixedExtentScrollController(initialItem: 2);
  static const List<String> _fruits = <String>[
    'Apple',
    'Apricot',
    'Blackberry',
    'Cherry',
    'Damson',
    'Elderberry',
    'Fig',
    'Greengage',
  ];

  @override
  void dispose() {
    _fruit.dispose();
    super.dispose();
  }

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
              'CupertinoPicker',
              'A real UIPickerView. The FixedExtentScrollController a caller '
                  'holds keeps working: upstream\'s wheel stays in the tree, '
                  'laid out and unpainted, with the controller still attached '
                  'to it, and the native wheel drives it — so '
                  'onSelectedItemChanged and the selection haptic still come '
                  'from Flutter. AppKit has no wheel picker, so on macOS this '
                  'one is painted. Selected: '
                  '${_fruits[_fruit.hasClients ? _fruit.selectedItem.clamp(0, _fruits.length - 1) : 2]}',
              () => CupertinoPicker(
                scrollController: _fruit,
                itemExtent: 32,
                onSelectedItemChanged: (int index) => setState(() {}),
                children: <Widget>[for (final String fruit in _fruits) Center(child: Text(fruit))],
              ),
            ),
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
