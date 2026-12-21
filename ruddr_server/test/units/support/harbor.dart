import 'dart:io';

import 'package:test/test.dart';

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
  /// and the one migration made of them, with its registry. Its
  /// `.gitignore` leaves out what fetching its packages writes.
  final Map<String, String> committed;

  /// The Serverpod version its pubspecs pin: this server's.
  static const serverpod = '4.2.0';

  /// harbor with [models], `lib/src/<name>.spy.yaml` each, by its name,
  /// and the migration its `serverpod_cli` makes of them (mechanics only).
  static Future<Harbor> make(Map<String, String> models) async {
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
          '  serverpod_cli: $serverpod\n',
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
    final (:migration, files: made) = await harbor._created();
    if (migration == null) throw StateError('harbor made no migration');
    files.addAll(made);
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

  Future<void> _dart(List<String> args) async {
    final ran = await Process.run('dart', args, workingDirectory: _server);
    if (ran.exitCode != 0) {
      throw StateError('dart ${args.join(' ')}: ${ran.stdout}${ran.stderr}');
    }
  }
}
