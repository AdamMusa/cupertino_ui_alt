// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Generates lib/src/native/sf_symbol_names.g.dart, which maps the code point
// of every CupertinoIcons constant to the name of the SF Symbol that draws the
// same thing.
//
// Run on a Mac, from the package root:
//
//   dart tool/gen_sf_symbols.dart
//
// Why a generator rather than a checked-in table: CupertinoIcons has 1322
// constants, and a hand-written table of that size would rot the first time
// upstream adds a glyph. Two of the three mappings here are mechanical, and
// both are derived from data rather than from memory:
//
//  1. Everything after upstream's "BEGIN GENERATED SF SYMBOLS NAMES" marker was
//     generated from the SF Symbols 1.0 catalogue, so each constant's Dart name
//     is the symbol's name with the dots turned into underscores -- except that
//     cupertino_icons also dropped every ".and." segment, so
//     `antenna.radiowaves.left.and.right` arrived as
//     `antenna_radiowaves_left_right`. Rather than guess the segment back in,
//     this reads the real catalogue off the host (CoreGlyphs.bundle, which
//     ships with macOS) and matches each constant against it.
//  2. The 138 constants before that marker predate SF Symbols and are named for
//     what they look like (`left_chevron`, `profile_circled`), as are 138 of the
//     later ones that cupertino_icons renamed editorially (`chat_bubble`,
//     `chevron_back`). Those cannot be derived, so they are listed in
//     _handWrittenAliases below -- and every entry is checked against the
//     catalogue before it is emitted, so a typo fails the build rather than
//     shipping an icon that silently renders nothing.
//
// A name that resolves here can still be unavailable at run time, because some
// of the symbols these constants correspond to arrived after SF Symbols 1.0.
// That is handled on the other side: when `UIImage(systemName:)` comes back nil
// the native view reports it and CupertinoIcon falls back to the bundled font
// glyph. This generator does not filter by availability, because the floor
// depends on the deployment target rather than on this table.
import 'dart:convert';
import 'dart:io';

/// Where macOS keeps the SF Symbols catalogue.
///
/// `name_availability.plist` is a dictionary with a `symbols` key mapping every
/// symbol name to the release it arrived in. We only need the names.
const String _catalogPath =
    '/System/Library/CoreServices/CoreGlyphs.bundle/Contents/Resources/'
    'name_availability.plist';

/// Constants whose Dart name is not the SF Symbol name with dots swapped for
/// underscores, and so cannot be resolved mechanically.
///
/// Keyed by the `CupertinoIcons` constant name. Every value is verified to exist
/// in the host catalogue before anything is written.
const Map<String, String> _handWrittenAliases = <String, String>{
  'add': 'plus',
  'add_circled': 'plus.circle',
  'add_circled_solid': 'plus.circle.fill',
  'arrow_up_left_arrow_down_right': 'arrow.up.left.and.arrow.down.right',
  'back': 'chevron.backward',
  'bars': 'line.horizontal.3',
  'battery_25_percent': 'battery.25',
  'battery_75_percent': 'battery.75',
  'battery_charging': 'battery.100.bolt',
  'battery_empty': 'battery.0',
  'battery_full': 'battery.100',
  'bell': 'bell',
  'bell_solid': 'bell.fill',
  'bitcoin': 'bitcoinsign',
  'bitcoin_circle': 'bitcoinsign.circle',
  'bitcoin_circle_fill': 'bitcoinsign.circle.fill',
  'book': 'book',
  'book_solid': 'book.fill',
  'bookmark': 'bookmark',
  'bookmark_solid': 'bookmark.fill',
  'brightness': 'sun.max',
  'brightness_solid': 'sun.max.fill',
  'bus': 'bus',
  'calendar_today': 'calendar',
  'car': 'car',
  'car_detailed': 'car.fill',
  'chart_bar_alt_fill': 'chart.bar.xaxis',
  'chat_bubble': 'bubble.left',
  'chat_bubble_2': 'bubble.left.and.bubble.right',
  'chat_bubble_2_fill': 'bubble.left.and.bubble.right.fill',
  'chat_bubble_fill': 'bubble.left.fill',
  'chat_bubble_text': 'text.bubble',
  'chat_bubble_text_fill': 'text.bubble.fill',
  'check_mark': 'checkmark',
  'check_mark_circled': 'checkmark.circle',
  'check_mark_circled_solid': 'checkmark.circle.fill',
  'checkmark_alt': 'checkmark',
  'checkmark_alt_circle': 'checkmark.circle',
  'checkmark_alt_circle_fill': 'checkmark.circle.fill',
  'chevron_back': 'chevron.backward',
  'circle': 'circle',
  'circle_filled': 'circle.fill',
  'clear': 'xmark',
  'clear_circled': 'xmark.circle',
  'clear_circled_solid': 'xmark.circle.fill',
  'clear_thick': 'xmark',
  'clear_thick_circled': 'xmark.circle',
  'clock': 'clock',
  'clock_solid': 'clock.fill',
  'cloud_download': 'icloud.and.arrow.down',
  'cloud_download_fill': 'icloud.and.arrow.down.fill',
  'cloud_upload': 'icloud.and.arrow.up',
  'cloud_upload_fill': 'icloud.and.arrow.up.fill',
  'collections': 'rectangle.stack',
  'collections_solid': 'rectangle.stack.fill',
  'color_filter': 'camera.filters',
  'compass': 'safari',
  'compass_fill': 'safari.fill',
  'conversation_bubble': 'bubble.left',
  'create': 'square.and.pencil',
  'create_solid': 'square.and.pencil',
  'delete': 'trash',
  'delete_simple': 'xmark',
  'delete_solid': 'trash.fill',
  'device_desktop': 'desktopcomputer',
  'device_laptop': 'laptopcomputer',
  'device_phone_landscape': 'iphone.landscape',
  'device_phone_portrait': 'iphone',
  'doc_text_search': 'doc.text.magnifyingglass',
  'double_music_note': 'music.note.list',
  'down_arrow': 'arrow.down',
  'download_circle': 'arrow.down.circle',
  'download_circle_fill': 'arrow.down.circle.fill',
  'ellipsis': 'ellipsis',
  'ellipsis_vertical': 'ellipsis',
  'ellipsis_vertical_circle': 'ellipsis.circle',
  'ellipsis_vertical_circle_fill': 'ellipsis.circle.fill',
  'eye': 'eye',
  'eye_solid': 'eye.fill',
  'flag': 'flag',
  'folder': 'folder',
  'folder_open': 'folder',
  'folder_solid': 'folder.fill',
  'forward': 'chevron.forward',
  'fullscreen': 'arrow.up.left.and.arrow.down.right',
  'fullscreen_exit': 'arrow.down.right.and.arrow.up.left',
  'game_controller': 'gamecontroller',
  'game_controller_solid': 'gamecontroller.fill',
  'gamecontroller_alt_fill': 'gamecontroller.fill',
  'gear': 'gearshape',
  'gear_alt': 'gearshape',
  'gear_alt_fill': 'gearshape.fill',
  'gear_big': 'gearshape',
  'gear_solid': 'gearshape.fill',
  'gift_alt': 'gift',
  'gift_alt_fill': 'gift.fill',
  'group': 'person.3',
  'group_solid': 'person.3.fill',
  'heart': 'heart',
  'heart_solid': 'heart.fill',
  'home': 'house',
  'house_alt': 'house',
  'house_alt_fill': 'house.fill',
  'infinite': 'infinity',
  'info': 'info.circle',
  'layers': 'square.stack',
  'layers_alt': 'square.stack.3d.up',
  'layers_alt_fill': 'square.stack.3d.up.fill',
  'layers_fill': 'square.stack.fill',
  'left_chevron': 'chevron.left',
  'location': 'location',
  'mail': 'envelope',
  'mail_solid': 'envelope.fill',
  'map_pin': 'mappin',
  'map_pin_ellipse': 'mappin.and.ellipse',
  'map_pin_slash': 'mappin.slash',
  'mic': 'mic',
  'mic_off': 'mic.slash',
  'mic_solid': 'mic.fill',
  'minus_circled': 'minus.circle',
  'money_dollar': 'dollarsign',
  'money_dollar_circle': 'dollarsign.circle',
  'money_dollar_circle_fill': 'dollarsign.circle.fill',
  'money_euro': 'eurosign',
  'money_euro_circle': 'eurosign.circle',
  'money_euro_circle_fill': 'eurosign.circle.fill',
  'money_pound': 'sterlingsign',
  'money_pound_circle': 'sterlingsign.circle',
  'money_pound_circle_fill': 'sterlingsign.circle.fill',
  'money_rubl': 'rublesign',
  'money_rubl_circle': 'rublesign.circle',
  'money_rubl_circle_fill': 'rublesign.circle.fill',
  'money_yen': 'yensign',
  'money_yen_circle': 'yensign.circle',
  'money_yen_circle_fill': 'yensign.circle.fill',
  'move': 'arrow.up.and.down.and.arrow.left.and.right',
  'music_note': 'music.note',
  'music_note_2': 'music.note.list',
  'news': 'newspaper',
  'news_solid': 'newspaper.fill',
  'padlock': 'lock',
  'padlock_solid': 'lock.fill',
  'pause': 'pause',
  'pause_solid': 'pause.fill',
  'paw': 'pawprint',
  'paw_solid': 'pawprint.fill',
  'pen': 'pencil',
  'pencil': 'pencil',
  'person': 'person',
  'person_2_alt': 'person.2',
  'person_add': 'person.badge.plus',
  'person_add_solid': 'person.badge.plus.fill',
  'person_alt': 'person',
  'person_alt_circle': 'person.circle',
  'person_alt_circle_fill': 'person.circle.fill',
  'person_solid': 'person.fill',
  'phone': 'phone',
  'phone_solid': 'phone.fill',
  'photo_camera': 'camera',
  'photo_camera_solid': 'camera.fill',
  'piano': 'pianokeys',
  'placemark': 'mappin',
  'play_arrow': 'play',
  'play_arrow_solid': 'play.fill',
  'plus_circled': 'plus.circle',
  'profile_circled': 'person.crop.circle',
  'question': 'questionmark',
  'question_circle': 'questionmark.circle',
  'question_circle_fill': 'questionmark.circle.fill',
  'question_diamond': 'questionmark.diamond',
  'question_diamond_fill': 'questionmark.diamond.fill',
  'question_square': 'questionmark.square',
  'question_square_fill': 'questionmark.square.fill',
  'refresh': 'arrow.counterclockwise',
  'refresh_bold': 'arrow.counterclockwise',
  'refresh_circled': 'arrow.counterclockwise.circle',
  'refresh_circled_solid': 'arrow.counterclockwise.circle.fill',
  'refresh_thick': 'arrow.counterclockwise',
  'refresh_thin': 'arrow.counterclockwise',
  'reply': 'arrowshape.turn.up.left',
  'reply_all': 'arrowshape.turn.up.left.2',
  'reply_thick_solid': 'arrowshape.turn.up.left.fill',
  'resize': 'arrow.up.left.and.arrow.down.right',
  'resize_h': 'arrow.left.and.right',
  'resize_v': 'arrow.up.and.down',
  'restart': 'arrow.counterclockwise',
  'return_icon': 'return',
  'right_chevron': 'chevron.right',
  'scissors_alt': 'scissors',
  'search': 'magnifyingglass',
  'search_circle': 'magnifyingglass.circle',
  'search_circle_fill': 'magnifyingglass.circle.fill',
  'settings': 'gearshape',
  'settings_solid': 'gearshape.fill',
  'share': 'square.and.arrow.up',
  'share_solid': 'square.and.arrow.up.fill',
  'share_up': 'square.and.arrow.up',
  'shopping_cart': 'cart',
  'shuffle': 'shuffle',
  'shuffle_medium': 'shuffle',
  'shuffle_thick': 'shuffle',
  'sort_down': 'arrow.down',
  'sort_down_circle': 'arrow.down.circle',
  'sort_down_circle_fill': 'arrow.down.circle.fill',
  'sort_up': 'arrow.up',
  'sort_up_circle': 'arrow.up.circle',
  'sort_up_circle_fill': 'arrow.up.circle.fill',
  'square_arrow_left': 'arrow.left.square',
  'square_arrow_left_fill': 'arrow.left.square.fill',
  'square_arrow_right': 'arrow.right.square',
  'square_arrow_right_fill': 'arrow.right.square.fill',
  'square_favorites': 'star.square',
  'square_favorites_fill': 'star.square.fill',
  'square_list': 'list.bullet.rectangle',
  'square_pencil_fill': 'square.and.pencil',
  'switch_camera': 'arrow.triangle.2.circlepath.camera',
  'switch_camera_solid': 'arrow.triangle.2.circlepath.camera.fill',
  'tag': 'tag',
  'tag_solid': 'tag.fill',
  'tags': 'tag',
  'tags_solid': 'tag.fill',
  'tickets': 'ticket',
  'tickets_fill': 'ticket.fill',
  'time': 'clock',
  'time_solid': 'clock.fill',
  'timer_fill': 'timer',
  'today': 'calendar',
  'today_fill': 'calendar',
  'train_style_one': 'tram',
  'train_style_two': 'tram.fill',
  'up_arrow': 'arrow.up',
  'upload_circle': 'arrow.up.circle',
  'upload_circle_fill': 'arrow.up.circle.fill',
  'video_camera': 'video',
  'video_camera_solid': 'video.fill',
  'videocam': 'video',
  'videocam_circle': 'video.circle',
  'videocam_circle_fill': 'video.circle.fill',
  'videocam_fill': 'video.fill',
  'volume_down': 'speaker.wave.1',
  'volume_mute': 'speaker.slash',
  'volume_off': 'speaker.slash.fill',
  'volume_up': 'speaker.wave.3',
  'zoom_in': 'plus.magnifyingglass',
  'zoom_out': 'minus.magnifyingglass',

  // Glyphs whose cupertino_icons name has drifted far enough from the symbol's
  // that nothing mechanical finds it. Each was identified by looking the glyph
  // up in the catalogue by what it draws, and each is checked against the
  // catalogue below, so a rename in a later SF Symbols release fails the build
  // rather than shipping a symbol that is not there.
  'color_filter_fill': 'camera.filters',
  'doc_chart': 'chart.bar.doc.horizontal',
  'doc_chart_fill': 'chart.bar.doc.horizontal.fill',
  'graph_circle': 'chart.line.uptrend.xyaxis.circle',
  'graph_circle_fill': 'chart.line.uptrend.xyaxis.circle.fill',
  'lab_flask': 'flask',
  'lab_flask_solid': 'flask.fill',
  'loop_thick': 'arrow.2.squarepath',
  'music_albums': 'square.stack',
  'music_albums_fill': 'square.stack.fill',
  'square_favorites_alt': 'star.square',
  'square_favorites_alt_fill': 'star.square.fill',
  // cupertino_icons strips every `.and.` segment from an SF name, which is
  // what hides this one: the symbol is `square.fill.and.line.vertical.square.fill`.
  'square_fill_line_vertical_square_fill': 'square.fill.and.line.vertical.square.fill',
  'square_list_fill': 'square.fill.text.grid.1x2',
};

void main() {
  final Map<int, String> mechanical = <int, String>{};
  final Map<int, String> aliased = <int, String>{};

  final Set<String> catalog = _readCatalog();
  final Map<String, String> byCupertinoForm = _indexByCupertinoForm(catalog);

  final String source = File('lib/src/icons.dart').readAsStringSync();
  final int marker = source.indexOf('// BEGIN GENERATED SF SYMBOLS NAMES');
  if (marker < 0) {
    _fail(
      'Could not find the "BEGIN GENERATED SF SYMBOLS NAMES" marker in '
      'lib/src/icons.dart. Upstream may have restructured the file; read it '
      'before trusting this generator.',
    );
  }

  // Matches both forms the formatter produces:
  //   static const IconData alt = IconData(0xf4d7, fontFamily: ...);
  //   static const IconData alarm = IconData(
  //     0xf4d5,
  final RegExp declaration = RegExp(
    r'static const IconData ([a-z0-9_]+) = IconData\(\s*(0x[0-9a-fA-F]+)',
  );

  final List<String> badAliases = <String>[];
  for (final MapEntry<String, String> alias in _handWrittenAliases.entries) {
    if (!catalog.contains(alias.value)) {
      badAliases.add('${alias.key} -> ${alias.value}');
    }
  }
  if (badAliases.isNotEmpty) {
    _fail(
      'These hand-written aliases name a symbol this Mac does not have:\n'
      '  ${badAliases.join('\n  ')}\n'
      'Fix the name, or drop the entry so the icon keeps using the bundled '
      'font glyph.',
    );
  }

  final Set<int> ambiguous = <int>{};
  final Set<int> allCodePoints = <int>{};
  // Dart name -> code point, so an unresolved glyph can be named in the report
  // rather than only counted. Adding an alias needs the name.
  final Map<String, int> namesByDart = <String, int>{};

  for (final RegExpMatch match in declaration.allMatches(source)) {
    final String dartName = match.group(1)!;
    final int codePoint = int.parse(match.group(2)!.substring(2), radix: 16);
    final bool isGeneratedSection = match.start > marker;
    allCodePoints.add(codePoint);
    namesByDart[dartName] = codePoint;

    // The catalogue match wins over the hand-written alias. Where upstream
    // gives one code point to both a legacy name and an SF-derived one --
    // `restart` and `arrow_counterclockwise` share 0xf21c -- the SF-derived
    // name identifies which symbol that glyph actually is, and a hand alias
    // guessing otherwise would be wrong.
    final String? symbol =
        (isGeneratedSection ? byCupertinoForm[dartName] : null) ??
        _handWrittenAliases[dartName];
    if (symbol == null) {
      continue;
    }

    final bool fromCatalog = isGeneratedSection && byCupertinoForm.containsKey(dartName);
    final Map<int, String> target = fromCatalog ? mechanical : aliased;
    if (fromCatalog) {
      // A later catalogue match replaces an alias that claimed the same glyph.
      aliased.remove(codePoint);
    } else if (mechanical.containsKey(codePoint)) {
      continue;
    }
    final String? existing = mechanical[codePoint] ?? aliased[codePoint];
    if (existing != null && existing != symbol) {
      // Upstream gives 0xf417 to both `square_pencil` and `square_pencil_fill`.
      // One glyph cannot be two symbols, and we cannot tell which name is the
      // right one, so neither gets a symbol and both keep the font glyph.
      ambiguous.add(codePoint);
      continue;
    }
    target[codePoint] = symbol;
  }
  for (final int codePoint in ambiguous) {
    mechanical.remove(codePoint);
    aliased.remove(codePoint);
  }

  final Map<int, String> all = <int, String>{...mechanical, ...aliased};
  if (all.length < 1000) {
    _fail('Only resolved ${all.length} symbols, which is too few to be right.');
  }

  final List<int> codePoints = all.keys.toList()..sort();
  final StringBuffer out = StringBuffer()
    ..writeln('// Copyright 2026 The cupertino_ui_alt Authors')
    ..writeln('// Use of this source code is governed by a BSD-style license that can be')
    ..writeln('// found in the LICENSE file.')
    ..writeln()
    ..writeln('// GENERATED FILE -- DO NOT EDIT.')
    ..writeln('//')
    ..writeln('// Regenerate on a Mac with: dart tool/gen_sf_symbols.dart')
    ..writeln('//')
    ..writeln('// Maps the code point of a CupertinoIcons constant to the name of the SF')
    ..writeln('// Symbol that draws the same thing, so CupertinoIcon can ask the system to')
    ..writeln('// draw the real symbol instead of a glyph from the bundled icon font.')
    ..writeln('//')
    ..writeln('// ${all.length} of the ${allCodePoints.length} glyphs CupertinoIcons names '
        'resolve to a symbol:')
    ..writeln('//   ${mechanical.length} matched against the host SF Symbols catalogue by name,')
    ..writeln('//   ${aliased.length} from the generator\'s hand-written alias table.')
    ..writeln('// The remaining ${allCodePoints.length - all.length} have no symbol that draws')
    ..writeln('// the same thing, or are claimed by two names that disagree, and keep using')
    ..writeln('// the bundled font glyph.')
    ..writeln()
    ..writeln('/// Code point of a [CupertinoIcons] constant -> its SF Symbol name.')
    ..writeln('const Map<int, String> kSfSymbolNames = <int, String>{');
  for (final int codePoint in codePoints) {
    out.writeln("  0x${codePoint.toRadixString(16)}: '${all[codePoint]}',");
  }
  out.writeln('};');

  File('lib/src/native/sf_symbol_names.g.dart').writeAsStringSync(out.toString());
  stdout
    ..writeln('Resolved ${all.length} symbols '
        '(${mechanical.length} by catalogue, ${aliased.length} by alias).')
    ..writeln('Unresolved glyphs: ${allCodePoints.length - all.length}. '
        'Dropped as ambiguous: ${ambiguous.length}.');
  final List<String> missing = <String>[
    for (final MapEntry<String, int> entry in namesByDart.entries)
      if (!all.containsKey(entry.value))
        '${entry.key} (0x${entry.value.toRadixString(16)})',
  ]..sort();
  if (missing.isNotEmpty) {
    stdout.writeln('Still on the font glyph: ${missing.join(', ')}');
  }
}

/// Every SF Symbol name this Mac knows about.
Set<String> _readCatalog() {
  if (!Platform.isMacOS) {
    _fail('This generator reads the SF Symbols catalogue from macOS, so it has '
        'to run on a Mac.');
  }
  final File catalog = File(_catalogPath);
  if (!catalog.existsSync()) {
    _fail('$_catalogPath is missing. A newer macOS may have moved the '
        'catalogue; find the new path before changing this.');
  }
  final ProcessResult converted = Process.runSync(
    'plutil',
    <String>['-convert', 'json', '-o', '-', _catalogPath],
  );
  if (converted.exitCode != 0) {
    _fail('plutil could not read $_catalogPath:\n${converted.stderr}');
  }
  final Object? decoded = jsonDecode(converted.stdout as String);
  if (decoded is! Map<String, Object?> || decoded['symbols'] is! Map<String, Object?>) {
    _fail('$_catalogPath does not have the shape this generator expects.');
  }
  return (decoded['symbols']! as Map<String, Object?>).keys.toSet();
}

/// Indexes the catalogue by the form cupertino_icons would have written a name
/// in: dots gone, and the ".and." segments it dropped gone too.
///
/// A form two symbols both reduce to is dropped rather than guessed at.
Map<String, String> _indexByCupertinoForm(Set<String> catalog) {
  final Map<String, String> byForm = <String, String>{};
  final Set<String> collisions = <String>{};
  for (final String symbol in catalog) {
    final String form = symbol.replaceAll('.and.', '.').replaceAll('.', '_');
    final String? existing = byForm[form];
    if (existing != null && existing != symbol) {
      collisions.add(form);
      continue;
    }
    byForm[form] = symbol;
  }
  for (final String form in collisions) {
    byForm.remove(form);
  }
  return byForm;
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}
