// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// The live controls.
///
/// Every demo here is small on purpose: one control, the least state it needs
/// to be worth touching, and nothing dressed up. The card around it supplies
/// the frame, the badges and the code, so a demo that drew its own heading
/// would be competing with the thing it is demonstrating.
library;

import 'dart:async' show unawaited;

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';

import '../design/tokens.dart';

/// A row of demo widgets with a consistent gap, for the demos that show two or
/// three variants of one control side by side.
class DemoRow extends StatelessWidget {
  /// Creates a row of [children].
  const DemoRow({super.key, required this.children, this.spacing = ShowcaseSpacing.lg});

  /// What to lay out.
  final List<Widget> children;

  /// The gap between them.
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: spacing,
      runSpacing: ShowcaseSpacing.md,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.center,
      children: children,
    );
  }
}

/// The small grey line under a demo that reports what the control just did.
class DemoReadout extends StatelessWidget {
  /// Creates a readout saying [text].
  const DemoReadout(this.text, {super.key});

  /// What to say.
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: ShowcaseText.caption(context), textAlign: TextAlign.center);
  }
}

// ---------------------------------------------------------------------------
// Controls
// ---------------------------------------------------------------------------

/// `CupertinoSwitch`: a real `UISwitch` and a real `NSSwitch`.
class SwitchDemo extends StatefulWidget {
  /// Creates the demo.
  const SwitchDemo({super.key});

  @override
  State<SwitchDemo> createState() => _SwitchDemoState();
}

class _SwitchDemoState extends State<SwitchDemo> {
  bool _on = true;
  bool _tinted = false;

  @override
  Widget build(BuildContext context) {
    return DemoRow(
      children: <Widget>[
        CupertinoSwitch(value: _on, onChanged: (bool v) => setState(() => _on = v)),
        CupertinoSwitch(
          value: _tinted,
          activeTrackColor: CupertinoColors.systemGreen,
          onChanged: (bool v) => setState(() => _tinted = v),
        ),
        const CupertinoSwitch(value: true, onChanged: null),
      ],
    );
  }
}

/// `CupertinoCheckbox` and `CupertinoRadio`, both real `NSButton` cells on a
/// Mac and this package's own drawing on iOS, which has neither.
class CheckboxRadioDemo extends StatefulWidget {
  /// Creates the demo.
  const CheckboxRadioDemo({super.key});

  @override
  State<CheckboxRadioDemo> createState() => _CheckboxRadioDemoState();
}

class _CheckboxRadioDemoState extends State<CheckboxRadioDemo> {
  bool? _checked = true;
  int _choice = 0;

  @override
  Widget build(BuildContext context) {
    return DemoRow(
      children: <Widget>[
        CupertinoCheckbox(
          value: _checked,
          tristate: true,
          onChanged: (bool? v) => setState(() => _checked = v),
        ),
        // The group, not each button, owns the selection now: upstream moved
        // CupertinoRadio onto RadioGroup after Flutter 3.32, and this package
        // is a verbatim fork, so it moved too.
        RadioGroup<int>(
          groupValue: _choice,
          onChanged: (int? v) => setState(() => _choice = v ?? 0),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              CupertinoRadio<int>(value: 0),
              SizedBox(width: ShowcaseSpacing.lg),
              CupertinoRadio<int>(value: 1),
              SizedBox(width: ShowcaseSpacing.lg),
              CupertinoRadio<int>(value: 2),
            ],
          ),
        ),
      ],
    );
  }
}

/// `CupertinoSlider`: a `UISlider` and an `NSSlider`.
class SliderDemo extends StatefulWidget {
  /// Creates the demo.
  const SliderDemo({super.key});

  @override
  State<SliderDemo> createState() => _SliderDemoState();
}

class _SliderDemoState extends State<SliderDemo> {
  double _value = 0.62;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: 260.0,
          child: CupertinoSlider(
            value: _value,
            onChanged: (double v) => setState(() => _value = v),
          ),
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout(_value.toStringAsFixed(2)),
      ],
    );
  }
}

/// Both segmented controls: the bordered `UISegmentedControl` and the sliding
/// one, which on macOS is a single `NSSegmentedControl` in two styles.
class SegmentedDemo extends StatefulWidget {
  /// Creates the demo.
  const SegmentedDemo({super.key});

  @override
  State<SegmentedDemo> createState() => _SegmentedDemoState();
}

class _SegmentedDemoState extends State<SegmentedDemo> {
  int _sliding = 1;
  int _bordered = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: 280.0,
          child: CupertinoSlidingSegmentedControl<int>(
            groupValue: _sliding,
            onValueChanged: (int? v) => setState(() => _sliding = v ?? 0),
            children: const <int, Widget>{
              0: Text('Day'),
              1: Text('Week'),
              2: Text('Month'),
            },
          ),
        ),
        const SizedBox(height: ShowcaseSpacing.md),
        CupertinoSegmentedControl<int>(
          groupValue: _bordered,
          onValueChanged: (int v) => setState(() => _bordered = v),
          children: const <int, Widget>{
            0: Padding(padding: EdgeInsets.symmetric(horizontal: 12.0), child: Text('All')),
            1: Padding(padding: EdgeInsets.symmetric(horizontal: 12.0), child: Text('Unread')),
          },
        ),
      ],
    );
  }
}

/// `CupertinoButton` in its three styles.
class ButtonDemo extends StatefulWidget {
  /// Creates the demo.
  const ButtonDemo({super.key});

  @override
  State<ButtonDemo> createState() => _ButtonDemoState();
}

class _ButtonDemoState extends State<ButtonDemo> {
  int _presses = 0;

  @override
  Widget build(BuildContext context) {
    void press() => setState(() => _presses += 1);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DemoRow(
          spacing: ShowcaseSpacing.md,
          children: <Widget>[
            CupertinoButton.filled(onPressed: press, child: const Text('Filled')),
            CupertinoButton.tinted(onPressed: press, child: const Text('Tinted')),
            CupertinoButton(onPressed: press, child: const Text('Plain')),
            const CupertinoButton(onPressed: null, child: Text('Disabled')),
          ],
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout('$_presses presses'),
      ],
    );
  }
}

/// `CupertinoStepper`: a `UIStepper`, and an `NSStepper` on the Mac.
class StepperDemo extends StatefulWidget {
  /// Creates the demo.
  const StepperDemo({super.key});

  @override
  State<StepperDemo> createState() => _StepperDemoState();
}

class _StepperDemoState extends State<StepperDemo> {
  double _value = 4.0;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoStepper(
          value: _value,
          max: 10.0,
          onChanged: (double v) => setState(() => _value = v),
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout(_value.toStringAsFixed(0)),
      ],
    );
  }
}

/// `CupertinoPageControl`: a real `UIPageControl`, whose dots animate with the
/// system's own timing.
class PageControlDemo extends StatefulWidget {
  /// Creates the demo.
  const PageControlDemo({super.key});

  @override
  State<PageControlDemo> createState() => _PageControlDemoState();
}

class _PageControlDemoState extends State<PageControlDemo> {
  int _page = 2;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageControl(
      count: 6,
      page: _page,
      onPageChanged: (int p) => setState(() => _page = p),
    );
  }
}

/// Both activity indicators: the spinner and the bar.
class ActivityDemo extends StatelessWidget {
  /// Creates the demo.
  const ActivityDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const DemoRow(
          children: <Widget>[
            CupertinoActivityIndicator(),
            CupertinoActivityIndicator(radius: 16.0),
            CupertinoActivityIndicator.partiallyRevealed(progress: 0.6),
          ],
        ),
        const SizedBox(height: ShowcaseSpacing.md),
        SizedBox(
          width: 220.0,
          child: Container(
            height: 4.0,
            decoration: BoxDecoration(
              color: ShowcaseColors.accent(context).withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(2.0),
            ),
            child: FractionallySizedBox(
              widthFactor: 0.45,
              alignment: AlignmentDirectional.centerStart,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ShowcaseColors.accent(context),
                  borderRadius: BorderRadius.circular(2.0),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// `CupertinoLevelIndicator`, which is four controls wearing one class.
class LevelIndicatorDemo extends StatefulWidget {
  /// Creates the demo.
  const LevelIndicatorDemo({super.key});

  @override
  State<LevelIndicatorDemo> createState() => _LevelIndicatorDemoState();
}

class _LevelIndicatorDemoState extends State<LevelIndicatorDemo> {
  double _rating = 3.0;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const CupertinoLevelIndicator(
          style: CupertinoLevelIndicatorStyle.continuousCapacity,
          value: 62.0,
          max: 100.0,
          warningValue: 70.0,
          criticalValue: 90.0,
        ),
        const SizedBox(height: ShowcaseSpacing.md),
        CupertinoLevelIndicator(
          style: CupertinoLevelIndicatorStyle.rating,
          value: _rating,
          onChanged: (double v) => setState(() => _rating = v),
        ),
      ],
    );
  }
}

/// `CupertinoColorWell`: a real `NSColorWell`, which opens the Mac's one
/// shared colour panel.
class ColorWellDemo extends StatefulWidget {
  /// Creates the demo.
  const ColorWellDemo({super.key});

  @override
  State<ColorWellDemo> createState() => _ColorWellDemoState();
}

class _ColorWellDemoState extends State<ColorWellDemo> {
  Color _color = CupertinoColors.systemPink;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoColorWell(
          color: _color,
          title: 'Accent',
          onChanged: (Color c) => setState(() => _color = c),
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout(
          '#${(_color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Text and fields
// ---------------------------------------------------------------------------

/// `CupertinoTextField`: a real `UITextField` and a real `NSTextField`.
class TextFieldDemo extends StatelessWidget {
  /// Creates the demo.
  const TextFieldDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoTextField(placeholder: 'Rounded', padding: EdgeInsets.all(8.0)),
        SizedBox(height: ShowcaseSpacing.md),
        CupertinoTextField(
          placeholder: 'Password',
          obscureText: true,
          padding: EdgeInsets.all(8.0),
        ),
      ],
    );
  }
}

/// `CupertinoSearchTextField`, which is a `UISearchTextField` and an
/// `NSSearchField`.
class SearchFieldDemo extends StatefulWidget {
  /// Creates the demo.
  const SearchFieldDemo({super.key});

  @override
  State<SearchFieldDemo> createState() => _SearchFieldDemoState();
}

class _SearchFieldDemoState extends State<SearchFieldDemo> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoSearchTextField(
          placeholder: 'Search components',
          onChanged: (String v) => setState(() => _query = v),
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout(_query.isEmpty ? 'no query' : 'searching for "$_query"'),
      ],
    );
  }
}

/// `CupertinoSearchBar`: the whole bar, not just the field — the one with a
/// cancel button and a scope bar.
class SearchBarDemo extends StatefulWidget {
  /// Creates the demo.
  const SearchBarDemo({super.key});

  @override
  State<SearchBarDemo> createState() => _SearchBarDemoState();
}

class _SearchBarDemoState extends State<SearchBarDemo> {
  int _scope = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoSearchBar(
          placeholder: 'Library',
          showsCancelButton: true,
          showsScopeBar: true,
          scopeTitles: const <String>['All', 'Native', 'Composed'],
          selectedScopeIndex: _scope,
          onScopeChanged: (int i) => setState(() => _scope = i),
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout('scope ${<String>['All', 'Native', 'Composed'][_scope]}'),
      ],
    );
  }
}

/// `CupertinoTokenField`: a real `NSTokenField`, the control that turns typed
/// text into discrete objects.
class TokenFieldDemo extends StatefulWidget {
  /// Creates the demo.
  const TokenFieldDemo({super.key});

  @override
  State<TokenFieldDemo> createState() => _TokenFieldDemoState();
}

class _TokenFieldDemoState extends State<TokenFieldDemo> {
  List<String> _tokens = <String>['ada@example.com', 'grace@example.com'];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoTokenField(
          tokens: _tokens,
          placeholder: 'Type a comma to commit one',
          tokenizingCharacters: ',',
          completions: const <String>[
            'ada@example.com',
            'grace@example.com',
            'alan@example.com',
          ],
          onChanged: (List<String> t) => setState(() => _tokens = t),
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout('${_tokens.length} tokens'),
      ],
    );
  }
}

/// `CupertinoComboBox`: a real `NSComboBox` — a text field with a list
/// attached, which UIKit has no answer to at all.
class ComboBoxDemo extends StatefulWidget {
  /// Creates the demo.
  const ComboBoxDemo({super.key});

  @override
  State<ComboBoxDemo> createState() => _ComboBoxDemoState();
}

class _ComboBoxDemoState extends State<ComboBoxDemo> {
  int _index = 1;

  static const List<String> _cities = <String>[
    'Cupertino',
    'Reykjavik',
    'Kyoto',
    'Lisbon',
    'Nairobi',
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoComboBox(
          items: _cities,
          selectedIndex: _index,
          completes: true,
          placeholder: 'City',
          onSelected: (int i) => setState(() => _index = i),
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout(_index >= 0 ? _cities[_index] : 'nothing chosen'),
      ],
    );
  }
}

/// A `CupertinoFormSection` of `CupertinoFormRow`s, which is how a settings
/// screen is built.
class FormSectionDemo extends StatefulWidget {
  /// Creates the demo.
  const FormSectionDemo({super.key});

  @override
  State<FormSectionDemo> createState() => _FormSectionDemoState();
}

class _FormSectionDemoState extends State<FormSectionDemo> {
  bool _sync = true;
  bool _cellular = false;

  @override
  Widget build(BuildContext context) {
    return CupertinoFormSection.insetGrouped(
      header: const Text('Sync'),
      children: <Widget>[
        CupertinoFormRow(
          prefix: const Text('iCloud'),
          child: CupertinoSwitch(
            value: _sync,
            onChanged: (bool v) => setState(() => _sync = v),
          ),
        ),
        CupertinoFormRow(
          prefix: const Text('Use cellular'),
          child: CupertinoSwitch(
            value: _cellular,
            onChanged: (bool v) => setState(() => _cellular = v),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Choosers
// ---------------------------------------------------------------------------

/// `CupertinoPopUpButton`: a real `NSPopUpButton`, running a real `NSMenu`.
class PopUpButtonDemo extends StatefulWidget {
  /// Creates the demo.
  const PopUpButtonDemo({super.key});

  @override
  State<PopUpButtonDemo> createState() => _PopUpButtonDemoState();
}

class _PopUpButtonDemoState extends State<PopUpButtonDemo> {
  int _index = 0;

  static const List<CupertinoNativeMenuItem> _items = <CupertinoNativeMenuItem>[
    CupertinoNativeMenuItem(title: 'Automatic', symbol: 'wand.and.stars'),
    CupertinoNativeMenuItem(title: 'Light', symbol: 'sun.max'),
    CupertinoNativeMenuItem(title: 'Dark', symbol: 'moon'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoPopUpButton(
          items: _items,
          selectedIndex: _index,
          onSelected: (int i) => setState(() => _index = i),
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout(_items[_index].title),
      ],
    );
  }
}

/// `CupertinoComboButton`: a real `NSComboButton`, the split button whose two
/// halves do different things. There is no UIKit equivalent.
class ComboButtonDemo extends StatefulWidget {
  /// Creates the demo.
  const ComboButtonDemo({super.key});

  @override
  State<ComboButtonDemo> createState() => _ComboButtonDemoState();
}

class _ComboButtonDemoState extends State<ComboButtonDemo> {
  String _last = 'nothing yet';

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoComboButton(
          title: 'Export',
          icon: CupertinoIcons.share,
          onPressed: () => setState(() => _last = 'Export'),
          items: <CupertinoNativeMenuItem>[
            CupertinoNativeMenuItem(
              title: 'Export as PDF',
              onPressed: () => setState(() => _last = 'PDF'),
            ),
            CupertinoNativeMenuItem(
              title: 'Export as PNG',
              onPressed: () => setState(() => _last = 'PNG'),
            ),
            const CupertinoNativeMenuItem.separator(),
            CupertinoNativeMenuItem(
              title: 'Delete',
              destructive: true,
              onPressed: () => setState(() => _last = 'Delete'),
            ),
          ],
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout('last: $_last'),
      ],
    );
  }
}

/// `CupertinoDatePicker`, which is a real `UIDatePicker` and a real
/// `NSDatePicker`.
class DatePickerDemo extends StatefulWidget {
  /// Creates the demo.
  const DatePickerDemo({super.key});

  @override
  State<DatePickerDemo> createState() => _DatePickerDemoState();
}

class _DatePickerDemoState extends State<DatePickerDemo> {
  DateTime _date = DateTime(2026, 12, 5, 9, 41);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 190.0,
      child: CupertinoDatePicker(
        mode: CupertinoDatePickerMode.dateAndTime,
        initialDateTime: _date,
        onDateTimeChanged: (DateTime d) => setState(() => _date = d),
      ),
    );
  }
}

/// `CupertinoPicker`: the drum, which on iOS is a real `UIPickerView`.
class PickerDemo extends StatefulWidget {
  /// Creates the demo.
  const PickerDemo({super.key});

  @override
  State<PickerDemo> createState() => _PickerDemoState();
}

class _PickerDemoState extends State<PickerDemo> {
  int _index = 2;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 160.0,
      child: CupertinoPicker(
        itemExtent: 32.0,
        scrollController: FixedExtentScrollController(initialItem: _index),
        onSelectedItemChanged: (int i) => setState(() => _index = i),
        children: const <Widget>[
          Center(child: Text('Mercury')),
          Center(child: Text('Venus')),
          Center(child: Text('Earth')),
          Center(child: Text('Mars')),
          Center(child: Text('Jupiter')),
        ],
      ),
    );
  }
}

/// `CupertinoTimerPicker`, the countdown drum.
class TimerPickerDemo extends StatefulWidget {
  /// Creates the demo.
  const TimerPickerDemo({super.key});

  @override
  State<TimerPickerDemo> createState() => _TimerPickerDemoState();
}

class _TimerPickerDemoState extends State<TimerPickerDemo> {
  Duration _duration = const Duration(minutes: 12);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 160.0,
      child: CupertinoTimerPicker(
        mode: CupertinoTimerPickerMode.hm,
        initialTimerDuration: _duration,
        onTimerDurationChanged: (Duration d) => setState(() => _duration = d),
      ),
    );
  }
}

/// `CupertinoCalendarView`: a real `NSDatePicker` in its graphical style, the
/// month grid a Mac shows.
class CalendarViewDemo extends StatefulWidget {
  /// Creates the demo.
  const CalendarViewDemo({super.key});

  @override
  State<CalendarViewDemo> createState() => _CalendarViewDemoState();
}

class _CalendarViewDemoState extends State<CalendarViewDemo> {
  DateTime _selected = DateTime(2026, 12, 5);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoCalendarView(
          selected: _selected,
          onSelected: (DateTime? d) => setState(() => _selected = d ?? _selected),
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout(
          '${_selected.year}-'
          '${_selected.month.toString().padLeft(2, '0')}-'
          '${_selected.day.toString().padLeft(2, '0')}',
        ),
      ],
    );
  }
}

/// `CupertinoMenuAnchor`, which on macOS pops a real `NSMenu` — keyboard
/// navigation, type-to-select and the system's own submenu timing included.
class MenuAnchorDemo extends StatefulWidget {
  /// Creates the demo.
  const MenuAnchorDemo({super.key});

  @override
  State<MenuAnchorDemo> createState() => _MenuAnchorDemoState();
}

class _MenuAnchorDemoState extends State<MenuAnchorDemo> {
  String _last = 'nothing yet';

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoMenuAnchor(
          menuChildren: <Widget>[
            CupertinoMenuItem(
              leading: const CupertinoIcon.symbol('doc.on.doc'),
              onPressed: () => setState(() => _last = 'Duplicate'),
              child: const Text('Duplicate'),
            ),
            CupertinoMenuItem(
              leading: const CupertinoIcon.symbol('pencil'),
              onPressed: () => setState(() => _last = 'Rename'),
              child: const Text('Rename'),
            ),
            const CupertinoMenuDivider(),
            CupertinoMenuItem(
              isDestructiveAction: true,
              onPressed: () => setState(() => _last = 'Delete'),
              child: const Text('Delete'),
            ),
          ],
          builder: (BuildContext context, MenuController controller, Widget? child) {
            return CupertinoButton.tinted(
              onPressed: () => controller.isOpen ? controller.close() : controller.open(),
              child: const Text('Actions'),
            );
          },
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout('last: $_last'),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// System panels
// ---------------------------------------------------------------------------

/// The alert, which on both platforms is the system's own.
class AlertDemo extends StatefulWidget {
  /// Creates the demo.
  const AlertDemo({super.key});

  @override
  State<AlertDemo> createState() => _AlertDemoState();
}

class _AlertDemoState extends State<AlertDemo> {
  String _last = 'nothing yet';

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DemoRow(
          spacing: ShowcaseSpacing.md,
          children: <Widget>[
            CupertinoButton.tinted(
              onPressed: () async {
                final String? answer = await showCupertinoDialog<String>(
                  context: context,
                  builder: (BuildContext context) => CupertinoAlertDialog(
                    title: const Text('Discard changes?'),
                    content: const Text('This cannot be undone.'),
                    actions: <Widget>[
                      CupertinoDialogAction(
                        onPressed: () => Navigator.of(context).pop('Cancel'),
                        isDefaultAction: true,
                        child: const Text('Cancel'),
                      ),
                      CupertinoDialogAction(
                        onPressed: () => Navigator.of(context).pop('Discard'),
                        isDestructiveAction: true,
                        child: const Text('Discard'),
                      ),
                    ],
                  ),
                );
                if (mounted) {
                  setState(() => _last = answer ?? 'dismissed');
                }
              },
              child: const Text('Alert'),
            ),
            CupertinoButton(
              onPressed: () async {
                final String? answer = await showCupertinoModalPopup<String>(
                  context: context,
                  builder: (BuildContext context) => CupertinoActionSheet(
                    title: const Text('Export'),
                    actions: <Widget>[
                      CupertinoActionSheetAction(
                        onPressed: () => Navigator.of(context).pop('PDF'),
                        child: const Text('PDF'),
                      ),
                      CupertinoActionSheetAction(
                        onPressed: () => Navigator.of(context).pop('PNG'),
                        child: const Text('PNG'),
                      ),
                    ],
                    cancelButton: CupertinoActionSheetAction(
                      onPressed: () => Navigator.of(context).pop('Cancel'),
                      child: const Text('Cancel'),
                    ),
                  ),
                );
                if (mounted) {
                  setState(() => _last = answer ?? 'dismissed');
                }
              },
              child: const Text('Action sheet'),
            ),
          ],
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout('chose: $_last'),
      ],
    );
  }
}

/// The share sheet, the colour panel and the font panel: three system
/// interfaces this package presents and never imitates.
class PresenterDemo extends StatefulWidget {
  /// Creates the demo.
  const PresenterDemo({super.key});

  @override
  State<PresenterDemo> createState() => _PresenterDemoState();
}

class _PresenterDemoState extends State<PresenterDemo> {
  String _last = 'nothing yet';
  CupertinoColorPickerHandle? _colorPicker;

  @override
  void dispose() {
    unawaited(_colorPicker?.dismiss());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DemoRow(
          spacing: ShowcaseSpacing.md,
          children: <Widget>[
            CupertinoButton.tinted(
              onPressed: () async {
                final CupertinoShareResult? result = await CupertinoShareSheet.show(
                  context,
                  items: <CupertinoShareItem>[
                    CupertinoShareItem.text('cupertino_ui_alt, but truly native.'),
                    CupertinoShareItem.link(
                      Uri.parse('https://github.com/AdamMusa/cupertino_ui_alt'),
                    ),
                  ],
                  subject: 'cupertino_ui_alt',
                );
                if (mounted) {
                  setState(
                    () => _last = result == null
                        ? 'no share sheet here'
                        : (result.completed ? 'shared' : 'cancelled'),
                  );
                }
              },
              child: const Text('Share'),
            ),
            CupertinoButton(
              onPressed: () {
                unawaited(_colorPicker?.dismiss());
                _colorPicker = CupertinoColorPicker.show(
                  context,
                  initialColor: CupertinoColors.systemIndigo,
                  onChanged: (Color c) => setState(
                    () => _last =
                        'colour #'
                        '${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
                  ),
                );
                if (_colorPicker == null) {
                  setState(() => _last = 'no colour panel here');
                }
              },
              child: const Text('Colour panel'),
            ),
            CupertinoButton(
              onPressed: () async {
                final List<String>? paths = await CupertinoFilePicker.openFiles(context);
                if (mounted) {
                  setState(
                    () => _last = paths == null
                        ? 'no file picker here'
                        : (paths.isEmpty ? 'cancelled' : '${paths.length} file(s)'),
                  );
                }
              },
              child: const Text('Open files'),
            ),
          ],
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout(_last),
      ],
    );
  }
}

/// `CupertinoPasteButton`: a real `UIPasteControl`, the only button iOS lets
/// an app use to read the clipboard without the paste banner.
class PasteButtonDemo extends StatefulWidget {
  /// Creates the demo.
  const PasteButtonDemo({super.key});

  @override
  State<PasteButtonDemo> createState() => _PasteButtonDemoState();
}

class _PasteButtonDemoState extends State<PasteButtonDemo> {
  String _last = 'nothing pasted';

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoPasteButton(
          onPasted: (List<String> items) => setState(
            () => _last = items.isEmpty ? 'nothing readable' : items.first,
          ),
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout(_last),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Structure
// ---------------------------------------------------------------------------

/// `CupertinoBox`: a real `NSBox`, which is what SwiftUI calls a `GroupBox`.
class BoxDemo extends StatelessWidget {
  /// Creates the demo.
  const BoxDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CupertinoBox(
          title: 'Appearance',
          child: Padding(
            padding: const EdgeInsets.all(ShowcaseSpacing.md),
            child: Text(
              'AppKit draws the border, the title band and the separator rule.',
              style: ShowcaseText.body(context),
            ),
          ),
        ),
        const SizedBox(height: ShowcaseSpacing.md),
        const CupertinoBox(style: CupertinoBoxStyle.separator),
      ],
    );
  }
}

/// `CupertinoGlassContainer`: one `NSGlassEffectContainerView`, with the panels
/// placed from measured Flutter rects so that neighbours merge.
class GlassContainerDemo extends StatefulWidget {
  /// Creates the demo.
  const GlassContainerDemo({super.key});

  @override
  State<GlassContainerDemo> createState() => _GlassContainerDemoState();
}

class _GlassContainerDemoState extends State<GlassContainerDemo> {
  double _spacing = 26.0;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoGlassContainer(
          spacing: _spacing,
          childSpacing: 8.0,
          cornerRadius: 22.0,
          panelPadding: const EdgeInsets.all(10.0),
          children: const <Widget>[
            CupertinoIcon.symbol('chevron.backward', size: 20.0),
            CupertinoIcon.symbol('chevron.forward', size: 20.0),
            CupertinoIcon.symbol('arrow.clockwise', size: 20.0),
          ],
        ),
        const SizedBox(height: ShowcaseSpacing.md),
        SizedBox(
          width: 220.0,
          child: CupertinoSlider(
            value: _spacing,
            max: 40.0,
            onChanged: (double v) => setState(() => _spacing = v),
          ),
        ),
        DemoReadout('spacing ${_spacing.toStringAsFixed(0)}, gap 8'),
      ],
    );
  }
}

/// A `CupertinoListSection` of `CupertinoListTile`s.
class ListSectionDemo extends StatelessWidget {
  /// Creates the demo.
  const ListSectionDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoListSection.insetGrouped(
      header: const Text('Library'),
      children: const <Widget>[
        CupertinoListTile(
          leading: CupertinoIcon.symbol('square.stack.3d.up'),
          title: Text('Components'),
          additionalInfo: Text('38'),
          trailing: CupertinoListTileChevron(),
        ),
        CupertinoListTile(
          leading: CupertinoIcon.symbol('checkmark.seal'),
          title: Text('Parity'),
          additionalInfo: Text('7828'),
          trailing: CupertinoListTileChevron(),
        ),
      ],
    );
  }
}

/// `CupertinoExpansionTile`, the row that opens in place.
class ExpansionTileDemo extends StatelessWidget {
  /// Creates the demo.
  const ExpansionTileDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoListSection.insetGrouped(
      children: <Widget>[
        CupertinoExpansionTile(
          title: const Text('Advanced'),
          child: Padding(
            padding: const EdgeInsets.all(ShowcaseSpacing.md),
            child: Text(
              'The chevron turns under the click rather than a frame later.',
              style: ShowcaseText.body(context),
            ),
          ),
        ),
      ],
    );
  }
}

/// `CupertinoToolbar`: a real `UIToolbar`, with the system's own item metrics.
class ToolbarDemo extends StatefulWidget {
  /// Creates the demo.
  const ToolbarDemo({super.key});

  @override
  State<ToolbarDemo> createState() => _ToolbarDemoState();
}

class _ToolbarDemoState extends State<ToolbarDemo> {
  String _last = 'nothing yet';

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoToolbar(
          items: <CupertinoToolbarItem>[
            CupertinoToolbarItem(
              icon: CupertinoIcons.delete,
              onPressed: () => setState(() => _last = 'Delete'),
            ),
            const CupertinoToolbarItem.flexibleSpace(),
            CupertinoToolbarItem(
              icon: CupertinoIcons.share,
              onPressed: () => setState(() => _last = 'Share'),
            ),
            const CupertinoToolbarItem.flexibleSpace(),
            CupertinoToolbarItem(
              label: 'Done',
              style: CupertinoToolbarItemStyle.done,
              onPressed: () => setState(() => _last = 'Done'),
            ),
          ],
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout('last: $_last'),
      ],
    );
  }
}

/// `CupertinoTabBar`, which is a real `UITabBar` on iOS.
class TabBarDemo extends StatefulWidget {
  /// Creates the demo.
  const TabBarDemo({super.key});

  @override
  State<TabBarDemo> createState() => _TabBarDemoState();
}

class _TabBarDemoState extends State<TabBarDemo> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return CupertinoTabBar(
      currentIndex: _index,
      onTap: (int i) => setState(() => _index = i),
      items: const <BottomNavigationBarItem>[
        BottomNavigationBarItem(
          icon: CupertinoIcon.symbol('slider.horizontal.3'),
          label: 'Controls',
        ),
        BottomNavigationBarItem(
          icon: CupertinoIcon.symbol('square.grid.2x2'),
          label: 'Icons',
        ),
        BottomNavigationBarItem(
          icon: CupertinoIcon.symbol('calendar'),
          label: 'Pickers',
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Content
// ---------------------------------------------------------------------------

/// `CupertinoIcon`, which draws the SF Symbol itself rather than a glyph from
/// a font.
class IconDemo extends StatelessWidget {
  /// Creates the demo.
  const IconDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DemoRow(
          spacing: ShowcaseSpacing.lg,
          children: <Widget>[
            CupertinoIcon.symbol('bolt.heart.fill', size: 30.0, color: CupertinoColors.systemPink),
            CupertinoIcon.symbol('cloud.sun.rain', size: 30.0),
            CupertinoIcon.symbol(
              'figure.run',
              size: 30.0,
              weight: 700.0,
              color: CupertinoColors.systemGreen,
            ),
            CupertinoIcon.symbol('sparkles', size: 30.0, color: CupertinoColors.systemIndigo),
          ],
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        const DemoReadout('Every weight and scale the system has, no font needed'),
      ],
    );
  }
}

/// `CupertinoContentUnavailableView`: the real empty state, with the system's
/// own layout and its built-in search preset.
class ContentUnavailableDemo extends StatelessWidget {
  /// Creates the demo.
  const ContentUnavailableDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 180.0,
      child: CupertinoContentUnavailableView(
        icon: CupertinoIcons.tray,
        text: 'No components',
        secondaryText: 'Pick a category in the sidebar to see what is here.',
      ),
    );
  }
}

/// `CupertinoMapView`: a real `MKMapView`.
class MapViewDemo extends StatelessWidget {
  /// Creates the demo.
  const MapViewDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 220.0,
      child: ClipRRect(
        borderRadius: ShowcaseRadius.smallAll,
        child: CupertinoMapView(
          region: const CupertinoMapRegion(
            center: CupertinoMapCoordinate(latitude: 37.3349, longitude: -122.0090),
            latitudeSpan: 0.02,
            longitudeSpan: 0.02,
          ),
          annotations: const <CupertinoMapAnnotation>[
            CupertinoMapAnnotation(
              id: 'apple-park',
              coordinate: CupertinoMapCoordinate(
                latitude: 37.3349,
                longitude: -122.0090,
              ),
              title: 'Apple Park',
            ),
          ],
        ),
      ),
    );
  }
}

/// `CupertinoWebView`: a real `WKWebView`, which is the only web engine either
/// platform will run.
class WebViewDemo extends StatelessWidget {
  /// Creates the demo.
  const WebViewDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 220.0,
      child: ClipRRect(
        borderRadius: ShowcaseRadius.smallAll,
        child: CupertinoWebView.html(
          html: '''
<!doctype html>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
  /* The web view reads the system appearance itself: switch the Mac between
     light and dark and this page follows without the app telling it to. */
  :root { color-scheme: light dark; }
  body { font: 16px -apple-system, system-ui; margin: 0; padding: 28px;
         color: #1c1c1e; background: #fff; }
  h1 { font-size: 22px; margin: 0 0 8px; letter-spacing: -0.4px; }
  p { margin: 0; color: #636366; line-height: 1.5; }
  code { font: 13px ui-monospace, "SF Mono", Menlo, monospace; }
  @media (prefers-color-scheme: dark) {
    body { color: #f2f2f7; background: #1c1c1e; }
    p { color: #98989d; }
  }
</style>
<h1>A real WKWebView</h1>
<p>Rendered by the system web engine, embedded as a platform view. This page
reads <code>prefers-color-scheme</code> straight from the OS.</p>
''',
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Mac specials
// ---------------------------------------------------------------------------

/// `CupertinoHelpButton` and `CupertinoDisclosureButton`, both an `NSButton`
/// wearing a bezel style.
class MacButtonsDemo extends StatefulWidget {
  /// Creates the demo.
  const MacButtonsDemo({super.key});

  @override
  State<MacButtonsDemo> createState() => _MacButtonsDemoState();
}

class _MacButtonsDemoState extends State<MacButtonsDemo> {
  bool _open = false;
  int _help = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DemoRow(
          spacing: ShowcaseSpacing.xl,
          children: <Widget>[
            CupertinoHelpButton(onPressed: () => setState(() => _help += 1)),
            CupertinoDisclosureButton(
              expanded: _open,
              onChanged: (bool v) => setState(() => _open = v),
            ),
            CupertinoDisclosureButton(
              expanded: _open,
              style: CupertinoDisclosureButtonStyle.bezeled,
              semanticsLabel: 'Advanced',
              onChanged: (bool v) => setState(() => _open = v),
            ),
          ],
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout('${_open ? 'expanded' : 'collapsed'}, help pressed $_help'),
      ],
    );
  }
}

/// `CupertinoScrubber`: a real `NSScrubber`, the control the Touch Bar was
/// built out of and which AppKit kept for ordinary windows.
class ScrubberDemo extends StatefulWidget {
  /// Creates the demo.
  const ScrubberDemo({super.key});

  @override
  State<ScrubberDemo> createState() => _ScrubberDemoState();
}

class _ScrubberDemoState extends State<ScrubberDemo> {
  int _index = 2;

  static const List<CupertinoScrubberItem> _items = <CupertinoScrubberItem>[
    CupertinoScrubberItem.text('Mon'),
    CupertinoScrubberItem.text('Tue'),
    CupertinoScrubberItem.text('Wed'),
    CupertinoScrubberItem.text('Thu'),
    CupertinoScrubberItem.text('Fri'),
    CupertinoScrubberItem.text('Sat'),
    CupertinoScrubberItem.text('Sun'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: 260.0,
          // No selection style passed, deliberately: the ring below is the
          // widget's declared default, and the other of AppKit's two styles
          // draws nothing in a window.
          child: CupertinoScrubber(
            items: _items,
            selectedIndex: _index,
            onSelectedIndexChanged: (int i) => setState(() => _index = i),
          ),
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout('${_items[_index].title}, index $_index'),
      ],
    );
  }
}

/// `CupertinoPathControl`: a real `NSPathControl`, which shows a file's place
/// in the filesystem the way the Finder does.
class PathControlDemo extends StatefulWidget {
  /// Creates the demo.
  const PathControlDemo({super.key});

  @override
  State<PathControlDemo> createState() => _PathControlDemoState();
}

class _PathControlDemoState extends State<PathControlDemo> {
  String _last = 'none yet';

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CupertinoPathControl(
          path: '/System/Library/CoreServices',
          onClicked: (int index, String path) => setState(() => _last = path),
        ),
        const SizedBox(height: ShowcaseSpacing.sm),
        DemoReadout('clicked: $_last'),
      ],
    );
  }
}
