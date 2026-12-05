// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// Extracts the public API surface of a tree of Dart files, parameter defaults
/// included, so that this fork can be held to upstream's.
///
/// The promise this package makes is that it is `package:cupertino_ui` with a
/// different renderer behind it. That promise is only worth anything if it is
/// checked, and "the files look the same" is not a check: a default value can
/// drift by one edit and no test that exercises behaviour will necessarily
/// notice, because a default is only visible when the caller omits the
/// argument.
///
/// So the surface is extracted syntactically — every public declaration, every
/// parameter, every default, as written — and compared against a baseline
/// taken from a pristine upstream release.
///
/// Write the baseline from a release fetched by `tool/sync_upstream.sh`:
///
/// ```sh
/// dart tool/api_parity.dart --write-baseline 1.1.7
/// ```
///
/// Compare the working tree against it:
///
/// ```sh
/// dart tool/api_parity.dart
/// ```
///
/// `test/api_parity_test.dart` runs the comparison, so the baseline is
/// enforced on every `flutter test` without needing the upstream archive on
/// disk.
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

/// Where the baseline lives, relative to the package root.
const String kBaselineDir = 'test/api_baseline';

/// Declarations whose signature deliberately differs from upstream.
///
/// Each entry is a reason, not a licence: anything not listed here is a
/// divergence nobody decided on. Keyed by the exact surface line, so an entry
/// stops matching the moment the declaration changes again.
const Map<String, String> kAllowedDivergences = <String, String>{
  'route.dart CupertinoModalPopupRoute.barrierColor field Color?':
      'Replaced by a getter of the same name and type; see the next entry.',
  'route.dart CupertinoModalPopupRoute.barrierColor get Color?':
      'Upstream declares this as a final field. It is a getter here so the '
      'route can report a transparent barrier while the system is dimming '
      'behind its own modal; the value a caller passed is kept in a private '
      '_barrierColor and returned unchanged otherwise. See '
      'CupertinoNativeChromeRoute, and test/api_parity_test.dart, which pins '
      'the value this returns for an ordinary route.',
  'route.dart CupertinoDialogRoute.barrierColor get Color?':
      'An override of ModalRoute.barrierColor, for the same reason. Upstream '
      'inherits RawDialogRoute\'s, so it declares nothing here; the value is '
      'unchanged for an ordinary route and pinned by test/api_parity_test.dart.',
  'route.dart ctor CupertinoModalPopupRoute(required this builder, this barrierLabel = '
          "'Dismiss', this barrierColor = kCupertinoModalBarrierColor, this "
          '_barrierDismissible = true, this _semanticsDismissible = false, super filter, '
          'super settings, super requestFocus, this anchorPoint)':
      'Same change: barrierColor can no longer be an initialising formal once '
      'the field is private, so it is a plain parameter. The default is '
      'unchanged.',
  'route.dart ctor CupertinoModalPopupRoute(required this builder, this barrierLabel = '
          "'Dismiss', Color? barrierColor = kCupertinoModalBarrierColor, this "
          '_barrierDismissible = true, this _semanticsDismissible = false, super filter, '
          'super settings, super requestFocus, this anchorPoint)':
      'The fork side of the same change. Note the default is still '
      'kCupertinoModalBarrierColor, which is what matters to a caller.',
  'bottom_tab_bar.dart ctor CupertinoTabBar(super key, required this items, this onTap, '
          'this currentIndex = 0, this backgroundColor, this activeColor, this '
          'inactiveColor = _kDefaultTabBarInactiveColor, this iconSize = 30.0, this '
          'height = _kTabBarHeight, this border = const Border(top: BorderSide(color: '
          '_kDefaultTabBarBorderColor, width: 0.0)))':
      'Upstream writes this default inline; see the next entry.',
  'bottom_tab_bar.dart ctor CupertinoTabBar(super key, required this items, this onTap, '
          'this currentIndex = 0, this backgroundColor, this activeColor, this '
          'inactiveColor = _kDefaultTabBarInactiveColor, this iconSize = 30.0, this '
          'height = _kTabBarHeight, this border = _kDefaultTabBarBorder)':
      'The same Border, hoisted to a named constant so the native path can ask '
      '`border == _kDefaultTabBarBorder` and keep the painted bar for a caller '
      'who replaced it -- UITabBar draws its own hairline and offers no way to '
      'change it. Textually different, identically valued, and '
      'test/api_parity_test.dart asserts the value against upstream\'s literal.',
};

void main(List<String> args) {
  final bool writing = args.isNotEmpty && args.first == '--write-baseline';
  if (writing) {
    if (args.length < 2) {
      stderr.writeln('usage: dart tool/api_parity.dart --write-baseline <version>');
      exit(2);
    }
    _writeBaseline(args[1]);
    return;
  }
  exit(_compare() ? 0 : 1);
}

void _writeBaseline(String version) {
  final Directory upstream = Directory('.upstream/$version/lib/src');
  if (!upstream.existsSync()) {
    stderr.writeln('${upstream.path} is missing. Run: tool/sync_upstream.sh $version');
    exit(2);
  }
  final List<String> surface = extractSurface(upstream);
  final File out = File('$kBaselineDir/cupertino_ui-$version.txt');
  out.parent.createSync(recursive: true);
  out.writeAsStringSync(
    <String>[
      '# Public API surface of package:cupertino_ui $version.',
      '# Generated by tool/api_parity.dart --write-baseline $version.',
      '# Do not hand-edit: regenerate it when adopting a new upstream release,',
      '# and read the diff, because every line of it is a change to the API',
      '# this package promises to be.',
      '',
      ...surface,
      '',
    ].join('\n'),
  );
  stdout.writeln('wrote ${out.path} (${surface.length} declarations)');
}

bool _compare() {
  final Directory baselineDir = Directory(kBaselineDir);
  final List<File> baselines = baselineDir.existsSync()
      ? baselineDir.listSync().whereType<File>().where((File f) => f.path.endsWith('.txt')).toList()
      : <File>[];
  if (baselines.isEmpty) {
    stderr.writeln('No baseline in $kBaselineDir. Run --write-baseline <version> first.');
    return false;
  }
  baselines.sort((File a, File b) => a.path.compareTo(b.path));
  final File baseline = baselines.last;

  final Set<String> expected = baseline
      .readAsLinesSync()
      .where((String l) => l.isNotEmpty && !l.startsWith('#'))
      .toSet();
  final Set<String> actual = extractSurface(Directory('lib/src')).toSet();

  final List<String> missing = expected.difference(actual).toList()..sort();
  final List<String> added = actual.difference(expected).toList()..sort();

  final List<String> unexplained = <String>[
    for (final String line in <String>[...missing, ...added])
      if (!kAllowedDivergences.containsKey(line)) line,
  ];

  if (unexplained.isEmpty) {
    stdout.writeln(
      'API parity with ${baseline.uri.pathSegments.last}: '
      '${expected.length} declarations, no unexplained divergence.',
    );
    return true;
  }

  stdout.writeln('API parity with ${baseline.uri.pathSegments.last} FAILED.\n');
  for (final String line in missing.where(unexplained.contains)) {
    stdout.writeln('  - $line');
  }
  for (final String line in added.where(unexplained.contains)) {
    stdout.writeln('  + $line');
  }
  stdout.writeln(
    '\nA "-" is upstream API this fork no longer offers, or offers with a '
    'different signature or default.\nA "+" is something this fork declares '
    'that upstream does not.\nIf a divergence is deliberate, add it to '
    'kAllowedDivergences in tool/api_parity.dart with the reason.',
  );
  return false;
}

/// Every public declaration under [dir], one per line, sorted.
///
/// `lib/src/native/` is skipped: it is this package's own code, has no
/// upstream counterpart, and is not part of the surface being held to
/// upstream's.
List<String> extractSurface(Directory dir) {
  final List<String> lines = <String>[];
  final List<File> files =
      dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((File f) => f.path.endsWith('.dart'))
          .where((File f) => !f.path.contains('${Platform.pathSeparator}native${Platform.pathSeparator}'))
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));

  for (final File file in files) {
    final String name = file.uri.pathSegments.last;
    final parsed = parseString(
      content: file.readAsStringSync(),
      path: file.path,
      throwIfDiagnostics: false,
    );
    final _SurfaceVisitor visitor = _SurfaceVisitor(name);
    parsed.unit.accept(visitor);
    lines.addAll(visitor.lines);
  }
  lines.sort();
  return lines;
}

bool _isPrivate(String name) => name.startsWith('_');

/// Collects one line per public declaration, with its parameters as written.
class _SurfaceVisitor extends RecursiveAstVisitor<void> {
  _SurfaceVisitor(this.file);

  final String file;
  final List<String> lines = <String>[];
  String? _owner;

  void _add(String text) => lines.add('$file $text');

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    if (_isPrivate(node.name.lexeme)) {
      return;
    }
    _owner = node.name.lexeme;
    final String supertype = node.extendsClause?.superclass.toSource() ?? '';
    _add('class ${node.name.lexeme}${supertype.isEmpty ? '' : ' extends $supertype'}');
    super.visitClassDeclaration(node);
    _owner = null;
  }

  @override
  void visitEnumDeclaration(EnumDeclaration node) {
    if (_isPrivate(node.name.lexeme)) {
      return;
    }
    _owner = node.name.lexeme;
    // Enum values are API: an app can switch over them exhaustively, so an
    // added or reordered value is a breaking change.
    final String values = node.constants
        .map((EnumConstantDeclaration c) => c.name.lexeme)
        .join(', ');
    _add('enum ${node.name.lexeme} { $values }');
    super.visitEnumDeclaration(node);
    _owner = null;
  }

  @override
  void visitMixinDeclaration(MixinDeclaration node) {
    if (_isPrivate(node.name.lexeme)) {
      return;
    }
    _owner = node.name.lexeme;
    _add('mixin ${node.name.lexeme}');
    super.visitMixinDeclaration(node);
    _owner = null;
  }

  @override
  void visitExtensionDeclaration(ExtensionDeclaration node) {
    final String? name = node.name?.lexeme;
    if (name == null || _isPrivate(name)) {
      return;
    }
    _owner = name;
    _add('extension $name on ${node.onClause?.extendedType.toSource()}');
    super.visitExtensionDeclaration(node);
    _owner = null;
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final String? owner = _owner;
    if (owner == null) {
      return;
    }
    final String? named = node.name?.lexeme;
    if (named != null && _isPrivate(named)) {
      return;
    }
    final String label = named == null ? owner : '$owner.$named';
    _add('ctor $label${_params(node.parameters)}');
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final String? owner = _owner;
    if (owner == null || _isPrivate(node.name.lexeme)) {
      return;
    }
    final String kind = node.isGetter
        ? 'get'
        : node.isSetter
        ? 'set'
        : 'method';
    final String returns = node.returnType?.toSource() ?? 'dynamic';
    final String params = node.isGetter ? '' : _params(node.parameters);
    _add('$owner.${node.name.lexeme} $kind $returns$params');
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    final String? owner = _owner;
    if (owner == null) {
      return;
    }
    for (final VariableDeclaration variable in node.fields.variables) {
      if (_isPrivate(variable.name.lexeme)) {
        continue;
      }
      // The initialiser of a public constant is part of the API: callers read
      // it, and tests compare against it.
      final String value = node.fields.isConst && variable.initializer != null
          ? ' = ${_normalise(variable.initializer!.toSource())}'
          : '';
      final String type = node.fields.type?.toSource() ?? 'dynamic';
      _add('$owner.${variable.name.lexeme} field $type$value');
    }
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (_owner != null || _isPrivate(node.name.lexeme)) {
      return;
    }
    final String returns = node.returnType?.toSource() ?? 'dynamic';
    _add(
      'function ${node.name.lexeme} $returns'
      '${_params(node.functionExpression.parameters)}',
    );
  }

  @override
  void visitTopLevelVariableDeclaration(TopLevelVariableDeclaration node) {
    for (final VariableDeclaration variable in node.variables.variables) {
      if (_isPrivate(variable.name.lexeme)) {
        continue;
      }
      final String value = variable.initializer != null
          ? ' = ${_normalise(variable.initializer!.toSource())}'
          : '';
      _add('top ${variable.name.lexeme} ${node.variables.type?.toSource() ?? 'dynamic'}$value');
    }
  }

  /// The parameter list as written, defaults included.
  ///
  /// This is the whole point of the check: `padding = EdgeInsets.zero` and
  /// `padding` are different APIs to a caller who omits the argument, and only
  /// the text of the default says which one this is.
  String _params(FormalParameterList? list) {
    if (list == null) {
      return '()';
    }
    final List<String> parts = <String>[
      for (final FormalParameter p in list.parameters) _param(p),
    ];
    return '(${parts.join(', ')})';
  }

  String _param(FormalParameter p) {
    final String name = p.name?.lexeme ?? '?';
    final String prefix = p.isNamed
        ? (p.isRequired ? 'required ' : '')
        : (p.isOptional ? 'optional ' : '');
    String type = 'dynamic';
    FormalParameter inner = p;
    String suffix = '';
    if (inner is DefaultFormalParameter) {
      if (inner.defaultValue != null) {
        suffix = ' = ${_normalise(inner.defaultValue!.toSource())}';
      }
      inner = inner.parameter;
    }
    if (inner is SimpleFormalParameter) {
      type = inner.type?.toSource() ?? 'dynamic';
    } else if (inner is FieldFormalParameter) {
      type = 'this';
    } else if (inner is SuperFormalParameter) {
      type = 'super';
    } else if (inner is FunctionTypedFormalParameter) {
      type = 'Function';
    }
    return '$prefix$type $name$suffix';
  }

  /// Collapses whitespace so that reformatting is not a divergence.
  String _normalise(String source) => source.replaceAll(RegExp(r'\s+'), ' ').trim();
}
