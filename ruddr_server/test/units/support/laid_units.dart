import 'dart:io';

import 'package:ruddr_server/src/units/land_line.dart';
import 'package:ruddr_server/src/units/landing.dart';
import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:ruddr_server/src/units/review_worktrees.dart';

import '../../chats/support/chat_world.dart' show scratchGit;
import '../../projects/support/folders.dart' show scratchFolder;

/// A line laid in a repository of its own, and its units' passed patches
/// (mechanics only).
final class LaidUnits {
  LaidUnits._(this._folder, this._remakes);

  final String _folder;
  final MigrationRemakes? _remakes;
  final _patches = <String, String>{};

  String get _repository => '$_folder/app';

  late final _reading = LineReading(
    Landing(environment: scratchGit),
    ReviewWorktrees(environment: scratchGit, remakes: _remakes),
  );

  /// main, holding [files], and HEAD off it, where the line goes, its
  /// migrations made again in [remakes]' folder, when given.
  static Future<LaidUnits> start([
    Map<String, String> files = const {'README.md': 'App\n'},
    MigrationRemakes? remakes,
  ]) async {
    final laid = LaidUnits._(await scratchFolder('laid'), remakes);
    await Directory(laid._repository).create();
    await laid._git(['init', '-q', '-b', 'main']);
    await laid.commit('main', files);
    await laid._git(['checkout', '-q', '--detach']);
    return laid;
  }

  /// Has [unit] passed with a patch over main writing [files], wherever the
  /// line stands.
  Future<void> pass(String unit, Map<String, String> files) async {
    final line = await at();
    await _git(['checkout', '-q', '--detach', 'main']);
    await _write(files);
    final patch = '$_folder/$unit.patch';
    await _git(['add', '-A']);
    await _git(['diff', '--cached', '--binary', '--output=$patch']);
    await _git(['reset', '-q', '--hard']);
    await _git(['checkout', '-q', '--detach', line]);
    _patches[unit] = patch;
  }

  /// Lays a commit [subject] writing [files].
  Future<void> commit(String subject, Map<String, String> files) async {
    await _write(files);
    await _git(['add', '-A']);
    await _git(['commit', '-q', '--allow-empty', '-m', subject]);
  }

  /// Lays a merge of [commit] as [subject].
  Future<void> merge(String subject, String commit) async {
    final tree = await _git(['rev-parse', 'HEAD^{tree}']);
    final made = await _git([
      'commit-tree',
      tree,
      '-p',
      'HEAD',
      '-p',
      commit,
      '-m',
      subject,
    ]);
    await backTo(made);
  }

  /// Where the line stands.
  Future<String> at() => _git(['rev-parse', 'HEAD']);

  Future<void> backTo(String commit) => _git(['reset', '-q', '--hard', commit]);

  /// The line read, nobody having read any of it by hand, each unit of
  /// [over] built over the one it names.
  Future<LandLine> read({Map<String, String> over = const {}}) async =>
      _reading.read(
        _repository,
        branch: 'main',
        tip: await _git(['rev-parse', 'main']),
        head: await at(),
        messages: {
          for (final subject in (await _git([
            'log',
            '--format=%s',
            'main..HEAD',
          ])).split('\n'))
            lineUnitOf(subject): 'feat: Add it',
        },
        reads: const [],
        unitsOf: (names) async => {
          for (final name in names)
            name: (
              name: name,
              isOver: false,
              patch: _patches[name],
              unpassed: null,
              reviewers: const {},
              over: over[name],
              needs: [?over[name]],
              lacks: const [],
            ),
        },
        refused: (_, _, _, _) async => const [],
      );

  /// What [tests] failing says of the line's units.
  Future<List<String>> failing(List<FailedTest> tests) async =>
      _reading.failing(_repository, tests, [
        for (final line in (await _git([
          'log',
          '--reverse',
          '--format=%H %s',
          'main..HEAD',
        ])).split('\n'))
          (
            unit: lineUnitOf(line.substring(41)),
            commit: line.substring(0, 40),
          ),
      ]);

  Future<void> _write(Map<String, String> files) async {
    for (final MapEntry(key: path, value: text) in files.entries) {
      await File('$_repository/$path').create(recursive: true);
      await File('$_repository/$path').writeAsString(text);
    }
  }

  Future<String> _git(List<String> args) async {
    final ran = await Process.run(
      'git',
      [
        '-c',
        'user.name=Test',
        '-c',
        'user.email=test@example.com',
        ...args,
      ],
      workingDirectory: _repository,
      environment: scratchGit,
    );
    if (ran.exitCode != 0) throw StateError('$args: ${ran.stderr}');
    return '${ran.stdout}'.trim();
  }
}
