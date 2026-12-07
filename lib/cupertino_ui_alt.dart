// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// The Flutter Cupertino Design library, rendered by real native controls.
///
/// To use, import `package:cupertino_ui_alt/cupertino_ui_alt.dart`.
///
/// This library mirrors [`package:cupertino_ui`](https://pub.dev/packages/cupertino_ui)
/// exactly: every class, constructor parameter and behaviour is the same, and
/// upstream's own test suite runs against it unmodified. Swapping a project
/// over is a one-line import change.
///
/// What differs is what reaches the screen. Where iOS or macOS has a real
/// system control for a widget, that control is embedded instead of being
/// painted by Flutter — a [CupertinoSwitch] is a `UISwitch` on iOS and an
/// `NSSwitch` on macOS. Widgets with no native counterpart, and any widget
/// configured in a way the native control cannot express, keep upstream's
/// Flutter-painted implementation, so nothing is ever silently dropped.
///
/// See [CupertinoNativeBackend] for what has a native backend on which
/// platform, and [CupertinoNativeRendering] to pin a subtree to one or the
/// other.
///
/// This library is designed for apps that run on iOS. For apps that may also
/// run on other operating systems, we encourage use of other widgets, for
/// example the [Material
/// Design](https://docs.flutter.dev/ui/widgets/material) set.
///
/// Learn more about Cupertino widgets on the [Flutter YouTube channel](https://www.youtube.com/watch?v=3PdUaidHc-E).
///
/// See also:
///
///  * [flutter.dev/widgets/cupertino](https://docs.flutter.dev/ui/widgets/cupertino)
///    for a catalog of all Cupertino widgets.
///  * [flutter.dev/widgets](https://docs.flutter.dev/ui/widgets)
///    for a catalog of commonly-used Flutter widgets.
/// @docImport 'package:intl/intl.dart';
library cupertino_ui_alt;

export 'package:flutter/widgets.dart';

export 'src/activity_indicator.dart';
export 'src/adaptive_text_selection_toolbar.dart';
export 'src/app.dart';
export 'src/bottom_tab_bar.dart';
export 'src/button.dart';
export 'src/checkbox.dart';
export 'src/colors.dart';
export 'src/constants.dart';
export 'src/context_menu.dart';
export 'src/context_menu_action.dart';
export 'src/cupertino_focus_halo.dart';
export 'src/date_picker.dart';
export 'src/debug.dart';
export 'src/desktop_text_selection.dart';
export 'src/desktop_text_selection_toolbar.dart';
export 'src/desktop_text_selection_toolbar_button.dart';
export 'src/dialog.dart';
export 'src/expansion_tile.dart';
export 'src/form_row.dart';
export 'src/form_section.dart';
export 'src/global_cupertino_localizations.dart';
export 'src/icon_theme_data.dart';
export 'src/icons.dart';
export 'src/interface_level.dart';
export 'src/l10n/generated_cupertino_localizations.dart';
export 'src/list_section.dart';
export 'src/list_tile.dart';
export 'src/localizations.dart';
export 'src/magnifier.dart';
export 'src/menu_anchor.dart';
export 'src/migration_utility.dart';
export 'src/nav_bar.dart';
export 'src/page_scaffold.dart';
export 'src/picker.dart';
export 'src/radio.dart';
export 'src/refresh.dart';
export 'src/route.dart';
export 'src/scrollbar.dart';
export 'src/search_field.dart';
export 'src/segmented_control.dart';
export 'src/sheet.dart';
export 'src/slider.dart';
export 'src/sliding_segmented_control.dart';
export 'src/spell_check_suggestions_toolbar.dart';
export 'src/switch.dart';
export 'src/tab_scaffold.dart';
export 'src/tab_view.dart';
export 'src/text_field.dart';
export 'src/text_form_field_row.dart';
export 'src/text_selection.dart';
export 'src/text_selection_toolbar.dart';
export 'src/text_selection_toolbar_button.dart';
export 'src/text_theme.dart';
export 'src/theme.dart';
export 'src/thumb_painter.dart';

// The native backend. These have no counterpart in package:cupertino_ui; they
// are the only additions to its API surface.
export 'src/native/backends/native_material.dart' show CupertinoNativeMaterial;
export 'src/native/cupertino_box.dart'
    show CupertinoBox, CupertinoBoxStyle, CupertinoBoxTitlePosition;
export 'src/native/cupertino_calendar_view.dart' show CupertinoCalendarView;
export 'src/native/cupertino_color_picker.dart'
    show CupertinoColorPicker, CupertinoColorPickerHandle;
export 'src/native/cupertino_color_well.dart' show CupertinoColorWell;
export 'src/native/cupertino_disclosure_button.dart'
    show CupertinoDisclosureButton, CupertinoDisclosureButtonStyle;
export 'src/native/cupertino_content_unavailable_view.dart'
    show CupertinoContentUnavailableAlignment, CupertinoContentUnavailableView;
export 'src/native/cupertino_combo_button.dart'
    show CupertinoComboButton, CupertinoComboButtonStyle;
export 'src/native/cupertino_combo_box.dart' show CupertinoComboBox;
export 'src/native/cupertino_drawer.dart';
export 'src/native/cupertino_file_picker.dart'
    show CupertinoFilePicker, CupertinoFilePickerPath;
export 'src/native/cupertino_font_picker.dart'
    show CupertinoFontPicker, CupertinoFontPickerHandle, CupertinoFontSelection;
export 'src/native/cupertino_glass_container.dart'
    show CupertinoGlassContainer, CupertinoGlassStyle, kCupertinoGlassPanelCornerRadius;
export 'src/native/cupertino_scrubber.dart'
    show
        CupertinoScrubber,
        CupertinoScrubberItem,
        CupertinoScrubberItemAlignment,
        CupertinoScrubberLayout,
        CupertinoScrubberMode,
        CupertinoScrubberSelectionStyle,
        kCupertinoScrubberHeight,
        kCupertinoScrubberItemWidth;
export 'src/native/cupertino_help_button.dart' show CupertinoHelpButton;
export 'src/native/cupertino_keyboard_accessory.dart'
    show CupertinoKeyboardAccessory, CupertinoKeyboardAccessoryHandle;
export 'src/native/cupertino_level_indicator.dart'
    show
        CupertinoLevelIndicator,
        CupertinoLevelIndicatorStyle,
        CupertinoLevelIndicatorTickMarkPosition;
export 'src/native/cupertino_map_view.dart'
    show
        CupertinoMapAnnotation,
        CupertinoMapCoordinate,
        CupertinoMapRegion,
        CupertinoMapType,
        CupertinoMapView;
export 'src/native/cupertino_page_control.dart'
    show CupertinoPageControl, CupertinoPageControlBackgroundStyle;
export 'src/native/cupertino_paste_button.dart'
    show CupertinoPasteButton, CupertinoPasteButtonDisplayMode;
export 'src/native/cupertino_path_control.dart'
    show CupertinoPathComponentCallback, CupertinoPathControl, CupertinoPathControlStyle;
export 'src/native/cupertino_photo_picker.dart'
    show CupertinoPhotoFilter, CupertinoPhotoPicker;
export 'src/native/cupertino_pop_up_button.dart' show CupertinoPopUpButton;
export 'src/native/cupertino_search_bar.dart'
    show CupertinoSearchBar, CupertinoSearchBarStyle;
export 'src/native/cupertino_share_sheet.dart'
    show CupertinoShareItem, CupertinoShareResult, CupertinoShareSheet;
export 'src/native/cupertino_stepper.dart' show CupertinoStepper;
export 'src/native/cupertino_token_field.dart'
    show CupertinoTokenField, CupertinoTokenStyle;
export 'src/native/cupertino_toolbar.dart'
    show
        CupertinoToolbar,
        CupertinoToolbarItem,
        CupertinoToolbarItemKind,
        CupertinoToolbarItemStyle;
export 'src/native/cupertino_web_view.dart'
    show
        CupertinoWebHistoryChangedCallback,
        CupertinoWebNavigationFailedCallback,
        CupertinoWebNavigationFinishedCallback,
        CupertinoWebView,
        CupertinoWebViewController;
export 'src/native/cupertino_icon.dart';
export 'src/native/native_backend.dart'
    show CupertinoNativeBackend, CupertinoNativeRendering, CupertinoNativeRenderingMode;
export 'src/native/native_control.dart'
    show CupertinoNativeControl, CupertinoOSVersion;
export 'src/native/native_menu.dart' show CupertinoNativeMenuItem;
export 'src/native/native_system.dart'
    show CupertinoHapticStyle, CupertinoNativeSystem, CupertinoSystemBar;
export 'src/native/sf_symbol_composites.dart'
    show CupertinoSymbolComposite, kSfSymbolComposites;
export 'src/native/sf_symbols.dart'
    show
        CupertinoIconLabel,
        CupertinoSfSymbols,
        CupertinoSymbolScale,
        CupertinoSymbolWeight;
