import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import '../../support/built_programs.dart';

/// harbor, a Serverpod project of SQLite (S496; mechanics only): its
/// server package `harbor_server`, with its models in `lib/src/` and its
/// migrations in `migrations/`, and its client `harbor_client`, as a
/// repository's top holds them. Its migrations are made in a scratch
/// folder of its own by its own `serverpod_cli`, the version this server
/// pins, its packages fetched from this machine's cache, as a member
/// makes a unit's.
final class Harbor {
  Harbor._(this._folder, this.committed);

  final String _folder;

  /// Its files as a repository commits them, by their paths from its top:
  /// the packages' pubspecs and settings, its models as [make] gave them,
  /// the one migration made of them, with its registry, and, where [make]
  /// was asked to generate, what its generator writes of them. Its
  /// `.gitignore` leaves out what fetching its packages writes.
  final Map<String, String> committed;

  /// The Serverpod version its pubspecs pin: this server's.
  static const serverpod = '4.2.0';

  /// Where its server package's models and migrations are, from its top.
  static const sources = ['harbor_server/lib', 'harbor_server/migrations'];

  /// The folders its generator writes, from its top (S759).
  static const generated = [
    'harbor_server/lib/src/generated',
    'harbor_client/lib/src/protocol',
  ];

  /// What writes them, as its project's settings run it from its top.
  static const generates =
      'cd harbor_server && dart pub get --offline > /dev/null && '
      'dart run serverpod_cli --no-analytics generate';

  /// harbor with [models], `lib/src/<name>.spy.yaml` each, by its name,
  /// and the migration its `serverpod_cli` makes of them; with [generates],
  /// what its generator writes of them too (mechanics only).
  static Future<Harbor> make(
    Map<String, String> models, {
    bool generates = false,
  }) async {
    final folder = await Directory.systemTemp.createTemp('harbor.');
    addTearDown(() => folder.delete(recursive: true));
    final files = {
      '.gitignore': '.dart_tool/\npubspec.lock\n',
      'harbor_server/pubspec.yaml':
          'name: harbor_server\n'
          'publish_to: none\n'
          'environment:\n'
          '  sdk: ^3.12.2\n'
          'dependencies:\n'
          '  serverpod: $serverpod\n'
          'dev_dependencies:\n'
          '  serverpod_cli: $serverpod\n'
          // Making a migration opens no database, so its build takes the
          // system's SQLite, and never waits to download one.
          'hooks:\n'
          '  user_defines:\n'
          '    sqlite3:\n'
          '      source: system\n',
      'harbor_server/config/generator.yaml': 'type: server\n',
      'harbor_server/config/development.yaml':
          'apiServer:\n'
          '  port: 0\n'
          '  publicHost: localhost\n'
          '  publicPort: 0\n'
          '  publicScheme: http\n'
          'database:\n'
          '  filePath: harbor.db\n',
      'harbor_client/pubspec.yaml':
          'name: harbor_client\n'
          'publish_to: none\n'
          'environment:\n'
          '  sdk: ^3.12.2\n'
          'dependencies:\n'
          '  serverpod_client: $serverpod\n',
      for (final MapEntry(key: name, value: text) in models.entries)
        'harbor_server/lib/src/$name.spy.yaml': text,
    };
    for (final MapEntry(key: path, value: text) in files.entries) {
      final file = File('${folder.path}/$path');
      await file.parent.create(recursive: true);
      await file.writeAsString(text);
    }
    final harbor = Harbor._(folder.path, files);
    await harbor._dart(['pub', 'get', '--offline']);
    // This server's own, the same version, when it's built already.
    if (lockedVersion('serverpod_cli') == serverpod) {
      if (builtProgram('serverpod_cli') case final built?) {
        final programs = '${harbor._server}/.dart_tool/pub/bin';
        await Directory(programs).create(recursive: true);
        final copied = await Process.run('cp', ['-R', built, programs]);
        if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
      }
    }
    final (:migration, files: made) = await harbor._created();
    if (migration == null) throw StateError('harbor made no migration');
    files.addAll(made);
    if (generates) files.addAll(await harbor._generated());
    return harbor;
  }

  String get _server => '$_folder/harbor_server';

  /// The files a unit of harbor writes over [committed], with [over]'s
  /// files on it when given, a sibling's change it's made over, that sets
  /// its model [name] to [model], with the migration its `serverpod_cli`
  /// makes of it there, and its registry; [sql] added to that migration's
  /// `migration.sql` before its `COMMIT;` when given, as a person writes
  /// a data change in one. Its folder is left as [committed] holds it
  /// (mechanics only).
  Future<Map<String, String>> changing(
    String name,
    String model, {
    String? sql,
    Map<String, String> over = const {},
  }) async {
    final path = 'harbor_server/lib/src/$name.spy.yaml';
    final kept = await _written({...over, path: model});
    final (:migration, :files) = await _created();
    await _putBack({...over, path: model, ...files}.keys, kept);
    if (migration == null) throw StateError('$name made no migration');
    final written = 'harbor_server/migrations/$migration/migration.sql';
    return {
      path: model,
      ...files,
      if (sql != null)
        written: files[written]!.replaceFirst(
          RegExp(r'COMMIT;\s*$'),
          '$sql\n\nCOMMIT;\n',
        ),
    };
  }

  /// The files a unit of harbor writes over [committed] that writes
  /// [sources], its models and its endpoints by their paths from its top:
  /// those, each generated file that isn't as [committed] has it, and the
  /// migration its `serverpod_cli` makes of them, where they change a table,
  /// with its registry. Its folder is left as [committed] holds it
  /// (mechanics only).
  Future<Map<String, String>> generating(Map<String, String> sources) async {
    final kept = await _written(sources);
    final generated = await _generated();
    final (migration: _, :files) = await _created();
    await _putBack({...sources, ...generated, ...files}.keys, kept);
    return {
      ...sources,
      for (final MapEntry(key: path, value: text) in generated.entries)
        if (committed[path] != text) path: text,
      ...files,
    };
  }

  /// Its migrations' registry as a person leaves it by hand (S769): it lists
  /// [versions], in that order, whatever Serverpod's would be, under the
  /// words Serverpod heads it with (mechanics only).
  Map<String, String> registryByHand(List<String> versions) {
    const path = 'harbor_server/migrations/migration_registry.txt';
    final text = committed[path]!;
    final heading = text.substring(0, text.indexOf(registryIn(text).first));
    return {
      path: '$heading${versions.map((version) => '$version\n').join()}',
    };
  }

  /// What harbor's `serverpod_cli` says of [files], its server package's
  /// models and migrations as a commit holds them, by their paths from the
  /// top, over [committed]: the migration it makes, null for none, and
  /// its folder left as [committed] holds it (mechanics only).
  Future<String?> madeOver(Map<String, String> files) async {
    final kept = await _written(files);
    final (:migration, files: made) = await _created();
    await _putBack({...files, ...made}.keys, kept);
    return migration;
  }

  /// Where the migrations of patches on harbor are made again, a folder of
  /// its own: harbor's server package built in each of its trees already, as
  /// it is here, and as a folder that made one before holds it. A package's
  /// first `dart run` builds it, some half a minute, and every one after
  /// starts from that (mechanics only).
  Future<MigrationRemakes> remakes() async {
    final folder = await Directory.systemTemp.createTemp('remakes.');
    addTearDown(() => folder.delete(recursive: true));
    final remakes = MigrationRemakes(root: folder.path);
    for (final tree in [
      remakes.of(folder.path).tree,
      remakes.of(folder.path, checks: true).tree,
    ]) {
      await Directory('$tree/harbor_server').create(recursive: true);
      // With their times, by which `dart` tells what's built.
      final copied = await Process.run('cp', [
        '-Rp',
        '$_server/.dart_tool',
        '$_server/pubspec.lock',
        '$tree/harbor_server/',
      ]);
      if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
      // Newer than its packages whatever the remake writes there: `dart`
      // dates them again as it finds the pubspec.yaml that git puts in after
      // them, and would then build each program again (L548).
      final ahead = DateTime.now().add(const Duration(days: 1));
      for (final built in Directory(
        '$tree/harbor_server/.dart_tool/pub/bin',
      ).listSync(recursive: true)) {
        if (built is File) await built.setLastModified(ahead);
      }
    }
    return remakes;
  }

  /// Writes [files] in its folder, by their paths from the top; returns
  /// what its migrations' folder held before.
  Future<List<FileSystemEntity>> _written(Map<String, String> files) async {
    final kept = await Directory('$_server/migrations').list().toList();
    for (final MapEntry(key: path, value: text) in files.entries) {
      final file = File('$_folder/$path');
      await file.parent.create(recursive: true);
      await file.writeAsString(text);
    }
    return kept;
  }

  /// Puts [paths] back as [committed] holds them, and its migrations'
  /// folder as it [kept] it.
  Future<void> _putBack(
    Iterable<String> paths,
    List<FileSystemEntity> kept,
  ) async {
    for (final path in paths) {
      if (committed[path] case final text?) {
        await File('$_folder/$path').writeAsString(text);
      } else if (File('$_folder/$path').existsSync()) {
        await File('$_folder/$path').delete();
      }
    }
    for (final entry in await Directory(
      '$_server/migrations',
    ).list().toList()) {
      if (!kept.any((each) => each.path == entry.path)) {
        await entry.delete(recursive: true);
      }
    }
  }

  /// The migration `create-migration` made in its folder now, null for
  /// none, and its files and its registry, by their paths from the top.
  Future<({String? migration, Map<String, String> files})> _created() async {
    final registry = File('$_server/migrations/migration_registry.txt');
    final before = registry.existsSync()
        ? await registry.readAsLines()
        : const <String>[];
    await _dart(['run', 'serverpod_cli', '--no-analytics', 'create-migration']);
    final made = [
      for (final line in await registry.readAsLines())
        if (line.trim().isNotEmpty &&
            !line.startsWith('#') &&
            !before.contains(line))
          line.trim(),
    ];
    if (made.isEmpty) return (migration: null, files: <String, String>{});
    final migration = made.single;
    return (
      migration: migration,
      files: {
        'harbor_server/migrations/migration_registry.txt': await registry
            .readAsString(),
        for (final file in Directory(
          '$_server/migrations/$migration',
        ).listSync())
          if (file is File)
            'harbor_server/migrations/$migration/'
                '${file.path.substring(file.path.lastIndexOf('/') + 1)}': file
                .readAsStringSync(),
      },
    );
  }

  /// What its generator writes of its folder as it is now, each file by its
  /// path from the top.
  Future<Map<String, String>> _generated() async {
    await _dart(['run', 'serverpod_cli', '--no-analytics', 'generate']);
    return generatedIn(_folder);
  }

  Future<void> _dart(List<String> args) async {
    final ran = await Process.run('dart', args, workingDirectory: _server);
    if (ran.exitCode != 0) {
      throw StateError('dart ${args.join(' ')}: ${ran.stdout}${ran.stderr}');
    }
  }
}

/// The files harbor's generator writes that [folder], a tree of its, holds,
/// by their paths from its top (S759; mechanics only).
Future<Map<String, String>> generatedIn(String folder) async => {
  for (final each in Harbor.generated)
    if (Directory('$folder/$each').existsSync())
      await for (final file in Directory(
        '$folder/$each',
      ).list(recursive: true))
        if (file is File)
          file.path.substring(folder.length + 1): await file.readAsString(),
};

/// The migrations [files] adds, by their folders' names, in their order
/// (mechanics only).
List<String> migrationsIn(Map<String, String> files) => [
  for (final path in files.keys)
    if (RegExp(
          r'^harbor_server/migrations/([^/]+)/migration\.sql$',
        ).firstMatch(path)
        case final found?)
      found[1]!,
];

/// The migrations a registry's [text] lists, in their order (mechanics
/// only).
List<String> registryIn(String text) => [
  for (final line in text.split('\n'))
    if (line.trim().isNotEmpty && !line.startsWith('#')) line.trim(),
];

/// The columns of table [table] in a migration's [definition], in their
/// order (mechanics only).
List<String> columnsOf(String definition, String table) {
  final read = jsonDecode(definition) as Map<String, dynamic>;
  final tables = (read['tables'] as List).cast<Map<String, dynamic>>();
  final found = tables.singleWhere((each) => each['name'] == table);
  return [
    for (final column
        in (found['columns'] as List).cast<Map<String, dynamic>>())
      column['name'] as String,
  ];
}
