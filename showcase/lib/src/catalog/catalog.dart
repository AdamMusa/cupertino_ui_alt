// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// Every component in the showcase, grouped.
///
/// The `note` on an entry is the point of this file. Anyone can list widget
/// names; what separates a wrapper from a reimplementation is the detail you
/// only find by measuring the real control, and every note here was probed on
/// a real `UIKit` or `AppKit` object rather than read out of a header.
library;

import 'package:flutter/widgets.dart';

import 'demos.dart';
import 'model.dart';

/// The showcase's categories, in sidebar order.
const List<ComponentCategory> kCatalog = <ComponentCategory>[
  _controls,
  _textAndFields,
  _choosers,
  _systemPanels,
  _structure,
  _content,
  _macOnly,
];

/// Every component across every category.
List<ComponentEntry> get kAllComponents => <ComponentEntry>[
  for (final ComponentCategory category in kCatalog) ...category.components,
];

const ComponentCategory _controls = ComponentCategory(
  id: 'controls',
  title: 'Controls',
  symbol: 'slider.horizontal.3',
  blurb:
      'The things you touch. Every one of these is the operating system drawing '
      'itself: the switch is a UISwitch, the slider is an NSSlider, and the '
      'thumb that follows your finger is the same code the Settings app uses. '
      'Nothing here is a painted lookalike, which is why they all move with the '
      "system's own timing and pick up the accent colour you set.",
  components: <ComponentEntry>[
    ComponentEntry(
      name: 'CupertinoSwitch',
      summary: 'The two-state toggle, with the system thumb and its own spring.',
      iosClass: 'UISwitch',
      macosClass: 'NSSwitch',
      wellHeight: 72.0,
      code: '''
CupertinoSwitch(
  value: on,
  onChanged: (bool v) => setState(() => on = v),
)''',
      demo: _switchDemo,
      note:
          'A Mac switch takes the system accent colour and ignores an app tint '
          'entirely, so a theme that sets one is honoured on iOS and dropped on '
          'macOS. That is AppKit, not a gap here, and the widget says so rather '
          'than painting its own purple track to hide it.',
    ),
    ComponentEntry(
      name: 'CupertinoCheckbox & CupertinoRadio',
      summary: 'The square and the circle, both real NSButton cells on a Mac.',
      iosClass: null,
      macosClass: 'NSButton',
      wellHeight: 72.0,
      code: '''
CupertinoCheckbox(value: checked, tristate: true, onChanged: ...)

RadioGroup<int>(
  groupValue: choice,
  onChanged: (int? v) => setState(() => choice = v ?? 0),
  child: const Row(children: <Widget>[
    CupertinoRadio<int>(value: 0),
    CupertinoRadio<int>(value: 1),
  ]),
)''',
      demo: _checkboxDemo,
      note:
          'iOS has neither control, which is a design decision rather than an '
          'omission: a phone uses a checkmark in a list row and a switch. So on '
          'iOS these two are this package’s own drawing always, which makes '
          'that drawing the control rather than a fallback.',
    ),
    ComponentEntry(
      name: 'CupertinoSlider',
      summary: 'A continuous value, tracked by the system.',
      iosClass: 'UISlider',
      macosClass: 'NSSlider',
      wellHeight: 96.0,
      code: '''
CupertinoSlider(
  value: value,
  onChanged: (double v) => setState(() => value = v),
)''',
      demo: _sliderDemo,
    ),
    ComponentEntry(
      name: 'Segmented controls',
      summary: 'Both of them: the sliding pill and the bordered row.',
      iosClass: 'UISegmentedControl',
      macosClass: 'NSSegmentedControl',
      wellHeight: 120.0,
      code: '''
CupertinoSlidingSegmentedControl<int>(
  groupValue: index,
  onValueChanged: (int? v) => setState(() => index = v ?? 0),
  children: const <int, Widget>{
    0: Text('Day'), 1: Text('Week'), 2: Text('Month'),
  },
)''',
      demo: _segmentedDemo,
      note:
          'Two Dart widgets, one AppKit class in two styles. The bordered look '
          'is named after the control UIKit dropped in iOS 13 and AppKit still '
          'draws, so the one the Mac keeps is the one that is still correct.',
    ),
    ComponentEntry(
      name: 'CupertinoButton',
      summary: 'Filled, tinted and plain, with the system press animation.',
      iosClass: 'UIButton',
      macosClass: 'NSButton',
      wellHeight: 104.0,
      code: '''
CupertinoButton.filled(onPressed: press, child: const Text('Filled'))
CupertinoButton.tinted(onPressed: press, child: const Text('Tinted'))
CupertinoButton(onPressed: press, child: const Text('Plain'))''',
      demo: _buttonDemo,
    ),
    ComponentEntry(
      name: 'CupertinoStepper',
      summary: 'Minus and plus, with the system autorepeat.',
      iosClass: 'UIStepper',
      macosClass: 'NSStepper',
      wellHeight: 96.0,
      code: '''
CupertinoStepper(
  value: value,
  max: 10.0,
  onChanged: (double v) => setState(() => value = v),
)''',
      demo: _stepperDemo,
      note:
          'The hold-to-repeat acceleration is UIKit’s own curve. It is not a '
          'timer this package wrote, which is the difference between a stepper '
          'that feels right at the twentieth press and one that does not.',
    ),
    ComponentEntry(
      name: 'CupertinoPageControl',
      summary: 'The row of dots, and the long-press scrubber behind it.',
      iosClass: 'UIPageControl',
      macosClass: null,
      wellHeight: 72.0,
      code: '''
CupertinoPageControl(
  count: 6,
  page: page,
  onPageChanged: (int p) => setState(() => page = p),
)''',
      demo: _pageControlDemo,
    ),
    ComponentEntry(
      name: 'Activity indicators',
      summary: 'The spinner and the bar, at the system rate.',
      iosClass: 'UIActivityIndicatorView',
      macosClass: 'NSProgressIndicator',
      wellHeight: 120.0,
      code: '''
const CupertinoActivityIndicator()
const CupertinoActivityIndicator(radius: 16.0)
const CupertinoActivityIndicator.partiallyRevealed(progress: 0.6)''',
      demo: _activityDemo,
    ),
    ComponentEntry(
      name: 'CupertinoLevelIndicator',
      summary: 'Four controls in one class: capacity, relevance and stars.',
      iosClass: null,
      macosClass: 'NSLevelIndicator',
      wellHeight: 104.0,
      code: '''
const CupertinoLevelIndicator(
  style: CupertinoLevelIndicatorStyle.continuousCapacity,
  value: 62.0, max: 100.0,
  warningValue: 70.0, criticalValue: 90.0,
)''',
      demo: _levelIndicatorDemo,
      note:
          'The scale runs 0 to 5 by default because NSLevelIndicator.maxValue '
          'does — measured, not documented. A percentage gauge has to say '
          'max: 100 and a rating out of five says nothing, which is backwards '
          'from what everyone assumes.',
    ),
    ComponentEntry(
      name: 'CupertinoColorWell',
      summary: 'The swatch that opens the Mac’s one shared colour panel.',
      iosClass: 'UIColorWell',
      macosClass: 'NSColorWell',
      wellHeight: 96.0,
      code: '''
CupertinoColorWell(
  color: color,
  title: 'Accent',
  onChanged: (Color c) => setState(() => color = c),
)''',
      demo: _colorWellDemo,
      note:
          'There is one NSColorPanel per application, not one per well, and it '
          'keeps whatever colour the app last left in it. That shared state is '
          'the reason a painted colour picker is not the same product: it would '
          'lose the eyedropper and the user’s own saved swatches.',
    ),
  ],
);

const ComponentCategory _textAndFields = ComponentCategory(
  id: 'text',
  title: 'Text & fields',
  symbol: 'character.cursor.ibeam',
  blurb:
      'Where a native control earns its keep hardest. A text field is not a box '
      'with a cursor: it is autocorrect, the dictation button, the password '
      'manager’s AutoFill sheet, the Mac’s own emoji picker, services, '
      'and the system spell checker. Those arrive with the real class and no '
      'imitation ships them.',
  components: <ComponentEntry>[
    ComponentEntry(
      name: 'CupertinoTextField',
      summary: 'The field, with AutoFill, dictation and the system menu.',
      iosClass: 'UITextField',
      macosClass: 'NSTextField',
      wellHeight: 120.0,
      code: '''
const CupertinoTextField(placeholder: 'Rounded')
const CupertinoTextField(placeholder: 'Password', obscureText: true)''',
      demo: _textFieldDemo,
      note:
          'textContentType is what offers the AutoFill sheet. A Flutter-drawn '
          'field can declare the hint and still never get the sheet, because '
          'the sheet belongs to the system field.',
    ),
    ComponentEntry(
      name: 'CupertinoSearchTextField',
      summary: 'The rounded search field with its glyph and clear button.',
      iosClass: 'UISearchTextField',
      macosClass: 'NSSearchField',
      wellHeight: 104.0,
      code: '''
CupertinoSearchTextField(
  placeholder: 'Search components',
  onChanged: (String v) => setState(() => query = v),
)''',
      demo: _searchFieldDemo,
    ),
    ComponentEntry(
      name: 'CupertinoSearchBar',
      summary: 'The whole bar: cancel button, scope bar, bar tint.',
      iosClass: 'UISearchBar',
      macosClass: 'NSSearchField',
      wide: true,
      wellHeight: 150.0,
      code: '''
CupertinoSearchBar(
  placeholder: 'Library',
  showsCancelButton: true,
  showsScopeBar: true,
  scopeTitles: const <String>['All', 'Native', 'Composed'],
  selectedScopeIndex: scope,
  onScopeChanged: (int i) => setState(() => scope = i),
)''',
      demo: _searchBarDemo,
      note:
          'UISearchBar grew to 64 points at iOS 26 and tracks Dynamic Type, so '
          'its height is not a constant anyone can write down — it has to be '
          'asked of the running system.',
    ),
    ComponentEntry(
      name: 'CupertinoTokenField',
      summary: 'Typed text that turns into discrete objects you can arrow '
          'between.',
      iosClass: null,
      macosClass: 'NSTokenField',
      wide: true,
      wellHeight: 120.0,
      code: '''
CupertinoTokenField(
  tokens: tokens,
  tokenizingCharacters: ',',
  completions: const <String>['ada@example.com', 'grace@example.com'],
  onChanged: (List<String> t) => setState(() => tokens = t),
)''',
      demo: _tokenFieldDemo,
      note:
          'objectValue contains half-typed text as a token indistinguishable '
          'from a committed one — measured, and the kind of thing that makes '
          'a hand-rolled token field subtly wrong in a way nobody notices until '
          'a user reports it.',
    ),
    ComponentEntry(
      name: 'CupertinoComboBox',
      summary: 'A text field with a list attached. UIKit has no answer at all.',
      iosClass: null,
      macosClass: 'NSComboBox',
      wellHeight: 104.0,
      code: '''
CupertinoComboBox(
  items: cities,
  selectedIndex: index,
  completes: true,
  onSelected: (int i) => setState(() => index = i),
)''',
      demo: _comboBoxDemo,
    ),
    ComponentEntry(
      name: 'CupertinoFormSection',
      summary: 'The inset-grouped settings form, rows and all.',
      iosClass: null,
      macosClass: null,
      wide: true,
      wellHeight: 170.0,
      code: '''
CupertinoFormSection.insetGrouped(
  header: const Text('Sync'),
  children: <Widget>[
    CupertinoFormRow(prefix: const Text('iCloud'), child: CupertinoSwitch(...)),
  ],
)''',
      demo: _formSectionDemo,
      note:
          'The form itself is upstream’s, verbatim — it is a layout, and a '
          'layout has nothing to delegate. What is native is everything you '
          'drop into it: the switch in each row is a real one.',
    ),
  ],
);

const ComponentCategory _choosers = ComponentCategory(
  id: 'choosers',
  title: 'Choosers',
  symbol: 'calendar',
  blurb:
      'Menus, drums and calendars — the controls with a list behind them. '
      'These are the ones where an imitation shows fastest, because a real menu '
      'brings keyboard navigation, type-to-select, scrolling, the system submenu '
      'delay and the real menu material, and a painted one brings a column of '
      'rectangles.',
  components: <ComponentEntry>[
    ComponentEntry(
      name: 'CupertinoPopUpButton',
      summary: 'The Mac drop-down, running a real NSMenu.',
      iosClass: null,
      macosClass: 'NSPopUpButton',
      wellHeight: 104.0,
      code: '''
CupertinoPopUpButton(
  items: const <CupertinoNativeMenuItem>[
    CupertinoNativeMenuItem(title: 'Automatic', symbol: 'wand.and.stars'),
    CupertinoNativeMenuItem(title: 'Light', symbol: 'sun.max'),
  ],
  selectedIndex: index,
  onSelected: (int i) => setState(() => index = i),
)''',
      demo: _popUpButtonDemo,
    ),
    ComponentEntry(
      name: 'CupertinoComboButton',
      summary: 'A split button: press one half, open a menu from the other.',
      iosClass: null,
      macosClass: 'NSComboButton',
      wellHeight: 104.0,
      code: '''
CupertinoComboButton(
  title: 'Export',
  icon: CupertinoIcons.share,
  onPressed: () => export(),
  items: <CupertinoNativeMenuItem>[
    CupertinoNativeMenuItem(title: 'Export as PDF', onPressed: ...),
    const CupertinoNativeMenuItem.separator(),
  ],
)''',
      demo: _comboButtonDemo,
      note:
          'There is no UIKit split button. A UIButton can hold a UIMenu, but '
          'showsMenuAsPrimaryAction is all-or-nothing, so setting it means the '
          'primary action never fires — which is why iOS composes the two '
          'halves and the widget says so instead of quietly shipping a '
          'menu-only button.',
    ),
    ComponentEntry(
      name: 'CupertinoMenuAnchor',
      summary: 'A menu hung off any widget. On macOS, a real NSMenu.',
      iosClass: null,
      macosClass: 'NSMenu',
      wellHeight: 104.0,
      code: '''
CupertinoMenuAnchor(
  menuChildren: <Widget>[
    CupertinoMenuItem(onPressed: ..., child: const Text('Duplicate')),
    const CupertinoMenuDivider(),
    CupertinoMenuItem(isDestructiveAction: true, child: const Text('Delete')),
  ],
  builder: (BuildContext context, MenuController c, Widget? child) =>
      CupertinoButton.tinted(onPressed: c.open, child: const Text('Actions')),
)''',
      demo: _menuAnchorDemo,
      note:
          'AppKit can pop a menu at a point; UIKit cannot. There is no public '
          'way to ask iOS for a menu at a rectangle, so on iOS this keeps the '
          'menu upstream paints — stated rather than papered over.',
    ),
    ComponentEntry(
      name: 'CupertinoDatePicker',
      summary: 'Date and time, in the system’s own calendar and locale.',
      iosClass: 'UIDatePicker',
      macosClass: 'NSDatePicker',
      wide: true,
      wellHeight: 210.0,
      code: '''
CupertinoDatePicker(
  mode: CupertinoDatePickerMode.dateAndTime,
  initialDateTime: date,
  onDateTimeChanged: (DateTime d) => setState(() => date = d),
)''',
      demo: _datePickerDemo,
      note:
          'The real picker knows the user’s calendar — Buddhist, Hebrew, '
          'Japanese — and the 12-or-24-hour setting, from the system. A '
          'painted drum has to reimplement a calendar to get that right, and '
          'mostly does not try.',
    ),
    ComponentEntry(
      name: 'CupertinoPicker',
      summary: 'The drum, with the system’s curvature and magnifier.',
      iosClass: 'UIPickerView',
      macosClass: null,
      wellHeight: 180.0,
      code: '''
CupertinoPicker(
  itemExtent: 32.0,
  onSelectedItemChanged: (int i) => setState(() => index = i),
  children: const <Widget>[Text('Mercury'), Text('Venus')],
)''',
      demo: _pickerDemo,
    ),
    ComponentEntry(
      name: 'CupertinoTimerPicker',
      summary: 'A countdown, in hours and minutes.',
      iosClass: 'UIDatePicker',
      macosClass: null,
      wellHeight: 180.0,
      code: '''
CupertinoTimerPicker(
  mode: CupertinoTimerPickerMode.hm,
  initialTimerDuration: duration,
  onTimerDurationChanged: (Duration d) => setState(() => duration = d),
)''',
      demo: _timerPickerDemo,
    ),
    ComponentEntry(
      name: 'CupertinoCalendarView',
      summary: 'The month grid a Mac shows, and its month arrows.',
      iosClass: null,
      macosClass: 'NSDatePicker',
      wide: true,
      wellHeight: 250.0,
      code: '''
CupertinoCalendarView(
  selected: selected,
  onSelected: (DateTime? d) => setState(() => selected = d ?? selected),
)''',
      demo: _calendarViewDemo,
    ),
  ],
);

const ComponentCategory _systemPanels = ComponentCategory(
  id: 'panels',
  title: 'System panels',
  symbol: 'square.on.square',
  blurb:
      'The interfaces an app is not allowed to draw. A share sheet is the list '
      'of every extension the user has installed; a file picker reaches outside '
      'the sandbox, which only the system can authorise. These are the one place '
      'this package refuses a fallback on purpose: where the system interface is '
      'not there, nothing opens and the call answers null, because an imitation '
      'would not be a plainer version of the real thing — it would be a '
      'different, broken thing wearing the name.',
  components: <ComponentEntry>[
    ComponentEntry(
      name: 'Alerts & action sheets',
      summary: 'The system dialog, with its own button order and emphasis.',
      iosClass: 'UIAlertController',
      macosClass: 'NSAlert',
      wide: true,
      wellHeight: 104.0,
      code: '''
showCupertinoDialog<String>(
  context: context,
  builder: (BuildContext context) => CupertinoAlertDialog(
    title: const Text('Discard changes?'),
    actions: <Widget>[
      CupertinoDialogAction(isDefaultAction: true, child: const Text('Cancel'), ...),
      CupertinoDialogAction(isDestructiveAction: true, child: const Text('Discard'), ...),
    ],
  ),
)''',
      demo: _alertDemo,
      note:
          'NSAlert orders its buttons the Mac way and UIAlertController orders '
          'them the iOS way, from the same Dart code. Hard-coding either order '
          'is wrong on one of the two platforms.',
    ),
    ComponentEntry(
      name: 'Share, colour & file panels',
      summary: 'Three system interfaces this package presents and never fakes.',
      iosClass: 'UIActivityViewController',
      macosClass: 'NSSharingServicePicker',
      wide: true,
      wellHeight: 104.0,
      code: '''
await CupertinoShareSheet.show(context, items: <CupertinoShareItem>[
  CupertinoShareItem.text('cupertino_ui_alt, but truly native.'),
  CupertinoShareItem.link(Uri.parse('https://github.com/...')),
]);

CupertinoColorPicker.show(context, onChanged: (Color c) => ...);
await CupertinoFilePicker.openFiles(context);''',
      demo: _presenterDemo,
      note:
          'Every one of these answers null where there is no system panel, and '
          'null is documented as distinct from the user cancelling, which '
          'answers a result that says so. A caller who needs to know before '
          'offering the button asks isPresenterAvailable.',
    ),
    ComponentEntry(
      name: 'CupertinoPasteButton',
      summary: 'The only button iOS lets you read the clipboard with, silently.',
      iosClass: 'UIPasteControl',
      macosClass: null,
      wellHeight: 104.0,
      code: '''
CupertinoPasteButton(
  onPasted: (List<String> items) => setState(() => last = items.first),
)''',
      demo: _pasteButtonDemo,
      note:
          'Any other paste shows the "pasted from" banner. This one does not, '
          'and it cannot be imitated at all — the exemption belongs to the '
          'real UIPasteControl, not to a button that looks like it.',
    ),
  ],
);

const ComponentCategory _structure = ComponentCategory(
  id: 'structure',
  title: 'Structure',
  symbol: 'square.stack.3d.up',
  blurb:
      'Surfaces, groupings and bars. Several of these render *behind* your '
      'Flutter child rather than containing it, which is not a shortcut: a '
      'platform view cannot be the parent of a Flutter subtree, so the system '
      'draws the frame and the content is composited over it, padded into the '
      'content area the real class reports.',
  components: <ComponentEntry>[
    ComponentEntry(
      name: 'CupertinoBox',
      summary: 'The Mac grouping box. SwiftUI calls it GroupBox.',
      iosClass: null,
      macosClass: 'NSBox',
      wide: true,
      wellHeight: 150.0,
      code: '''
CupertinoBox(
  title: 'Appearance',
  child: Padding(padding: EdgeInsets.all(12.0), child: Text('...')),
)

const CupertinoBox(style: CupertinoBoxStyle.separator)''',
      demo: _boxDemo,
      note:
          'A box’s content inset is read out of a real NSBox at runtime, not '
          'written down: measured, it is nine different answers across box type '
          'and title position.',
    ),
    ComponentEntry(
      name: 'CupertinoGlassContainer',
      summary: 'Liquid Glass, grouped so that neighbours merge into one shape.',
      iosClass: 'UIGlassContainerEffect',
      macosClass: 'NSGlassEffectContainerView',
      wide: true,
      wellHeight: 190.0,
      code: '''
CupertinoGlassContainer(
  spacing: 26.0,
  childSpacing: 8.0,
  cornerRadius: 22.0,
  panelPadding: const EdgeInsets.all(10.0),
  children: const <Widget>[
    CupertinoIcon.symbol('chevron.backward'),
    CupertinoIcon.symbol('chevron.forward'),
  ],
)''',
      demo: _glassContainerDemo,
      note:
          'Drag the slider. The system only merges glass views that share a '
          'native view tree, and each platform view is its own surface — so '
          'the whole cluster is one view, the panels are placed from measured '
          'Flutter rects, and your widgets are composited on top. iOS 26 and '
          'macOS 26; older systems keep a painted panel each.',
    ),
    ComponentEntry(
      name: 'CupertinoListSection',
      summary: 'Inset-grouped rows, chevrons and additional info.',
      iosClass: null,
      macosClass: null,
      wide: true,
      wellHeight: 170.0,
      code: '''
CupertinoListSection.insetGrouped(
  header: const Text('Library'),
  children: const <Widget>[
    CupertinoListTile(
      leading: CupertinoIcon.symbol('square.stack.3d.up'),
      title: Text('Components'),
      additionalInfo: Text('38'),
      trailing: CupertinoListTileChevron(),
    ),
  ],
)''',
      demo: _listSectionDemo,
    ),
    ComponentEntry(
      name: 'CupertinoExpansionTile',
      summary: 'A row that opens in place.',
      iosClass: null,
      macosClass: null,
      wide: true,
      wellHeight: 140.0,
      code: '''
CupertinoExpansionTile(
  title: const Text('Advanced'),
  child: Padding(padding: EdgeInsets.all(12.0), child: Text('...')),
)''',
      demo: _expansionTileDemo,
    ),
    ComponentEntry(
      name: 'CupertinoToolbar',
      summary: 'A real UIToolbar, with the system’s own item metrics.',
      iosClass: 'UIToolbar',
      macosClass: null,
      wide: true,
      wellHeight: 130.0,
      code: '''
CupertinoToolbar(
  items: <CupertinoToolbarItem>[
    CupertinoToolbarItem(icon: CupertinoIcons.delete, onPressed: ...),
    const CupertinoToolbarItem.flexibleSpace(),
    CupertinoToolbarItem(label: 'Done',
        style: CupertinoToolbarItemStyle.done, onPressed: ...),
  ],
)''',
      demo: _toolbarDemo,
    ),
    ComponentEntry(
      name: 'CupertinoTabBar',
      summary: 'The bottom bar, with the real blur behind it.',
      iosClass: 'UITabBar',
      macosClass: null,
      wide: true,
      wellHeight: 110.0,
      code: '''
CupertinoTabBar(
  currentIndex: index,
  onTap: (int i) => setState(() => index = i),
  items: const <BottomNavigationBarItem>[
    BottomNavigationBarItem(
      icon: CupertinoIcon.symbol('slider.horizontal.3'), label: 'Controls'),
  ],
)''',
      demo: _tabBarDemo,
      note:
          'The bar’s height is asked of UIKit rather than assumed, because '
          'it is not one number: it moves with the device, the orientation and '
          'the bottom safe-area inset.',
    ),
  ],
);

const ComponentCategory _content = ComponentCategory(
  id: 'content',
  title: 'Content & media',
  symbol: 'photo.on.rectangle',
  blurb:
      'The big embedded views, and the icon system behind everything else. '
      'These are platform views in the plainest sense: a WKWebView is the only '
      'web engine either platform will run, and an MKMapView is the only map '
      'with the system’s own tiles, gestures and point-of-interest data.',
  components: <ComponentEntry>[
    ComponentEntry(
      name: 'CupertinoIcon',
      summary: 'SF Symbols, drawn by the system. No icon font involved.',
      iosClass: 'UIImageView',
      macosClass: 'NSImageView',
      wide: true,
      wellHeight: 120.0,
      code: '''
const CupertinoIcon.symbol('bolt.heart.fill', size: 30.0)
const CupertinoIcon.symbol('figure.run', size: 30.0, weight: 700.0)

// Or from a CupertinoIcons constant, mapped to its symbol:
const CupertinoIcon(CupertinoIcons.share)''',
      demo: _iconDemo,
      note:
          'cupertino_icons stopped at SF Symbols 1.0 in 2019. CupertinoIcon '
          'asks the OS to draw the symbol, so every symbol Apple has shipped '
          'since is reachable by name — and the glyph matches the rest of the '
          'system at every weight and optical size.',
    ),
    ComponentEntry(
      name: 'CupertinoContentUnavailableView',
      summary: 'The system empty state, with its own layout and presets.',
      iosClass: 'UIContentUnavailableView',
      macosClass: null,
      wide: true,
      wellHeight: 200.0,
      code: '''
const CupertinoContentUnavailableView(
  icon: CupertinoIcons.tray,
  text: 'No components',
  secondaryText: 'Pick a category in the sidebar.',
)''',
      demo: _contentUnavailableDemo,
    ),
    ComponentEntry(
      name: 'CupertinoMapView',
      summary: 'A real MKMapView: system tiles, gestures and annotations.',
      iosClass: 'MKMapView',
      macosClass: 'MKMapView',
      wide: true,
      wellHeight: 240.0,
      code: '''
CupertinoMapView(
  region: const CupertinoMapRegion(
    center: CupertinoMapCoordinate(latitude: 37.3349, longitude: -122.0090),
    latitudeSpan: 0.02, longitudeSpan: 0.02,
  ),
  annotations: const <CupertinoMapAnnotation>[
    CupertinoMapAnnotation(id: 'apple-park', coordinate: ..., title: 'Apple Park'),
  ],
)''',
      demo: _mapViewDemo,
      note:
          'A latitude outside -90 to 90 makes MKMapView raise an Objective-C '
          'exception that Swift cannot catch, so the coordinate asserts in Dart '
          'instead — a crash moved to the place that can explain it.',
    ),
    ComponentEntry(
      name: 'CupertinoWebView',
      summary: 'A real WKWebView, from a URL or a string of HTML.',
      iosClass: 'WKWebView',
      macosClass: 'WKWebView',
      wide: true,
      wellHeight: 240.0,
      code: '''
CupertinoWebView(url: Uri.parse('https://example.com'))

CupertinoWebView.html(html: '<h1>A real WKWebView</h1>')''',
      demo: _webViewDemo,
    ),
  ],
);

const ComponentCategory _macOnly = ComponentCategory(
  id: 'mac',
  title: 'Mac only',
  symbol: 'desktopcomputer',
  blurb:
      'Controls a Mac has and a phone does not, which is the half of Cupertino '
      'that package:cupertino_ui never covered. None of these is iOS work '
      'outstanding: an iPhone puts help in a navigation bar item, expands a row '
      'in place, and addresses a file through a document picker rather than a '
      'clickable path. So on iOS each of these is this package’s own '
      'implementation always, which makes that implementation the control.',
  components: <ComponentEntry>[
    ComponentEntry(
      name: 'Help & disclosure buttons',
      summary: 'The circled question mark, and the chevron that opens a section.',
      iosClass: null,
      macosClass: 'NSButton',
      wide: true,
      wellHeight: 104.0,
      code: '''
CupertinoHelpButton(onPressed: showHelp)

CupertinoDisclosureButton(
  expanded: open,
  style: CupertinoDisclosureButtonStyle.bezeled,
  onChanged: (bool v) => setState(() => open = v),
)''',
      demo: _macButtonsDemo,
      note:
          'Neither is a class: both are an NSButton wearing a bezel style, '
          'which is why neither needs a SwiftUI host. Both ignore their title '
          '— measured, each reports the same intrinsic size for a title of 0, '
          '1, 8 and 40 characters — so what the widget takes is an '
          'accessibility label and the size is the system’s.',
    ),
    ComponentEntry(
      name: 'CupertinoPathControl',
      summary: 'A file’s place in the filesystem, the way the Finder shows it.',
      iosClass: null,
      macosClass: 'NSPathControl',
      wide: true,
      wellHeight: 104.0,
      code: '''
CupertinoPathControl(
  path: '/System/Library/CoreServices',
  onClicked: (int index, String path) => reveal(path),
)''',
      demo: _pathControlDemo,
      note:
          'A real path control is 22 points tall where a composed box is 26, '
          'and it drops middle components when the path is wider than the '
          'control rather than truncating the text. Both measured, and neither '
          'is in any header.',
    ),
    ComponentEntry(
      name: 'CupertinoScrubber',
      summary: 'A row of choices that scrolls under a fixed selection.',
      iosClass: null,
      macosClass: 'NSScrubber',
      wide: true,
      wellHeight: 104.0,
      code: '''
CupertinoScrubber(
  items: const <CupertinoScrubberItem>[
    CupertinoScrubberItem.text('Mon'),
    CupertinoScrubberItem.text('Tue'),
  ],
  selectedIndex: index,
  selectionBackgroundStyle:
      CupertinoScrubberSelectionStyle.roundedBackground,
  onSelectedIndexChanged: (int i) => setState(() => index = i),
)''',
      demo: _scrubberDemo,
      note:
          'Four things measured on the real class shaped this widget: '
          'reloadData clears the selection, so items are written before the '
          'index; writing the index sends no delegate message, so there is no '
          'echo to guard against; an out-of-range index is accepted verbatim, '
          'so it is clamped here; and the intrinsic height of 30 is advice, '
          'not a constraint.',
    ),
  ],
);

// The demo builders, kept here so the entries above can stay `const`.
Widget _switchDemo(BuildContext context) => const SwitchDemo();
Widget _checkboxDemo(BuildContext context) => const CheckboxRadioDemo();
Widget _sliderDemo(BuildContext context) => const SliderDemo();
Widget _segmentedDemo(BuildContext context) => const SegmentedDemo();
Widget _buttonDemo(BuildContext context) => const ButtonDemo();
Widget _stepperDemo(BuildContext context) => const StepperDemo();
Widget _pageControlDemo(BuildContext context) => const PageControlDemo();
Widget _activityDemo(BuildContext context) => const ActivityDemo();
Widget _levelIndicatorDemo(BuildContext context) => const LevelIndicatorDemo();
Widget _colorWellDemo(BuildContext context) => const ColorWellDemo();
Widget _textFieldDemo(BuildContext context) => const TextFieldDemo();
Widget _searchFieldDemo(BuildContext context) => const SearchFieldDemo();
Widget _searchBarDemo(BuildContext context) => const SearchBarDemo();
Widget _tokenFieldDemo(BuildContext context) => const TokenFieldDemo();
Widget _comboBoxDemo(BuildContext context) => const ComboBoxDemo();
Widget _formSectionDemo(BuildContext context) => const FormSectionDemo();
Widget _popUpButtonDemo(BuildContext context) => const PopUpButtonDemo();
Widget _comboButtonDemo(BuildContext context) => const ComboButtonDemo();
Widget _menuAnchorDemo(BuildContext context) => const MenuAnchorDemo();
Widget _datePickerDemo(BuildContext context) => const DatePickerDemo();
Widget _pickerDemo(BuildContext context) => const PickerDemo();
Widget _timerPickerDemo(BuildContext context) => const TimerPickerDemo();
Widget _calendarViewDemo(BuildContext context) => const CalendarViewDemo();
Widget _alertDemo(BuildContext context) => const AlertDemo();
Widget _presenterDemo(BuildContext context) => const PresenterDemo();
Widget _pasteButtonDemo(BuildContext context) => const PasteButtonDemo();
Widget _boxDemo(BuildContext context) => const BoxDemo();
Widget _glassContainerDemo(BuildContext context) => const GlassContainerDemo();
Widget _listSectionDemo(BuildContext context) => const ListSectionDemo();
Widget _expansionTileDemo(BuildContext context) => const ExpansionTileDemo();
Widget _toolbarDemo(BuildContext context) => const ToolbarDemo();
Widget _tabBarDemo(BuildContext context) => const TabBarDemo();
Widget _iconDemo(BuildContext context) => const IconDemo();
Widget _contentUnavailableDemo(BuildContext context) => const ContentUnavailableDemo();
Widget _mapViewDemo(BuildContext context) => const MapViewDemo();
Widget _webViewDemo(BuildContext context) => const WebViewDemo();
Widget _macButtonsDemo(BuildContext context) => const MacButtonsDemo();
Widget _pathControlDemo(BuildContext context) => const PathControlDemo();
Widget _scrubberDemo(BuildContext context) => const ScrubberDemo();
