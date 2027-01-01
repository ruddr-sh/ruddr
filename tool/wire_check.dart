import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import 'changelog_versions.dart';

/// Checks the wire both ways against the last release (S302; startup.md,
/// *The wire only grows*; SPEC §12.1): the last release's client against
/// the new server, and the new client against the last release's server.
/// Then the same against the newest install, whenever that's another build:
/// people outside keep the release's app through every install since, so a
/// call that one install's app stops making and the next one's server drops
/// breaks theirs, though each install passed (S607). Run from the repository
/// root, with the Dart SDK alone:
///
///     dart run tool/wire_check.dart [--release <commit>]
///     dart run tool/wire_check.dart --calls
///
/// The last release and the newest install are the newest version of each
/// that `CHANGELOG.md` names (`changelog_versions.dart`), at the commit its
/// section's `<!-- at <commit> -->` line gives. One commit is checked once,
/// as the release, and before the first release there is the install alone.
/// `--release` names a commit to check against instead; with none named in
/// either place, it refuses. The new version is the working tree. It needs
/// the app's packages fetched, `flutter pub get` in `ruddr_flutter`, and
/// refuses without them.
///
/// It reads each version with the analyzer, and runs neither a server nor a
/// client:
///
/// - its generated client, `ruddr_client/lib/src/protocol`: its endpoints,
///   their methods, their arguments and what each returns or streams, its
///   models' fields and its enums. Both sides of the wire run what the same
///   models generate, so the client stands for its server too;
/// - the calls its app makes, from all of `ruddr_flutter/lib` resolved with
///   the app's packages: an endpoint's method called or torn off on
///   whatever the analyzer types as that endpoint's class, with the
///   arguments each call passes, or a tear-off's function type can pass.
///   An earlier version's app is resolved from its files at its commit,
///   written to a scratch folder, with the tree's packages but its own client.
///   `--calls` lists the new app's calls. The CLI's calls are left out: it
///   installs with its server.
///
/// What the analyzer couldn't make of either app's files is a flag, not a
/// break, each at its file and line: an import or an export, an
/// identifier, a method or a type it couldn't resolve, as a package the
/// release used and the tree dropped or changed leaves, where a call may
/// hide. With one, the check never reports a clean wire.
///
/// A value goes from the side that writes it to the side that reads it: an
/// argument from the client to the server, what a call returns or streams
/// and an exception from the server to the client. Serverpod reads them so:
///
/// - The server takes a call's arguments by name (`parseParameters`): it
///   ignores one it doesn't know, so one the last release's app passes
///   would go unread, and refuses a missing or null one its method takes as
///   non-null.
/// - A model's `fromJson` reads its fields by name: it ignores one it
///   doesn't know, and fails on a missing or null one its constructor takes
///   as non-null, as a field with no `?` and no `default=` is.
/// - An enum's `fromJson` reads a value it doesn't know as its `default`,
///   §12.1's `unknown`, and throws without one.
/// - A stream's messages name their class, which their reader must know.
///
/// So, each way, a break is one of these, against the newest install as
/// against the last release:
///
/// - a call the last release's app makes that the new server lacks: its
///   endpoint or its method removed, or a call made a stream or back;
/// - an argument the last release's app passes that the new server no
///   longer takes;
/// - an argument or a field its reader requires that its writer doesn't
///   send or may send as null: added as required, made required, removed
///   or made nullable;
/// - a type changed: an argument's, a field's, a list's or a map's items',
///   or what a call returns or streams, or a type of the one name made a
///   model from an enum, or the other way;
/// - an enum value its reader doesn't know and has no default to read as,
///   or an enum written by name and read by index, or the other way;
/// - in an exception both versions have, any of these in its fields.
///
/// A call one version answers with nothing and the other with a value is no
/// type changed (A804; SPEC §12.1). Where its client takes nothing, it never
/// reads the answer (`serverpod_client_shared.dart`, `returnVoid`), so whatever
/// comes is growth, listed. Where its server gives nothing, the client reads
/// null, and it's a break only for one that takes no null.
///
/// A call the new app makes that the last release's server lacks is growth:
/// it passes, listed, failing only against that server. An argument or a
/// field added as optional passes both ways, as a new enum value read as
/// `unknown` does.
///
/// Prints each break and each growth, by the version it's against and by
/// way, with the call that reaches it. Exits 1 on a break, 0 with none, and
/// 2 when it can't check.
Future<void> main(List<String> arguments) async {
  String? release;
  var listing = false;
  for (var i = 0; i < arguments.length; i++) {
    final argument = arguments[i];
    if (const ['help', '--help', '-h'].contains(argument)) {
      stdout.writeln(_usage);
      return;
    } else if (argument == '--calls') {
      listing = true;
    } else if (argument.startsWith('--release=')) {
      release = argument.substring('--release='.length);
    } else if (argument == '--release' && i + 1 < arguments.length) {
      release = arguments[++i];
    } else {
      _refuse('Unexpected argument "$argument".\n\n$_usage');
    }
  }
  if (!Directory(_clientFolder).existsSync()) {
    _refuse(
      'Run this script from the root of the repository, e.g. '
      '`dart run tool/wire_check.dart`.',
    );
  }
  if (!File(_packagesFile).existsSync()) {
    _refuse(
      "The app's packages aren't fetched: run `flutter pub get` in "
      '$_appPackage first.',
    );
  }

  final now = await _Version.read(
    whose: 'the new',
    files: _filesOnDisk(const [_clientFolder]),
    root: Directory.current.absolute.path,
  );
  if (listing) {
    for (final call in now.calls) {
      stdout.writeln(call.id);
    }
    for (final line in now.unresolved) {
      stderr.writeln("? the new app, $line: a call may hide there.");
    }
    return;
  }

  final against = [
    for (final (:name, :version, :at)
        in release == null
            ? _newestVersions()
            : [(name: _lastRelease, version: null, at: release)])
      (
        name: name,
        version: version,
        commit:
            await _commitOf(at) ??
            _refuse('$at is no commit of this repository.'),
      ),
  ];
  // A release cut from the newest install is that install.
  if (against case [
    final last,
    final install,
  ] when last.commit == install.commit) {
    against.removeLast();
  }

  final checks = <_Check>[];
  for (final (:name, :version, :commit) in against) {
    final before = await _versionAt(commit, whose: "$name's");
    for (final read in [before, now]) {
      if (read.calls.isEmpty) {
        _refuse(
          'Found no call ${read.app} makes in $_appPackage/lib: none to '
          'check.',
        );
      }
    }
    final check = _Check(against: before, next: now)..run();
    checks.add(check);
    final at = commit.substring(0, 8);
    stdout.writeln(
      'The wire against $name, ${version == null ? at : '$version at $at'}: '
      '${before.calls.length} calls of its app, '
      '${now.calls.length} of the new app.',
    );
    for (final way in check.ways) {
      if (way.lines.isEmpty) continue;
      stdout.writeln('${_capitalized(way.name)}:');
      for (final line in way.lines) {
        stdout.writeln('  $line');
      }
    }
  }
  final unresolved = [
    for (final read in [for (final check in checks) check.against, now])
      for (final line in read.unresolved) '? ${read.app}, $line.',
  ];
  if (unresolved.isNotEmpty) {
    stdout.writeln("Couldn't resolve, flags and not breaks:");
    for (final line in unresolved) {
      stdout.writeln('  $line');
    }
  }
  final broken = [
    for (final (index, check) in checks.indexed)
      if (check.breaks > 0)
        '${check.breaks} ${check.breaks == 1 ? 'break' : 'breaks'}'
            '${checks.length == 1 ? '' : ' against ${against[index].name}'}',
  ];
  if (broken.isEmpty) {
    final places = unresolved.length;
    stdout.writeln(
      places == 0
          ? 'No break: the wire holds both ways.'
          : 'No break in what it could read, but '
                "${places == 1 ? '1 place' : '$places places'} it couldn't "
                'resolve may hide a call: see the flags.',
    );
    return;
  }
  stdout.writeln('${broken.join(' and ')}: the wire only grows (startup.md).');
  exit(1);
}

const _usage =
    '''
Checks the wire both ways against the last release, then against the newest
install when that's another build: its client against the new server, and the
new client against its server.

Usage: dart run tool/wire_check.dart [--release <commit>]
       dart run tool/wire_check.dart --calls

Each is the newest $_changelogFile names, at the commit its
`<!-- at <commit> -->` line gives; before the first release, there is the
install alone. --release checks against the commit it names instead. --calls
lists the calls the working tree's app makes, one a line, and checks
nothing.''';

/// How the versions it checks against are named.
const _lastRelease = 'the last release';
const _newestInstall = 'the newest install';

const _clientFolder = 'ruddr_client/lib/src/protocol';
const _clientPackage = 'ruddr_client';
const _appPackage = 'ruddr_flutter';
const _packagesFile = '$_appPackage/.dart_tool/package_config.json';
const _changelogFile = 'CHANGELOG.md';

/// The versions of [_changelogFile] to check against, each with the commit
/// it names: the newest release, once there is one, then the newest install.
List<({String name, String? version, String at})> _newestVersions() {
  final file = File(_changelogFile);
  const name = 'Name one with --release <commit>.';
  if (!file.existsSync()) {
    _refuse('No last release to check against: no $_changelogFile. $name');
  }
  final versions = versionsIn(file.readAsLinesSync());
  if (versions.isEmpty) {
    _refuse(
      'No last release to check against: $_changelogFile names no version. '
      '$name',
    );
  }
  return [
    for (final (newest, whose) in [
      (versions.where((version) => version.isRelease), _lastRelease),
      (versions.where((version) => !version.isRelease), _newestInstall),
    ])
      if (newest.firstOrNull case final version?)
        (
          name: whose,
          version: version.version,
          at:
              version.at ??
              _refuse(
                'No commit to check against: $_changelogFile names none for '
                '${version.version}, $whose, as `<!-- at <commit> -->` under '
                'its heading. $name',
              ),
        ),
  ];
}

/// The whole id of the commit [name] names, or null for none.
Future<String?> _commitOf(String name) async {
  final result = await Process.run('git', [
    'rev-parse',
    '--verify',
    '--quiet',
    '$name^{commit}',
  ]);
  if (result.exitCode != 0) return null;
  return (result.stdout as String).trim();
}

/// The version at [commit], [whose] as "the last release's": its client and
/// its app, written from git to a scratch folder, its app resolved there
/// with the tree's packages but its own client and app.
Future<_Version> _versionAt(String commit, {required String whose}) async {
  final files = await _filesAt(commit, const [
    '$_clientPackage/lib',
    '$_clientPackage/pubspec.yaml',
    '$_appPackage/lib',
    '$_appPackage/pubspec.yaml',
  ]);
  final scratch = await Directory.systemTemp.createTemp('wire-check-release-');
  try {
    for (final MapEntry(key: path, value: source) in files.entries) {
      File('${scratch.path}/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(source);
    }
    File('${scratch.path}/$_packagesFile')
      ..createSync(recursive: true)
      ..writeAsStringSync(_releasePackages());
    return await _Version.read(
      whose: whose,
      files: {
        for (final MapEntry(key: path, value: source) in files.entries)
          if (path.startsWith(_clientFolder)) path: source,
      },
      root: scratch.path,
    );
  } finally {
    await scratch.delete(recursive: true);
  }
}

/// The tree's app's package config, for an earlier version's app beside its
/// own client: each package where the tree has it, but the client and the
/// app, which are that version's.
String _releasePackages() {
  final file = File(_packagesFile).absolute;
  final config = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  for (final package
      in (config['packages'] as List).cast<Map<String, Object?>>()) {
    package['rootUri'] = switch (package['name']) {
      _clientPackage => '../../$_clientPackage',
      _appPackage => '../',
      _ => file.parent.uri.resolve(package['rootUri'] as String).toString(),
    };
  }
  return jsonEncode(config);
}

/// The Dart files and the pubspecs under [folders] at [commit], by their
/// paths.
Future<Map<String, String>> _filesAt(
  String commit,
  List<String> folders,
) async {
  final listed = await Process.run('git', [
    'ls-tree',
    '-r',
    '-z',
    commit,
    '--',
    ...folders,
  ], stdoutEncoding: utf8);
  if (listed.exitCode != 0) {
    _refuse('Could not list $commit\'s files: ${listed.stderr}');
  }
  final blobs = <({String object, String path})>[];
  for (final entry in (listed.stdout as String).split('\x00')) {
    final tab = entry.indexOf('\t');
    if (tab == -1) continue;
    final [_, type, object] = entry.substring(0, tab).split(' ');
    final path = entry.substring(tab + 1);
    if (type == 'blob' &&
        (path.endsWith('.dart') || path.endsWith('/pubspec.yaml'))) {
      blobs.add((object: object, path: path));
    }
  }

  // One git for every file, as `<object> blob <size>`, its bytes, a newline.
  final cat = await Process.start('git', ['cat-file', '--batch']);
  cat.stdin.writeln(blobs.map((blob) => blob.object).join('\n'));
  final closing = cat.stdin.close();
  final bytes = BytesBuilder(copy: false);
  final errors = cat.stderr.transform(utf8.decoder).join();
  await cat.stdout.forEach(bytes.add);
  await closing;
  if (await cat.exitCode != 0) {
    _refuse('Could not read $commit\'s files: ${await errors}');
  }
  final all = bytes.takeBytes();
  final files = <String, String>{};
  var at = 0;
  for (final blob in blobs) {
    final end = all.indexOf(10, at);
    final size = int.parse(utf8.decode(all.sublist(at, end)).split(' ').last);
    files[blob.path] = utf8.decode(all.sublist(end + 1, end + 1 + size));
    at = end + 1 + size + 1;
  }
  return files;
}

/// The Dart files under [folders] in the working tree, by their paths.
Map<String, String> _filesOnDisk(List<String> folders) => {
  for (final folder in folders)
    if (Directory(folder).existsSync())
      for (final entity in Directory(folder).listSync(recursive: true))
        if (entity is File && entity.path.endsWith('.dart'))
          entity.path: entity.readAsStringSync(),
};

Never _refuse(String message) {
  stderr.writeln(message);
  exit(2);
}

String _capitalized(String text) =>
    '${text[0].toUpperCase()}${text.substring(1)}';

/// A type as the wire carries it: its name, without its import's prefix,
/// its type arguments, and whether it may be null.
final class _Type {
  const _Type(this.name, this.arguments, {required this.nullable});

  factory _Type.of(TypeAnnotation? node) => switch (node) {
    null => const _Type('dynamic', [], nullable: true),
    NamedType(:final name, :final typeArguments, :final question) => _Type(
      name.lexeme,
      [
        for (final argument in typeArguments?.arguments ?? [])
          _Type.of(argument),
      ],
      nullable: question != null || name.lexeme == 'dynamic',
    ),
    // A record or a function type: by its source, its prefixes left out.
    _ => _Type(
      node.toSource().replaceAll(RegExp(r'\b_[A-Za-z0-9]+\.'), ''),
      const [],
      nullable: node.question != null,
    ),
  };

  final String name;
  final List<_Type> arguments;
  final bool nullable;

  _Type get nonNull => _Type(name, arguments, nullable: false);

  /// Whether a call that returns it gives nothing.
  bool get nothing => name == 'void';

  @override
  String toString() {
    final of = arguments.isEmpty ? '' : '<${arguments.join(', ')}>';
    return '$name$of${nullable ? '?' : ''}';
  }
}

/// An endpoint's method: its endpoint's and its own names on the wire,
/// whether it streams, its arguments by name, and the type of what it
/// returns or streams.
final class _Method {
  _Method({
    required this.endpoint,
    required this.name,
    required this.stream,
    required this.arguments,
    required this.positional,
    required this.returns,
  });

  final String endpoint;
  final String name;
  final bool stream;
  final Map<String, _Type> arguments;

  /// The names of its positional arguments, in order.
  final List<String> positional;
  final _Type returns;

  String get id => '$endpoint.$name';
}

/// A model's field: its type as written, and whether its reader requires it.
typedef _Field = ({_Type type, bool required});

/// A model, or an exception, and its fields by name.
typedef _Model = ({Map<String, _Field> fields, bool exception});

/// An enum: its values in order, whether it's written by name, and
/// whether its reader takes any value, a value it doesn't know as its
/// default.
typedef _Enum = ({List<String> values, bool byName, bool lenient});

/// A version of the wire: its generated client and the calls its app makes,
/// with how its sides are named.
final class _Version {
  _Version({
    required this.whose,
    required this.endpoints,
    required this.models,
    required this.enums,
    required this.calls,
    required this.unresolved,
  });

  /// Reads a version: its generated client from its [files], by path, and
  /// its app's calls from the app's package folder in [root], resolved with
  /// its packages.
  static Future<_Version> read({
    required String whose,
    required Map<String, String> files,
    required String root,
  }) async {
    final endpoints = <String, _Method>{};
    final models = <String, _Model>{};
    final enums = <String, _Enum>{};
    final classes = <String, Map<String, _Method>>{};
    final getters = <String, String>{};
    for (final MapEntry(key: path, value: source) in files.entries) {
      if (!path.startsWith(_clientFolder)) continue;
      for (final declaration in _parse(path, source).declarations) {
        switch (declaration) {
          case ClassDeclaration(namePart: ClassNamePart(:final typeName))
              when _names(declaration.extendsClause).contains('EndpointRef'):
            classes[typeName.lexeme] = _methods(declaration);
          case ClassDeclaration(namePart: ClassNamePart(:final typeName))
              when typeName.lexeme == 'Client':
            for (final member in declaration.body.members) {
              if (member case FieldDeclaration(
                fields: VariableDeclarationList(
                  type: NamedType(:final name),
                  :final variables,
                ),
              )) {
                for (final variable in variables) {
                  getters[variable.name.lexeme] = name.lexeme;
                }
              }
            }
          case ClassDeclaration(namePart: ClassNamePart(:final typeName))
              when _names(
                declaration.implementsClause,
              ).contains('SerializableModel'):
            models[typeName.lexeme] = _model(declaration);
          case EnumDeclaration(namePart: ClassNamePart(:final typeName))
              when _names(
                declaration.implementsClause,
              ).contains('SerializableModel'):
            enums[typeName.lexeme] = _enum(declaration);
          default:
        }
      }
    }
    for (final type in getters.values) {
      for (final method in classes[type]?.values ?? const <_Method>[]) {
        endpoints[method.id] = method;
      }
    }
    final read = await _resolvedCalls('$root/$_appPackage', {
      for (final type in getters.values) type: ?classes[type],
    }, root: root);
    return _Version(
      whose: whose,
      endpoints: endpoints,
      models: models,
      enums: enums,
      calls: read.calls.values.toList()..sort((a, b) => a.id.compareTo(b.id)),
      unresolved: read.unresolved,
    );
  }

  /// Whose its sides are, as "the last release's" or "the new", which names
  /// them.
  final String whose;

  String get client => '$whose client';
  String get server => '$whose server';
  String get app => '$whose app';

  /// Its methods, by their ids on the wire, as `agents.sendToChat`.
  final Map<String, _Method> endpoints;
  final Map<String, _Model> models;
  final Map<String, _Enum> enums;

  /// The methods its app calls, sorted by their ids.
  final List<_Call> calls;

  /// What the analyzer couldn't make of its app's files, each at its file
  /// and line.
  final List<String> unresolved;

  /// What its type [name] is on the wire: a model, or an exception, written
  /// as a map; an enum, written as a name or an index; else neither.
  String kindOf(String name) => switch ((models[name], enums[name])) {
    ((exception: true, fields: _), _) => 'an exception',
    (_?, _) => 'a model',
    (_, _?) => 'an enum',
    _ => 'neither a model nor an enum',
  };
}

CompilationUnit _parse(String path, String source) =>
    parseString(content: source, path: path, throwIfDiagnostics: false).unit;

/// The names of the types a clause lists.
Set<String> _names(AstNode? clause) => switch (clause) {
  ExtendsClause(:final superclass) => {superclass.name.lexeme},
  ImplementsClause(:final interfaces) => {
    for (final type in interfaces) type.name.lexeme,
  },
  _ => const {},
};

/// An endpoint's methods, by their names in Dart: each a call of
/// `callServerEndpoint` or `callStreamingServerEndpoint`.
Map<String, _Method> _methods(ClassDeclaration endpoint) {
  final methods = <String, _Method>{};
  for (final member in endpoint.body.members) {
    if (member case MethodDeclaration(
      isGetter: false,
      isStatic: false,
      body: ExpressionFunctionBody(
        expression: MethodInvocation(:final methodName, :final argumentList),
      ),
      :final parameters,
      :final returnType,
    ) when methodName.name.startsWith('call')) {
      final named = [
        for (final argument in argumentList.arguments)
          argument.argumentExpression,
      ];
      if (named case [
        SimpleStringLiteral(value: final endpointName),
        SimpleStringLiteral(value: final name),
        ...,
      ]) {
        final returned = _Type.of(returnType);
        methods[member.name.lexeme] = _Method(
          endpoint: endpointName,
          name: name,
          stream: methodName.name == 'callStreamingServerEndpoint',
          arguments: {
            for (final parameter
                in parameters?.parameters ?? <FormalParameter>[])
              parameter.name!.lexeme: _Type.of(parameter.type),
          },
          positional: [
            for (final parameter
                in parameters?.parameters ?? <FormalParameter>[])
              if (parameter.isPositional) parameter.name!.lexeme,
          ],
          returns: returned.arguments.isEmpty
              ? returned
              : returned.arguments.first,
        );
      }
    }
  }
  return methods;
}

/// A model's fields: each declared one, required when its constructor
/// takes it as non-null, as `fromJson` gives the constructor each field's
/// key.
_Model _model(ClassDeclaration model) {
  final declared = <String, _Type>{};
  // Whether the constructor takes each as non-null; null for a `this.` one
  // with no type of its own, which takes its field's.
  final taken = <String, bool?>{};
  for (final member in model.body.members) {
    switch (member) {
      case FieldDeclaration(isStatic: false, :final fields):
        for (final variable in fields.variables) {
          declared[variable.name.lexeme] = _Type.of(fields.type);
        }
      case ConstructorDeclaration(name: null, :final parameters):
        for (final parameter in parameters.parameters) {
          taken[parameter.name!.lexeme] = switch (parameter) {
            FieldFormalParameter(type: null) => null,
            _ => !_Type.of(parameter.type).nullable,
          };
        }
      default:
    }
  }
  return (
    fields: {
      for (final MapEntry(key: name, value: type) in declared.entries)
        name: (type: type, required: taken[name] ?? !type.nullable),
    },
    exception: _names(model.implementsClause).contains('SerializableException'),
  );
}

/// An enum's values, how it's written, and whether its `fromJson` takes a
/// value it doesn't know.
_Enum _enum(EnumDeclaration declaration) {
  var byName = true;
  var lenient = false;
  for (final member in declaration.body.members) {
    if (member case MethodDeclaration(:final name, :final body)) {
      if (name.lexeme == 'fromJson') {
        lenient = !body.toSource().contains('throw');
      } else if (name.lexeme == 'toJson') {
        byName = !body.toSource().contains('index');
      }
    }
  }
  return (
    values: [
      for (final constant in declaration.body.constants) constant.name.lexeme,
    ],
    byName: byName,
    lenient: lenient,
  );
}

/// The calls the app in [app], a package folder with its packages fetched,
/// makes, as the analyzer resolves them: each method of an endpoint's class
/// of [classes] it calls or tears off, on whatever its type is that class's,
/// with the arguments each call passes. And what the analyzer couldn't make
/// of its files, each error at its file, from [root], and its line: an
/// import or an export, an identifier, a method or a type it couldn't
/// resolve, where a call may hide.
Future<({Map<String, _Call> calls, List<String> unresolved})> _resolvedCalls(
  String app,
  Map<String, Map<String, _Method>> classes, {
  required String root,
}) async {
  final lib = Uri.directory(app).resolve('lib').normalizePath().toFilePath();
  final from = Uri.directory(root).normalizePath().toFilePath();
  final collection = AnalysisContextCollection(includedPaths: [lib]);
  final calls = _Calls(classes);
  final unresolved = <String>{};
  try {
    for (final context in collection.contexts) {
      for (final path in context.contextRoot.analyzedFiles()) {
        if (!path.endsWith('.dart')) continue;
        final result = await context.currentSession.getResolvedUnit(path);
        if (result is! ResolvedUnitResult) continue;
        result.unit.accept(calls);
        for (final diagnostic in result.diagnostics) {
          final code = diagnostic.diagnosticCode;
          if (code.severity != DiagnosticSeverity.ERROR) continue;
          final line = result.lineInfo.getLocation(diagnostic.offset);
          final message = diagnostic.problemMessage.messageText(
            includeUrl: false,
          );
          unresolved.add(
            '${path.startsWith(from) ? path.substring(from.length) : path}'
            ':${line.lineNumber}: $message (${code.lowerCaseName})',
          );
        }
      }
    }
  } finally {
    await collection.dispose();
  }
  return (calls: calls.found, unresolved: unresolved.toList()..sort());
}

/// A method the app calls, and the arguments its calls pass by name: each
/// it passes at a call, and those the function type a tear-off is given can
/// pass, all of them with none.
final class _Call {
  _Call(this.method);

  final _Method method;
  final sent = <String>{};

  String get id => method.id;
}

/// The calls of the endpoints' methods in the app's resolved files.
final class _Calls extends RecursiveAstVisitor<void> {
  _Calls(this.classes);

  /// Each endpoint's class, by its name, as `EndpointNotes`, and its
  /// methods by their names in Dart.
  final Map<String, Map<String, _Method>> classes;
  final found = <String, _Call>{};

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (_methodOf(node.realTarget, node.methodName.name) case final method?) {
      final call = _callOf(method);
      var positional = 0;
      for (final argument in node.argumentList.arguments) {
        if (argument is NamedArgument) {
          call.sent.add(argument.name.lexeme);
        } else if (positional < method.positional.length) {
          call.sent.add(method.positional[positional++]);
        }
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    _tornOff(node, node.realTarget, node.propertyName.name);
    super.visitPropertyAccess(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _tornOff(node, node.prefix, node.identifier.name);
    super.visitPrefixedIdentifier(node);
  }

  /// The method [name] of [target] when [target]'s type is an endpoint's
  /// class of the generated client.
  _Method? _methodOf(Expression? target, String name) {
    final type = target?.staticType;
    if (type is! InterfaceType) return null;
    final element = type.element;
    if (!'${element.library.uri}'.startsWith('package:ruddr_client/')) {
      return null;
    }
    return classes[element.name]?[name];
  }

  _Call _callOf(_Method method) =>
      found.putIfAbsent(method.id, () => _Call(method));

  /// Takes [tearOff], the method [name] of [target] torn off, with the
  /// arguments the function type it's given can pass: a typed variable's,
  /// an assignment's or a parameter's; all of them where none is given.
  void _tornOff(Expression tearOff, Expression target, String name) {
    final method = _methodOf(target, name);
    if (method == null) return;
    var value = tearOff;
    for (
      var parent = value.parent;
      parent is ParenthesizedExpression;
      parent = value.parent
    ) {
      value = parent;
    }
    final given = switch (value.parent) {
      VariableDeclaration(:final initializer, :final declaredFragment)
          when initializer == value =>
        declaredFragment?.element.type,
      AssignmentExpression(:final rightHandSide, :final writeType)
          when rightHandSide == value =>
        writeType,
      final NamedArgument argument => argument.correspondingParameter?.type,
      ArgumentList() => value.correspondingParameter?.type,
      _ => null,
    };
    final call = _callOf(method);
    if (given is! FunctionType) {
      call.sent.addAll(method.arguments.keys);
      return;
    }
    final parameters = given.formalParameters;
    final positional = parameters.where((p) => p.isPositional).length;
    call.sent.addAll(method.positional.take(positional));
    for (final parameter in parameters) {
      if (parameter.isNamed && parameter.name != null) {
        if (method.arguments.containsKey(parameter.name)) {
          call.sent.add(parameter.name!);
        }
      }
    }
  }
}

/// One way of the wire: its client's version against its server's, and
/// what it found.
final class _Way {
  _Way(this.name, {required this.client, required this.server});

  final String name;
  final _Version client;
  final _Version server;
  final lines = <String>[];
  final _said = <String>{};
  var breaks = 0;

  /// How [version] is named on this way: its client, or its server.
  String sideOf(_Version version) =>
      version == client ? version.client : version.server;

  void breaking(String what, {String? via}) {
    if (!_said.add(what)) return;
    breaks++;
    lines.add('✗ $what${via == null ? '' : ' ($via)'}.');
  }

  void grows(String what) {
    if (_said.add(what)) lines.add('+ $what.');
  }
}

/// The compare of [against], a version people run, and [next], both ways.
final class _Check {
  _Check({required this.against, required this.next});

  final _Version against;
  final _Version next;
  late final ways = [
    for (final (client, server) in [(against, next), (next, against)])
      _Way(
        '${client.client} against ${server.server}',
        client: client,
        server: server,
      ),
  ];

  int get breaks => ways.fold(0, (sum, way) => sum + way.breaks);

  /// The models a way compared already, by their writer and name.
  final _seen = <(_Version, String)>{};

  void run() {
    for (final way in ways) {
      _seen.clear();
      for (final call in way.client.calls) {
        _call(way, call);
      }
      // An exception both have, which any call may throw.
      for (final MapEntry(key: name, value: model)
          in way.client.models.entries) {
        if (model.exception && way.server.models.containsKey(name)) {
          _model(
            way,
            name,
            writer: way.server,
            reader: way.client,
            via: 'thrown by any call',
          );
        }
      }
    }
  }

  void _call(_Way way, _Call made) {
    final call = made.method;
    final served = way.server.endpoints[call.id];
    if (served == null) {
      if (way.server == against) {
        way.grows('${call.id}: new, and ${against.server} lacks it');
        return;
      }
      final endpoint = next.endpoints.values.any(
        (method) => method.endpoint == call.endpoint,
      );
      way.breaking(
        '${call.id}: gone from the new server'
        '${endpoint ? '' : ' with its endpoint ${call.endpoint}'}, '
        'and ${against.app} calls it',
      );
      return;
    }
    if (served.stream != call.stream) {
      way.breaking(
        '${call.id}: ${served.stream ? 'a stream' : 'one answer'} on '
        '${way.server.server}, and ${way.client.client} awaits '
        '${call.stream ? 'a stream' : 'one answer'}',
      );
      return;
    }
    for (final MapEntry(key: name, value: taken) in served.arguments.entries) {
      final at = '${call.id}($name)';
      if (call.arguments[name] case final sent?) {
        _type(way, at, sent, taken, writer: way.client, reader: way.server);
      } else if (!taken.nullable) {
        way.breaking(_missing(way, at, reader: way.server));
      }
    }
    // An argument the earlier app passes, which the new server would ignore;
    // one the new app passes is growth, which the earlier server ignores.
    if (way.server == next) {
      for (final MapEntry(key: name, value: sent) in call.arguments.entries) {
        if (!served.arguments.containsKey(name) &&
            (!sent.nullable || made.sent.contains(name))) {
          way.breaking(
            '${call.id}($name): gone from the new server, '
            'and ${against.app} passes it',
          );
        }
      }
    }
    final (answered, read) = (served.returns, call.returns);
    if (!call.stream && answered.nothing != read.nothing) {
      if (read.nothing) {
        way.grows(
          '${call.id}: answers $answered, and ${way.client.client} takes nothing',
        );
        return;
      }
      if (read.nullable) return;
    }
    _type(way, call.id, answered, read, writer: way.server, reader: way.client);
  }

  /// Why [at], which its [reader] requires, breaks when its writer lacks
  /// it: added as required, or removed.
  String _missing(_Way way, String at, {required _Version reader}) {
    final writer = reader == way.client ? way.server : way.client;
    return reader == next
        ? "$at: added as required, and ${way.sideOf(writer)} doesn't send it"
        : '$at: removed, and ${way.sideOf(reader)} requires it';
  }

  /// Compares the type [written] with the type [read] at [at], and what
  /// they hold, through [via], the call that reaches them.
  void _type(
    _Way way,
    String at,
    _Type written,
    _Type read, {
    required _Version writer,
    required _Version reader,
    String? via,
  }) {
    if (written.nullable && !read.nullable) {
      way.breaking(
        reader == next
            ? '$at: made required, and ${way.sideOf(writer)} may send null'
            : '$at: made nullable, and ${way.sideOf(reader)} requires it',
        via: via,
      );
    }
    if (written.name != read.name ||
        written.arguments.length != read.arguments.length) {
      final (now, was) = writer == next ? (written, read) : (read, written);
      way.breaking('$at: now ${now.nonNull}, was ${was.nonNull}', via: via);
      return;
    }
    for (var i = 0; i < read.arguments.length; i++) {
      final items = read.name == 'Map' ? (i == 0 ? 'keys' : 'values') : 'items';
      _type(
        way,
        "$at's $items",
        written.arguments[i],
        read.arguments[i],
        writer: writer,
        reader: reader,
        via: via,
      );
    }
    final name = read.name;
    final (writes, reads) = (writer.kindOf(name), reader.kindOf(name));
    if (writes != reads) {
      final (now, was) = writer == next ? (writes, reads) : (reads, writes);
      way.breaking('$at: $name is now $now, was $was', via: via);
      return;
    }
    if (writer.models.containsKey(name) && reader.models.containsKey(name)) {
      _model(way, name, writer: writer, reader: reader, via: via ?? at);
    } else if ((writer.enums[name], reader.enums[name]) case (
      final writes?,
      final reads?,
    )) {
      _enum(way, name, writes, reads, reader: reader, via: via ?? at);
    }
  }

  void _model(
    _Way way,
    String name, {
    required _Version writer,
    required _Version reader,
    required String via,
  }) {
    if (!_seen.add((writer, name))) return;
    final writes = writer.models[name]!.fields;
    for (final MapEntry(key: field, value: read)
        in reader.models[name]!.fields.entries) {
      final at = '$name.$field';
      if (writes[field] case final written?) {
        _type(
          way,
          at,
          written.type,
          _Type(read.type.name, read.type.arguments, nullable: !read.required),
          writer: writer,
          reader: reader,
          via: via,
        );
      } else if (read.required) {
        way.breaking(_missing(way, at, reader: reader), via: via);
      }
    }
  }

  void _enum(
    _Way way,
    String name,
    _Enum writes,
    _Enum reads, {
    required _Version reader,
    required String via,
  }) {
    final reading = way.sideOf(reader);
    if (writes.byName != reads.byName) {
      way.breaking(
        '$name: written by ${writes.byName ? 'name' : 'index'}, and '
        '$reading reads it by ${reads.byName ? 'name' : 'index'}',
        via: via,
      );
      return;
    }
    if (reads.lenient) return;
    for (final (index, value) in writes.values.indexed) {
      final known = reads.byName
          ? reads.values.contains(value)
          : index < reads.values.length && reads.values[index] == value;
      if (!known) {
        way.breaking(
          '$name.$value: unknown to $reading, whose $name has no default',
          via: via,
        );
      }
    }
  }
}
