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
/// pins, its packages fetched from this server's own, as a member makes a
/// unit's.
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

  /// What writes them, as its project's settings run it from its top: its
  /// packages are fetched already, as each of its trees holds them.
  static const generates =
      'cd harbor_server && dart run serverpod_cli --no-analytics generate';

  /// harbor with [models], `lib/src/<name>.spy.yaml` each, by its name,
  /// and the migration its `serverpod_cli` makes of them; with [generates],
  /// what its generator writes of them too, its calls written over
  /// [_callsOwn] (mechanics only).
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
          '      source: system\n'
          '${generates ? await _callsOwn(folder.path) : ''}',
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
    await ownPubCache(harbor._packages['PUB_CACHE']!);
    await harbor._dart(['pub', 'get', '--offline']);
    // This server's own, the same version, when it's built already.
    if (lockedVersion('serverpod_cli') == serverpod) {
      if (builtProgram('serverpod_cli') case final built?) {
        final programs = '${harbor._server}/$builtPrograms';
        await Directory(programs).create(recursive: true);
        final copied = await Process.run('cp', ['-R', built, programs]);
        if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
      }
    }
    if (generates) await harbor._trainedByACall();
    final (:migration, files: made) = await harbor._created(
      trains: !generates,
    );
    if (migration == null) throw StateError('harbor made no migration');
    files.addAll(made);
    if (generates) files.addAll(await harbor._generated());
    return harbor;
  }

  /// Has the calls of the harbor in [folder] written over a package
  /// `serverpod` of its own: the pinned one's settings and migrations, which
  /// its generator reads as a module's, and a library of the two classes a
  /// call names. Its pubspec's lines that say so. The generator reads all
  /// that a call's file imports at each run, and Serverpod's own library is
  /// 1,791 files, 76 s of CPU a run where these two take 12 (S816).
  static Future<String> _callsOwn(String folder) async {
    final package = Directory('$folder/serverpod');
    await Directory('${package.path}/lib').create(recursive: true);
    for (final read in ['config', 'migrations']) {
      await Link('${package.path}/$read').create(
        '${packageFolder('serverpod')}/$read',
      );
    }
    await File('${package.path}/pubspec.yaml').writeAsString(
      'name: serverpod\n'
      'version: $serverpod\n'
      'environment:\n'
      '  sdk: ^3.12.2\n',
    );
    await File('${package.path}/lib/serverpod.dart').writeAsString(
      'abstract class Endpoint {}\n\n'
      'abstract class Session {}\n',
    );
    return 'dependency_overrides:\n'
        '  serverpod:\n'
        '    path: ${package.path}\n';
  }

  String get _server => '$_folder/harbor_server';

  /// Where its packages are fetched from, here and in its [remakes].
  Map<String, String> get _packages => {'PUB_CACHE': '$_folder/packages'};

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
    final files = sources.values.any((text) => text.contains('\ntable: '))
        ? (await _created()).files
        : const <String, String>{};
    await _putBack({...sources, ...generated, ...files}.keys, kept);
    return {
      ...sources,
      for (final MapEntry(key: path, value: text) in generated.entries)
        if (committed[path] != text) path: text,
      ...files,
    };
  }

  /// What its generator writes of [sources], its models and its endpoints
  /// by their paths from its top, over [committed]: every file of its
  /// [generated] folders. Its folder is left as [committed] holds it
  /// (mechanics only).
  Future<Map<String, String>> writing(Map<String, String> sources) async {
    final kept = await _written(sources);
    final written = await _generated();
    await _putBack({...sources, ...written}.keys, kept);
    return written;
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
  /// starts from that. The program that judges a migration, 30 s of CPU to
  /// compile, is there too once a test file before compiled it, by whose name a
  /// remake knows it (S796; mechanics only).
  Future<MigrationRemakes> remakes() async {
    final folder = await Directory.systemTemp.createTemp('remakes.');
    addTearDown(() => folder.delete(recursive: true));
    final remakes = MigrationRemakes(
      root: folder.path,
      environment: _packages,
    );
    final made = [
      remakes.of(folder.path),
      remakes.of(folder.path, checks: true),
    ];
    addTearDown(() async {
      for (final each in made) {
        await _judgesOf(each.path, to: _judges);
      }
    });
    for (final MigrationRemakeFolder(:path, :tree) in made) {
      await _judgesOf(_judges, to: path);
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
        '$tree/harbor_server/$builtPrograms',
      ).listSync(recursive: true)) {
        if (built is File) await built.setLastModified(ahead);
      }
    }
    return remakes;
  }

  /// Where the test files of a job keep the programs that judge a migration
  /// for each other, beside the servers they build, by the Dart that compiled
  /// them.
  static final _judges =
      '.dart_tool/test_server/judges-${Platform.version.split(' ').first}';

  /// Puts in folder [to] each of folder [from]'s programs that judge a
  /// migration that it doesn't have, each whole or not at all.
  static Future<void> _judgesOf(String from, {required String to}) async {
    if (!Directory(from).existsSync()) return;
    await Directory(to).create(recursive: true);
    for (final entry in Directory(from).listSync()) {
      final name = entry.uri.pathSegments.last;
      if (!name.startsWith('compare-') || !name.endsWith('.dill')) continue;
      if (File('$to/$name').existsSync()) continue;
      // In a folder of its own first: two test files of one dart test may put
      // the same one there at once.
      final part = await Directory(to).createTemp('part.');
      await (await File(entry.path).copy('${part.path}/$name')).rename(
        '$to/$name',
      );
      await part.delete();
    }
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
  /// none, and its files and its registry, by their paths from the top. With
  /// [trains], its `serverpod_cli` is kept as that run compiled it ([_cli]).
  Future<({String? migration, Map<String, String> files})> _created({
    bool trains = false,
  }) async {
    final registry = File('$_server/migrations/migration_registry.txt');
    final before = registry.existsSync()
        ? await registry.readAsLines()
        : const <String>[];
    await _cli('create-migration', trains: trains);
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

  /// Runs its `serverpod_cli`'s [command]; with [trains], kept as that run
  /// compiled it ([_trained]).
  Future<void> _cli(String command, {bool trains = false}) async {
    await _dart([
      if (trains) ...await _trained() else ...['run', 'serverpod_cli'],
      '--no-analytics',
      command,
    ]);
    if (trains) await File(_training).rename(await _program());
  }

  /// Keeps its `serverpod_cli` as a run that generates for a call compiled
  /// it, which reads its code as Dart's analyzer does: that call is in its
  /// folder for that run alone (S816).
  Future<void> _trainedByACall() async {
    final call = File('$_server/lib/src/train_endpoint.dart');
    await call.writeAsString(
      "import 'package:serverpod/serverpod.dart';\n\n"
      'class TrainEndpoint extends Endpoint {\n'
      '  Future<void> train(Session session) async {}\n'
      '}\n',
    );
    await _cli('generate', trains: true);
    await call.delete();
  }

  /// What runs its `serverpod_cli` once and writes it, as that run compiled
  /// it, to [_training]: in its program's place, every `dart run` of it after,
  /// here and in its [remakes], starts from there, where each compiled it
  /// anew, 3 s of CPU for 1 (S796).
  Future<List<String>> _trained() async => [
    '--packages=.dart_tool/package_config.json',
    '--snapshot-kind=app-jit',
    '--snapshot=$_training',
    await _program(),
  ];

  String get _training => '$_server/.dart_tool/serverpod_cli.trained';

  /// Its `serverpod_cli` as `dart run` keeps it built, built first where none
  /// is.
  Future<String> _program() async {
    final program = File(
      '$_server/$builtPrograms/serverpod_cli/bin/serverpod_cli.dart.snapshot',
    );
    if (!program.existsSync()) {
      await _dart(['run', 'serverpod_cli', '--no-analytics', 'version']);
    }
    return program.path;
  }

  /// What its generator writes of its folder as it is now, each file by its
  /// path from the top.
  Future<Map<String, String>> _generated() async {
    await _cli('generate');
    return generatedIn(_folder);
  }

  Future<void> _dart(List<String> args) async {
    final ran = await Process.run(
      'dart',
      args,
      workingDirectory: _server,
      environment: _packages,
    );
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
