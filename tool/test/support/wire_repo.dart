import 'dart:convert';
import 'dart:io';

/// A scratch git repository holding a generated client and an app, as the
/// repository's are, where `tool/wire_check.dart` runs (S302).
final class WireRepo {
  WireRepo._(this.directory);

  /// Makes a repository on a `main` branch, as the public repository's, with
  /// the client's and the app's packages, their libraries and the app's
  /// package config, and no endpoint, model or call yet; deleted when
  /// [tearDown] runs.
  static Future<WireRepo> make() async {
    final repo = WireRepo._(
      await Directory.systemTemp.createTemp('wire-check-repo-'),
    );
    await repo.git(['init', '--quiet', '--initial-branch=main']);
    repo
      ..write('ruddr_client/pubspec.yaml', 'name: ruddr_client\n')
      ..write('ruddr_client/lib/ruddr_client.dart', '''
export 'src/protocol/client.dart';
export 'src/protocol/models.dart';
''')
      ..write(
        'ruddr_client/lib/src/protocol/protocol.dart',
        'class Protocol {}\n',
      )
      ..write('ruddr_client/lib/src/protocol/models.dart', '')
      ..write('ruddr_flutter/pubspec.yaml', 'name: ruddr_flutter\n')
      ..write('ruddr_flutter/lib/src/settings.dart', '''
/// The app's own settings, which aren't a client.
class Settings {
  final state = SettingsState();
}

class SettingsState {
  void save() {}
}
''')
      ..write(
        'ruddr_flutter/.dart_tool/package_config.json',
        jsonEncode({
          'configVersion': 2,
          'packages': [
            for (final (name, root) in [
              ('ruddr_client', '../../ruddr_client'),
              ('ruddr_flutter', '../'),
            ])
              {
                'name': name,
                'rootUri': root,
                'packageUri': 'lib/',
                'languageVersion': '3.10',
              },
          ],
        }),
      );
    return repo;
  }

  /// The files of the models and the enums written, which `models.dart`
  /// exports.
  final _models = <String>{};

  final Directory directory;

  String get path => directory.path;

  Future<void> tearDown() => directory.delete(recursive: true);

  /// Writes the generated client's `client.dart`, with [endpoints] by their
  /// names, as `serverpod generate` writes it.
  void client(Map<String, List<EndpointMethod>> endpoints) {
    final classes = StringBuffer();
    for (final MapEntry(key: endpoint, value: methods) in endpoints.entries) {
      final type = 'Endpoint${_capitalized(endpoint)}';
      classes.writeln('''
class $type extends _isc.EndpointRef {
  $type(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => '$endpoint';
${methods.map((method) => method._source(endpoint)).join()}}
''');
    }
    write('ruddr_client/lib/src/protocol/client.dart', '''
/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'dart:async' as _ida;
import 'protocol.dart' as _ip;
import 'models.dart' as _im;

$classes
class Client extends _isc.ServerpodClientShared {
  Client(String host) : super(host, _ip.Protocol()) {
${endpoints.keys.map((endpoint) => '    $endpoint = Endpoint${_capitalized(endpoint)}(this);\n').join()}  }

${endpoints.keys.map((endpoint) => '  late final Endpoint${_capitalized(endpoint)} $endpoint;\n\n').join()}  @override
  Map<String, _isc.EndpointRef> get endpointRefLookup => {
${endpoints.keys.map((endpoint) => "    '$endpoint': $endpoint,\n").join()}  };

  @override
  Map<String, _isc.ModuleEndpointCaller> get moduleLookup => {};
}
''');
  }

  /// Writes a generated model [name] with [fields], each its type, as
  /// `serverpod generate` writes it: a field in [defaults] has a
  /// `default=`, which its constructor takes as optional.
  void model(
    String name,
    Map<String, String> fields, {
    Set<String> defaults = const {},
    bool exception = false,
  }) {
    String taken(String field, String type) {
      final prefixed = _prefixed(type);
      if (type.endsWith('?')) return '$prefixed $field';
      if (defaults.contains(field)) return '$prefixed? $field';
      return 'required $prefixed $field';
    }

    final parameters = [
      for (final MapEntry(key: field, value: type) in fields.entries)
        '    ${taken(field, type)},\n',
    ].join();
    _export(name);
    write('ruddr_client/lib/src/protocol/${_fileOf(name)}.dart', '''
/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'models.dart' as _im;

abstract class $name
    implements
        ${exception ? '_isc.SerializableException,\n        ' : ''}_isc.SerializableModel,
        _isc.ProtocolSerialization {
  $name._({
$parameters  })${defaults.isEmpty ? '' : ' : ${defaults.map((field) => '$field = $field ?? ${_defaultOf(fields[field]!)}').join(', ')}'};

  factory $name({
$parameters  }) = _${name}Impl;

  factory $name.fromJson(Map<String, dynamic> jsonSerialization) {
    return $name(
${fields.keys.map((field) => "      $field: jsonSerialization['$field'],\n").join()}    );
  }

${fields.entries.map((field) => '  ${_prefixed(field.value)} ${field.key};\n\n').join()}  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': '$name',
${fields.keys.map((field) => "      '$field': $field,\n").join()}    };
  }
}

class _${name}Impl extends $name {
  _${name}Impl({
$parameters  }) : super._(
${fields.keys.map((field) => '         $field: $field,\n').join()}       );
}
''');
  }

  /// Writes a generated enum [name] with [values], in order, as `serverpod
  /// generate` writes it: with [orDefault], a value it doesn't know reads
  /// as that one; without, it throws.
  void enumeration(String name, List<String> values, {String? orDefault}) {
    _export(name);
    write('ruddr_client/lib/src/protocol/${_fileOf(name)}.dart', '''
/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;

enum $name implements _isc.SerializableModel {
  ${values.join(',\n\n  ')};

  static $name fromJson(String name) {
    switch (name) {
${values.map((value) => "      case '$value':\n        return $name.$value;\n").join()}      default:
        ${orDefault == null ? 'throw ArgumentError(\'Value "\$name" cannot be converted to "$name"\');' : 'return $name.$orDefault;'}
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
''');
  }

  /// Adds the package [name] beside the client and the app, in the app's
  /// package config, with no library yet.
  void package(String name) {
    write('$name/pubspec.yaml', 'name: $name\n');
    const packages = 'ruddr_flutter/.dart_tool/package_config.json';
    final config =
        jsonDecode(File('$path/$packages').readAsStringSync())
            as Map<String, Object?>;
    (config['packages'] as List).add({
      'name': name,
      'rootUri': '../../$name',
      'packageUri': 'lib/',
      'languageVersion': '3.10',
    });
    write(packages, jsonEncode(config));
  }

  /// Exports the model or the enum [name] from `models.dart`.
  void _export(String name) {
    _models.add(_fileOf(name));
    write(
      'ruddr_client/lib/src/protocol/models.dart',
      [for (final file in _models) "export '$file.dart';\n"].join(),
    );
  }

  /// Writes the app's file that makes [calls], each through its client, as
  /// `chats.watchModels()`, and [elsewhere], each through its settings,
  /// which aren't a client, as `state.save()`. Each is a statement of its
  /// own method, which takes a `model` any call may pass, so that the file
  /// has no error of its own.
  void app(List<String> calls, {List<String> elsewhere = const []}) {
    write('ruddr_flutter/lib/src/backend/server_api.dart', '''
import 'package:ruddr_client/ruddr_client.dart' as wire;

import '../settings.dart';

final class ClientApi {
  ClientApi(this.client, this.settings);

  final wire.Client client;

  final Settings settings;

${[for (final (index, call) in calls.indexed) '  void call$index(dynamic model) {\n    client.$call;\n  }\n'].join('\n')}
${[for (final (index, call) in elsewhere.indexed) '  void other$index() {\n    settings.$call;\n  }\n'].join('\n')}}
''');
  }

  /// Copies the repository at [root]'s client and app here, with its app's
  /// package config, each package where [root] has it but the client and
  /// the app, which are this copy's. Needs [root]'s app packages fetched.
  void copy(String root) {
    final packages = File('$root/ruddr_flutter/.dart_tool/package_config.json');
    if (!packages.existsSync()) {
      throw StateError(
        "The app's packages aren't fetched: run `flutter pub get` in "
        '$root/ruddr_flutter first.',
      );
    }
    for (final folder in ['ruddr_client/lib', 'ruddr_flutter/lib']) {
      for (final file in Directory('$root/$folder').listSync(recursive: true)) {
        if (file is File && file.path.endsWith('.dart')) {
          write(file.path.substring(root.length + 1), file.readAsStringSync());
        }
      }
    }
    for (final pubspec in [
      'ruddr_client/pubspec.yaml',
      'ruddr_flutter/pubspec.yaml',
    ]) {
      write(pubspec, File('$root/$pubspec').readAsStringSync());
    }
    final config =
        jsonDecode(packages.readAsStringSync()) as Map<String, Object?>;
    for (final package
        in (config['packages'] as List).cast<Map<String, Object?>>()) {
      package['rootUri'] = switch (package['name']) {
        'ruddr_client' => '../../ruddr_client',
        'ruddr_flutter' => '../',
        _ =>
          packages.parent.absolute.uri
              .resolve(package['rootUri'] as String)
              .toString(),
      };
    }
    write('ruddr_flutter/.dart_tool/package_config.json', jsonEncode(config));
  }

  /// Commits everything as the release [version], and names it on top of
  /// `CHANGELOG.md`, at that commit; returns its commit.
  Future<String> release(String version) async {
    final commit = await this.commit();
    _version('''
## $version
<!-- at ${commit.substring(0, 8)} -->
<!-- released 2026-12-23T12:00:00Z -->

- feat: Adds what this release brought.
''');
    return commit;
  }

  /// Commits everything as the install [version], and names it on top of
  /// `CHANGELOG.md`, at that commit; returns its commit.
  Future<String> install(String version) async {
    final commit = await this.commit();
    _version('''
## $version
<!-- at ${commit.substring(0, 8)} -->

- feat: Adds what this install brought. <!-- 20261223120000-L80.md -->
''');
    return commit;
  }

  /// Writes [section] over the versions `CHANGELOG.md` names.
  void _version(String section) {
    final changelog = File('$path/CHANGELOG.md');
    final before = changelog.existsSync()
        ? changelog.readAsStringSync().substring('# Changelog\n'.length)
        : '';
    write('CHANGELOG.md', '# Changelog\n\n$section$before');
  }

  /// Commits everything, and returns the commit.
  Future<String> commit() async {
    await git(['add', '--all']);
    await git(['commit', '--quiet', '--message', 'Land']);
    final head = await git(['rev-parse', 'HEAD']);
    return (head.stdout as String).trim();
  }

  void write(String path, String content) {
    File('${directory.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  void delete(String path) => File('${directory.path}/$path').deleteSync();

  /// Runs git here, with no settings of the machine's.
  Future<ProcessResult> git(List<String> arguments) async {
    final result = await Process.run(
      'git',
      arguments,
      workingDirectory: directory.path,
      environment: const {
        'GIT_CONFIG_GLOBAL': '/dev/null',
        'GIT_CONFIG_NOSYSTEM': '1',
        'GIT_AUTHOR_NAME': 'Test',
        'GIT_AUTHOR_EMAIL': 'test@example.com',
        'GIT_COMMITTER_NAME': 'Test',
        'GIT_COMMITTER_EMAIL': 'test@example.com',
      },
    );
    if (result.exitCode != 0) {
      throw StateError('git $arguments: ${result.stderr}');
    }
    return result;
  }

  /// Runs another tool of the repository's, compiled as [tool], here, as
  /// `changelog.dart`.
  Future<ProcessResult> run(String tool, List<String> arguments) => Process.run(
    Platform.resolvedExecutable,
    [tool, ...arguments],
    workingDirectory: directory.path,
  );

  /// Runs the check, compiled as [tool], here.
  Future<ProcessResult> check(
    String tool, [
    List<String> arguments = const [],
  ]) => Process.run(Platform.resolvedExecutable, [
    tool,
    ...arguments,
  ], workingDirectory: directory.path);

  static String _capitalized(String text) =>
      '${text[0].toUpperCase()}${text.substring(1)}';

  static String _fileOf(String type) => type
      .replaceAllMapped(
        RegExp('[A-Z]'),
        (match) => '_${match[0]!.toLowerCase()}',
      )
      .substring(1);

  static String _defaultOf(String type) => switch (type) {
    'bool' => 'false',
    'int' => '0',
    'String' => "''",
    _ => 'const []',
  };
}

/// A method of a generated endpoint: a call, or a stream.
final class EndpointMethod {
  /// A call [name] that takes [arguments], each `<type> <name>`, and
  /// returns [returns].
  const EndpointMethod.call(
    this.name, {
    this.arguments = const [],
    this.returns = 'void',
  }) : _stream = false;

  /// A stream [name] of [returns], each message, that takes [arguments].
  const EndpointMethod.stream(
    this.name, {
    this.arguments = const [],
    required this.returns,
  }) : _stream = true;

  final String name;
  final List<String> arguments;
  final String returns;
  final bool _stream;

  String _source(String endpoint) {
    final type = _prefixed(returns);
    final required = [
      for (final argument in arguments)
        if (!argument.split(' ').first.endsWith('?')) _prefixed(argument),
    ];
    final optional = [
      for (final argument in arguments)
        if (argument.split(' ').first.endsWith('?')) _prefixed(argument),
    ];
    final parameters = [
      ...required,
      if (optional.isNotEmpty) '{${optional.join(', ')}}',
    ].join(', ');
    final map = arguments
        .map((argument) => argument.split(' ').last)
        .map((name) => "'$name': $name")
        .join(', ');
    final call = _stream
        ? 'caller.callStreamingServerEndpoint<_ida.Stream<$type>, $type>(\n'
              "        '$endpoint',\n        '$name',\n        {$map},\n        {},\n      )"
        : 'caller.callServerEndpoint<$type>(\n'
              "        '$endpoint',\n        '$name',\n        {$map},\n      )";
    return '''

  _ida.${_stream ? 'Stream' : 'Future'}<$type> $name($parameters) =>
      $call;
''';
  }
}

/// A type, or an argument, its models taken from their imports, as the
/// generator writes them: `_im.ChatModel`.
String _prefixed(String type) =>
    type.replaceAllMapped(RegExp(r'\b([A-Z][A-Za-z]*)\b'), (match) {
      const core = {'String', 'List', 'Map', 'Set', 'DateTime', 'Duration'};
      final name = match[1]!;
      return core.contains(name) ? name : '_im.$name';
    });

/// The lines of the check's [output] under each way's heading, by it, as
/// "The last release's client against the new server".
Map<String, List<String>> waysOf(String output) {
  final ways = <String, List<String>>{};
  List<String>? lines;
  for (final line in output.split('\n')) {
    if (line.startsWith('  ')) {
      lines?.add(line.trim());
    } else if (line.endsWith(':')) {
      lines = ways[line.substring(0, line.length - 1)] = [];
    } else {
      lines = null;
    }
  }
  return ways;
}
