import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:yaml/yaml.dart';

import '../generated/protocol.dart' show ReviewLineKind;
import '../process_tree.dart';
import '../projects/ruddr_folder.dart';
import '../reviews/review_diff.dart' show DiffHunk, patchedFilesOf;
import '../serial.dart';
import '../starts/limits.dart';
import 'packed_patches.dart';
import 'team_settings.dart' show LandGenerator;

/// How an apply takes a patch whose conflicts are all in what's made from
/// its sources, never merged by hand, as a sibling's land leaves a unit's:
/// - its Serverpod server package's migration registry (S496), where each
///   adds its line at the end. The patch's own migration is the
///   generator's output over its base when its SQL is what Serverpod's own
///   diff makes from its predecessor's definition and its own
///   ([MigrationRemakes.judge]);
/// - the files its project's generators write ([LandGenerator]; S759),
///   where each adds its model's or its call's lines beside the other's.
///
/// What decides for a migration is its place, never a conflict (S769): one
/// that isn't the last of the tree it applies to, by its name, as Serverpod
/// orders them, conflicts in its registry, though git merges that, as when a
/// person put it in there by hand. A new database is made from the last
/// one's definition, which holds nothing of it.
///
/// One that conflicts anywhere else too, as in a model, conflicts.
enum MigrationRemake {
  /// It conflicts, as any other patch does.
  none,

  /// It applies without its registry, its own migration as written, and
  /// without the generated files it conflicts in: what a check of whether
  /// it applies needs, as the queue's tries on a new tip make, which never
  /// run a generator. One whose migration a person wrote SQL in, as the
  /// verdict kept for it says, conflicts; one with none kept applies, and
  /// is judged where it's made again.
  sort,

  /// Its sources are merged, and what conflicts is made again over the
  /// tree they give: the generated files by their project's generator, then
  /// its migration by the project's own `serverpod_cli`, once it's found
  /// to be the generator's output; one a person wrote SQL in conflicts.
  remake,
}

/// What an apply made of a patch that conflicted in nothing but what's made
/// from its sources ([MigrationRemake]): the generated files it conflicted
/// in, [generated], none for none (S759), and its [migration] (S496), null
/// for one that applied; each made again with [made], else left out as it
/// was sorted.
final class RemadePatch {
  const RemadePatch({
    required this.made,
    this.generated = const [],
    this.migration,
  });

  final bool made;
  final List<String> generated;
  final RemadeMigration? migration;

  /// What it says of what was made again: `its generated code made again`,
  /// its migration's words ([RemadeMigration.words]), or both.
  String get words => [
    if (generated.isNotEmpty) 'its generated code made again',
    ?migration?.words,
  ].join(' · ');

  /// What [patches], a land's own, say was made again, in a sentence of
  /// what happened to it, as `its generated code was made again`; null for
  /// none.
  static String? wereMade(Iterable<RemadePatch?> patches) {
    final made = [
      for (final each in patches)
        if (each != null && each.made) each,
    ];
    return switch ((
      made.any((each) => each.generated.isNotEmpty),
      made.any((each) => each.migration != null),
    )) {
      (false, false) => null,
      (true, false) => 'its generated code was made again',
      (false, true) => 'its migration was made again',
      (true, true) => 'its generated code and its migration were made again',
    };
  }
}

/// What an apply made of a patch's migration (S496): sorted, or made
/// again.
final class RemadeMigration {
  const RemadeMigration({
    required this.replaced,
    required this.follows,
    this.version,
  });

  /// The patch's own migrations, which it no longer holds once made again.
  final List<String> replaced;

  /// The last migration of the tree it applied to, which the one made
  /// again follows.
  final String follows;

  /// The migration made again; null for one sorted alone, or one the
  /// generator found nothing to make for, as when a sibling made the same
  /// change.
  final String? version;

  /// What it says of it: that its migration was made again as [version],
  /// after [follows], or that it needed none.
  String get words => version == null
      ? 'its migration ${replaced.join(', ')} needs none over $follows'
      : 'its migration made again as $version, after $follows';
}

/// A make of a migration, or of generated code, that ended with Ruddr's
/// server (L540): one of its tools was told to end, as a stop of the
/// server's service tells every process in it, so what it was making says
/// nothing of the patch, and it is made again once the server is back.
final class RemakeStopped implements Exception {
  const RemakeStopped();

  @override
  String toString() => 'Ruddr\'s server stopped as a patch was made again';
}

/// A patch's own migrations in Serverpod server package [package] (S496),
/// from the repository's top, empty for the top itself, as its files say
/// them ([patchedFilesOf]): the folders it adds under the package's
/// `migrations/`, [versions], its every file there, [files], new, each
/// named in the lines it adds to its registry, and [predecessors], for each
/// of [versions] in its order the migration those lines say it follows: the
/// last of its hunks' lines before its own that comes before it by its name,
/// as Serverpod orders them, the patch's own or another's (S769); null when
/// they say none.
final class PatchMigration {
  const PatchMigration._(
    this.package,
    this.registry,
    this.versions,
    this.files,
    this.predecessors,
  );

  final String package;

  /// Its registry's path, from the repository's top.
  final String registry;
  final List<String> versions;

  /// The files of its migrations, from the top.
  final List<String> files;

  final List<String?> predecessors;

  /// The folder of its migrations, from the top: `<package>/migrations/`.
  String get folder => registry.substring(0, registry.lastIndexOf('/') + 1);

  /// The registry's name in a Serverpod package's `migrations/`.
  static const registryName = 'migration_registry.txt';

  /// [patch]'s, for its registry at [registry]; null for one that does
  /// anything else under its `migrations/`: changes or deletes a
  /// migration there, removes a line of the registry, or adds one that
  /// names no folder it adds.
  static PatchMigration? of(String patch, String registry) {
    if (!registry.endsWith('migrations/$registryName')) return null;
    final folder = registry.substring(0, registry.lastIndexOf('/') + 1);
    final package = folder == 'migrations/'
        ? ''
        : folder.substring(0, folder.length - '/migrations/'.length);
    final added = <String>{};
    final files = <String>[];
    List<DiffHunk>? hunks;
    for (final file in patchedFilesOf(patch)) {
      final path = file.to ?? file.from;
      if (path == null || !path.startsWith(folder)) continue;
      if (path == registry && file.from == registry) {
        hunks = file.hunks;
        continue;
      }
      final rest = path.substring(folder.length);
      final slash = rest.indexOf('/');
      // Each other file there is new, in a folder of its own.
      if (slash < 1 || file.from != null) return null;
      added.add(rest.substring(0, slash));
      files.add(path);
    }
    if (hunks == null || added.isEmpty) return null;
    final versions = <String>[];
    final predecessors = <String?>[];
    final before = <String>[];
    for (final hunk in hunks) {
      for (final line in hunk.lines) {
        final text = line.text.trim();
        switch (line.kind) {
          case ReviewLineKind.removed:
            return null;
          case ReviewLineKind.added when text.isNotEmpty:
            versions.add(text);
            predecessors.add(
              before.where((each) => each.compareTo(text) < 0).lastOrNull,
            );
            before.add(text);
          case ReviewLineKind.context
              when text.isNotEmpty && !text.startsWith('#'):
            before.add(text);
          default:
            break;
        }
      }
    }
    if (versions.length != added.length || !versions.every(added.contains)) {
      return null;
    }
    return PatchMigration._(package, registry, versions, files, predecessors);
  }
}

/// The text of the file at [path], from the repository's top, as the patch
/// at [patch] adds it, new there: null for a patch that adds none there, or
/// can't be read.
Future<String?> addedBy(String patch, String path) async {
  final String text;
  try {
    final bytes = await PackedPatches.bytesOf(patch);
    if (bytes == null) return null;
    text = utf8.decode(bytes, allowMalformed: true);
  } on FileSystemException {
    return null;
  }
  for (final file in patchedFilesOf(text)) {
    if (file.from == null && file.to == path) {
      return [
        for (final hunk in file.hunks)
          for (final line in hunk.lines) line.text,
      ].join('\n');
    }
  }
  return null;
}

/// Where Serverpod's own tools make a patch's migration again, and judge
/// it, and a project's generators its generated code (S759), for the
/// repositories it's asked of (S496): a folder for each
/// ([of]), its `remake/` beside its review worktrees in `.ruddr/`, or
/// [root] for all of them when given, as a test shares one, and within it
/// `checks/`, where a scratch index's checks make theirs (S599). [dart]
/// runs with [environment] beside the server's own, as your login shell's
/// PATH finds it. One make runs at a time in each folder, and the two
/// share their verdicts.
final class MigrationRemakes {
  MigrationRemakes({
    this.dart = 'dart',
    this.environment,
    this.root,
    this.within = makesWithin,
  });

  final String dart;
  final Map<String, String>? environment;
  final String? root;

  /// How long each of those tools may take.
  final Duration within;

  /// The `definition.json` of migration `version` under the registry
  /// `registry`, from the top, for one no tree holds any more: as the patch
  /// a land made again over holds it, a migration a sibling's land replaced
  /// (S496; `LandRemade.replaced`), or as an earlier round of a unit that
  /// another is built over does (S719). The units give it once they start,
  /// null for none.
  Future<String?> Function(String registry, String version)? replaced;

  final _makes = KeyedSerial<String>('migrations');

  /// The folder [repository]'s migrations are made again in: its main
  /// repository, as its caller found it. With [checks], the one a scratch
  /// index's checks make theirs in, beside the review worktrees' and
  /// lands', so a check never waits for a worktree's make (S599).
  MigrationRemakeFolder of(String repository, {bool checks = false}) {
    final folder = root ?? '$repository/${RuddrFolder.name}/remake';
    return MigrationRemakeFolder._(
      this,
      checks ? '$folder/checks' : folder,
      '$folder/verdicts',
    );
  }

  /// What a verdict says of a migration that's the generator's output.
  static const generated = 'generated';

  /// The program that judges a migration (S496): given a server package's
  /// folder, a migration's own `definition.json` and `migration.sql`, and
  /// the `definition.json` of each migration it may follow, it exits 0 when
  /// that SQL is what Serverpod's own generator makes from one of those and
  /// its own, tried in their order (S769), byte for byte, as
  /// `create-migration` makes it: the actions between them, then their SQL
  /// in the package's dialect, the modules it unregisters those the one
  /// before has installed and its own doesn't. It exits 1 when it's what it
  /// makes from none: a statement a person added, left out or changed.
  /// Nothing of its SQL is read but that equality.
  /// It reads the project's pinned `serverpod_cli`'s own pieces, four of
  /// them from its and its database's `src/`, so a Serverpod that moves
  /// them makes it fail to compile. What fails it otherwise, it says in
  /// one line, and exits 2.
  static const comparison = r'''
import 'dart:convert';
import 'dart:io';

import 'package:serverpod_cli/analyzer.dart';
import 'package:serverpod_cli/src/config/experimental_feature.dart';
import 'package:serverpod_cli/src/database/migration.dart';
import 'package:serverpod_cli/src/database/sql_generator.dart';
import 'package:serverpod_database/serverpod_database.dart';
import 'package:serverpod_database/src/definition/definition_normalizer.dart';

Future<void> main(List<String> args) async {
  try {
    final [folder, definition, written, ...befores] = args;
    CommandLineExperimentalFeatures.initialize(const []);
    final config = await GeneratorConfig.load(
      serverRootDir: folder,
      interactive: false,
    );
    final dialect = config.databaseDialect;
    DatabaseDefinition read(String path) => normalizeDefinitionToV2(
      DatabaseDefinition.fromJson(
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>,
      ),
    );
    final target = read(definition);
    final own = File(written).readAsStringSync();
    for (final before in befores) {
      final source = read(before);
      final sql = SqlGenerator.forDialect(dialect).generateDatabaseMigrationSql(
        generateDatabaseMigration(
          databaseSource: source,
          databaseTarget: target,
        ),
        target.forDialect(dialect, logWarnings: (_) {}),
        installedModules: target.installedModules,
        removedModules: [
          for (final module in source.installedModules)
            if (!target.installedModules.any(
              (installed) => installed.module == module.module,
            ))
              module,
        ],
      );
      if (sql == own) exit(0);
    }
    exit(1);
  } on Object catch (error) {
    stderr.writeln('$error'.split('\n').first);
    exit(2);
  }
}
''';
}

/// The folder where [MigrationRemakes] makes one repository's migrations
/// again (S496), and its generated code (S759), [path]. It holds:
/// - `tree/`, the tree a patch is made again over, checked out whole,
///   its server package's path dependencies with it, and its index,
///   `tree.index`, which moves it to the next tree by the files that
///   changed alone, as a review's worktree moves, so its packages' build
///   (`.dart_tool/`, which git ignores) stays warm from one to the next;
/// - `own/`, a patch's own migrations as it wrote them, to judge;
/// - `compare-<text>-<version>.dill`, the program that judges a migration,
///   as [MigrationRemakes.comparison] holds it, `<text>` from its sha256,
///   compiled once for each `serverpod_cli` version, those of an earlier
///   text gone (S769);
/// - `verdicts/<sha256>`, the verdict on each patch judged, by its sha256,
///   and on each commit of a line of units whose migration was made again,
///   by that of the commit under it and its own tree (S806):
///   [MigrationRemakes.generated], or the words that say why it isn't,
///   in the repository's folder, which its checks' folder shares.
final class MigrationRemakeFolder {
  MigrationRemakeFolder._(this._remakes, this.path, this._verdicts);

  final MigrationRemakes _remakes;
  final String path;

  /// Where the verdicts are kept.
  final String _verdicts;

  /// What the tool that failed here ran as, ended with and printed, whole,
  /// for the log of the land or the hand-in that asked (L540); null while
  /// none has.
  String? get said => _said;
  String? _said;

  /// Where a tree is checked out to make a migration over.
  String get tree => '$path/tree';

  /// The index that tree is moved by.
  String get treeIndex => '$path/tree.index';

  /// Where a patch's own migrations are written to judge.
  String get own => '$path/own';

  /// The verdict kept for the patch whose sha256 is [sha]:
  /// [MigrationRemakes.generated], or why it isn't; null for none kept.
  Future<String?> verdictOf(String sha) async {
    try {
      return (await File('$_verdicts/$sha').readAsString()).trim();
    } on FileSystemException {
      return null;
    }
  }

  /// Keeps [verdict] for the patch whose sha256 is [sha], written whole
  /// first under a name of this folder's own, as the other folder of its
  /// repository may keep one for the same patch at once.
  Future<void> keepVerdict(String sha, String verdict) async {
    await Directory(_verdicts).create(recursive: true);
    final part = File('$_verdicts/$sha.${path.hashCode}.part');
    await part.writeAsString('$verdict\n', flush: true);
    await part.rename('$_verdicts/$sha');
  }

  /// [run], once the makes before it in this folder ended.
  Future<T> locked<T>(Future<T> Function() run) =>
      _remakes._makes.run(path, run);

  /// Fetches the packages of server package [package] in the tree, from
  /// the machine's cache alone; null once fetched, else why not.
  Future<String?> fetch(String package) async {
    final got = await _dart(_packageIn(package), ['pub', 'get', '--offline']);
    return got.exitCode == 0 ? null : 'dart pub get: ${_reasonOf(got)}';
  }

  /// The `definition.json` of each migration that [patch]'s at [at] of its
  /// versions may have been made over: its predecessor's, the one its
  /// registry's lines say it follows, then each one's before it, of the
  /// patch's own and of the tree's, the nearest first, as a person who put
  /// it in there by hand may have put a sibling's between the two (S769).
  /// None for its first when its predecessor's is nowhere, or when its
  /// lines name none and the tree has none before it.
  Future<List<String>> predecessorsOf(
    PatchMigration patch,
    int at, {
    List<String> under = const [],
  }) async {
    final stated = await _predecessorOf(patch, at, under);
    if (at == 0 && stated == null && patch.predecessors[at] != null) {
      return const [];
    }
    final folder = Directory('$tree/${patch.folder}');
    final before =
        {
              ...patch.versions,
              if (await folder.exists())
                await for (final entry in folder.list())
                  if (entry is Directory)
                    entry.path.substring(entry.path.lastIndexOf('/') + 1),
            }
            .where((version) => version.compareTo(patch.versions[at]) < 0)
            .toList()
          ..sort((a, b) => b.compareTo(a));
    return [
      ?stated,
      for (final version in before)
        if (_definitionOf(patch, version) case final path
            when path != stated && await File(path).exists())
          path,
    ];
  }

  /// Where [version]'s `definition.json` is: among [patch]'s own, for one of
  /// its versions, else in the tree.
  String _definitionOf(PatchMigration patch, String version) =>
      '${patch.versions.contains(version) ? own : tree}/'
      '${patch.folder}$version/definition.json';

  /// The `definition.json` of the predecessor of [patch]'s migration at
  /// [at], the one its registry's lines say it follows: the patch's own;
  /// else the tree's; else, for one made again under another name as its
  /// patch applied, as that patch holds it, the last of those [under] this
  /// one first, in the order they applied (S719); else as
  /// [MigrationRemakes.replaced] gives it. One neither holds is written
  /// here. Null when none has it, or its registry's lines name none.
  Future<String?> _predecessorOf(
    PatchMigration patch,
    int at,
    List<String> under,
  ) async {
    final version = patch.predecessors[at];
    if (version == null) return null;
    final here = _definitionOf(patch, version);
    if (await File(here).exists()) return here;
    final definition = '${patch.folder}$version/definition.json';
    String? text;
    for (final each in under.reversed) {
      if ((text = await addedBy(each, definition)) != null) break;
    }
    text ??= await _remakes.replaced?.call(patch.registry, version);
    if (text == null) return null;
    final written = File('$path/before/$version.json');
    await written.parent.create(recursive: true);
    await written.writeAsString(text);
    return written.path;
  }

  /// Judges a patch's migrations of server package [package], their files
  /// in [own] under its `migrations/` as the patch holds them, each by its
  /// name in [befores], in their order, over the `definition.json` of each
  /// migration it may have been made over, which that gives it
  /// ([predecessorsOf]): [MigrationRemakes.generated] when each one's SQL is
  /// what Serverpod's own generator makes of one of those and its own
  /// ([MigrationRemakes.comparison]); else the words that say which one
  /// isn't. Null, with [failed] told why, when it can't be judged here, as
  /// when Serverpod moved what the comparison imports.
  Future<String?> judge(
    String package, {
    required Map<String, List<String>> befores,
    required void Function(String why) failed,
  }) async {
    final server = _packageIn(package);
    final program = await _comparison(server, failed);
    if (program == null) return null;
    final mine = '$own/${package.isEmpty ? '' : '$package/'}migrations';
    for (final MapEntry(key: version, value: over) in befores.entries) {
      final compared = await _dart(server, [
        program,
        server,
        '$mine/$version/definition.json',
        '$mine/$version/migration.sql',
        ...over,
      ]);
      switch (compared.exitCode) {
        case 0:
          break;
        case 1:
          return 'its migration $version holds SQL the generator doesn\'t '
              'make';
        default:
          failed(
            'its migration $version couldn\'t be judged: '
            '${_reasonOf(compared)}',
          );
          return null;
      }
    }
    return MigrationRemakes.generated;
  }

  /// Runs [generator] in the tree, as its project's settings give it, by
  /// bash from the tree's top (S759); null once it ended well, else why
  /// not.
  Future<String?> generate(LandGenerator generator) async {
    final ran = await _ran(
      '/bin/bash',
      ['-c', generator.run],
      cwd: tree,
      as: generator.run,
    );
    return ran.exitCode == 0 ? null : '${generator.name}: ${_reasonOf(ran)}';
  }

  /// Makes a migration of server package [package] in the tree with the
  /// project's own `serverpod_cli`; null once it ended, made or with
  /// nothing to make, else why not, as when its warnings stop it.
  Future<String?> create(String package) async {
    final made = await _dart(_packageIn(package), [
      'run',
      'serverpod_cli',
      '--no-analytics',
      'create-migration',
    ]);
    return made.exitCode == 0
        ? null
        : 'serverpod_cli create-migration: ${_reasonOf(made)}';
  }

  /// The program that judges a migration, compiled here for the
  /// `serverpod_cli` version server package [server] locks, from
  /// [MigrationRemakes.comparison] as this server has it, those of an
  /// earlier server's text removed; null, with [failed] told why, when it
  /// can't be.
  Future<String?> _comparison(
    String server,
    void Function(String why) failed,
  ) async {
    final version = await _lockedVersion(server, 'serverpod_cli');
    if (version == null) {
      failed('its package locks no serverpod_cli');
      return null;
    }
    final text = sha256
        .convert(utf8.encode(MigrationRemakes.comparison))
        .toString()
        .substring(0, 12);
    final program = '$path/compare-$text-$version.dill';
    if (await File(program).exists()) return program;
    final source = File('$path/compare.dart');
    await source.writeAsString(MigrationRemakes.comparison);
    final compiled = await _dart(server, [
      'compile',
      'kernel',
      '--packages=$server/.dart_tool/package_config.json',
      source.path,
      '-o',
      '$program.part',
    ]);
    if (compiled.exitCode != 0) {
      failed(
        'Serverpod\'s own comparison didn\'t compile under serverpod_cli '
        '$version: ${_reasonOf(compiled)}',
      );
      return null;
    }
    await File('$program.part').rename(program);
    await for (final entry in Directory(path).list()) {
      final name = entry.path.substring(entry.path.lastIndexOf('/') + 1);
      if (entry is File &&
          name.startsWith('compare-') &&
          !name.startsWith('compare-$text-')) {
        await entry.delete();
      }
    }
    return program;
  }

  /// The version of [name] that [server]'s `pubspec.lock` locks; null for
  /// none.
  static Future<String?> _lockedVersion(String server, String name) async {
    try {
      final lock = loadYaml(await File('$server/pubspec.lock').readAsString());
      final packages = lock is Map ? lock['packages'] : null;
      final package = packages is Map ? packages[name] : null;
      final version = package is Map ? package['version'] : null;
      if (version is String) return version;
    } on Object {
      return null;
    }
    return null;
  }

  String _packageIn(String package) =>
      package.isEmpty ? tree : '$tree/$package';

  /// What `dart` [args] ended with in [cwd] ([_ran]).
  Future<ProcessResult> _dart(String cwd, List<String> args) =>
      _ran(_remakes.dart, args, cwd: cwd, as: 'dart ${args.join(' ')}');

  /// What [program] [args] ended with in [cwd], kept as [said], named [as],
  /// when it failed, as one that took more than [MigrationRemakes.within]
  /// did, by these words.
  ///
  /// Throws [RemakeStopped] for one told to end, as the server's stop tells
  /// it, itself or what a shell ran, whose exit is then 128 and the signal.
  Future<ProcessResult> _ran(
    String program,
    List<String> args, {
    required String cwd,
    required String as,
  }) async {
    final process = await Process.start(
      program,
      args,
      workingDirectory: cwd,
      environment: _remakes.environment,
    );
    ProcessResult ran;
    try {
      ran = await ranWithin(
        process,
        _remakes.within,
        executable: program,
        arguments: args,
      );
    } on TookTooLong catch (error) {
      ran = ProcessResult(process.pid, _tookTooLong, '', error.message);
    }
    final told = ProcessSignal.sigterm.signalNumber;
    if (ran.exitCode == -told || ran.exitCode == 128 + told) {
      throw const RemakeStopped();
    }
    if (ran.exitCode != 0) {
      _said = [
        '$as, in $cwd: exit ${ran.exitCode}',
        for (final printed in ['${ran.stdout}', '${ran.stderr}'])
          if (printed.trim().isNotEmpty) printed.trimRight(),
        '',
      ].join('\n');
    }
    return ran;
  }

  /// The exit of one that took too long, as `timeout`'s: none of the
  /// comparison's own.
  static const _tookTooLong = 124;

  /// Why [result]'s tool failed, in its own words: the last line of its
  /// errors, and of its output only where it wrote no errors (L540), as
  /// pub's output ends with what it was doing, not with what failed it.
  static String _reasonOf(ProcessResult result) =>
      _lastLineOf('${result.stderr}') ??
      _lastLineOf('${result.stdout}') ??
      'exit ${result.exitCode}';

  /// The last line of [text] that isn't empty or a frame of a Dart stack
  /// trace, as the comparison and Serverpod's commands end with their
  /// words, and an error they didn't catch with its trace after it; null
  /// for none.
  static String? _lastLineOf(String text) => [
    for (final line in text.split('\n'))
      if (line.trim() case final words
          when words.isNotEmpty && !_frame.hasMatch(words))
        words,
  ].lastOrNull;

  /// A line of a Dart stack trace's: a frame, or where it awaited.
  static final _frame = RegExp(r'^(#\d+\s|<asynchronous suspension>$)');
}
