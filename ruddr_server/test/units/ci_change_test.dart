import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../projects/support/folders.dart';
import '../support/executables.dart';
import '../support/held_programs.dart';

/// What of a pull request its checks on GitHub read as its change (S670;
/// tool/ci/tests.sh --change, tool/ci/parts.sh --pull): one of Ruddr's own
/// lands, made over the pull requests ahead of it, its head's last commit
/// alone, and any other its whole change; and no part for a head made again
/// as its last one passed, the two the same, in their own trees and in the
/// trees under them, but for the changelog's entries.
void main() {
  group(
    'Given main holding notes.txt, and a pull request whose head is two commits over it, the first writing server/s80.txt and the last app/s81.txt,',
    () {
      late _Pull pull;

      setUpAll(() async {
        pull = await _Pull.start();
        await pull.push([
          {'server/s80.txt': 'S80\n'},
          {'app/s81.txt': 'S81\n'},
        ]);
      });

      test(
        'when its checks read what it changes, its branch unit/S81 of the repository itself, '
        'then they read app/s81.txt alone.',
        () async {
          final changed = await pull.changed(branch: 'unit/S81');

          expect(changed, ['app/s81.txt']);
        },
      );

      test(
        'when its checks read what it changes, its branch unit/S81 of a fork, '
        'then they read both files, as a fork\'s branch may take any name.',
        () async {
          final changed = await pull.changed(branch: 'unit/S81', fork: true);

          expect(changed, ['app/s81.txt', 'server/s80.txt']);
        },
      );

      test(
        'when its checks read what it changes, its branch fix-notes of the repository itself, '
        'then they read both files.',
        () async {
          final changed = await pull.changed(branch: 'fix-notes');

          expect(changed, ['app/s81.txt', 'server/s80.txt']);
        },
      );
    },
  );

  group(
    'Given a land\'s pull request from unit/S81, its head writing app/s81.txt over a commit writing server/s80.txt, whose checks passed, '
    'and main moved since by a merge of its own writing server/s80.txt and its changelog\'s entry, changelog.d/s80.md,',
    () {
      late _Pull pull;
      late String passed;

      setUp(() async {
        pull = await _Pull.start();
        passed = await pull.push([
          {'server/s80.txt': 'S80\n'},
          {'app/s81.txt': 'S81\n'},
        ]);
        await pull.merge({
          'server/s80.txt': 'S80\n',
          'changelog.d/s80.md': 'S80\n',
        });
      });

      test(
        'when its head is pushed again on main, writing app/s81.txt alone, '
        'then no part runs, as it differs from what its last head passed on in that entry alone.',
        () async {
          await pull.push([
            {'app/s81.txt': 'S81\n'},
          ]);

          final run = await pull.partsRun(before: passed, checks: 'success');

          expect(run, isEmpty);
        },
      );

      test(
        'when its head is pushed again on main, writing app/s81.txt alone, its last head\'s checks failed, '
        'then the app, which its last commit touches, runs.',
        () async {
          await pull.push([
            {'app/s81.txt': 'S81\n'},
          ]);

          final run = await pull.partsRun(before: passed, checks: 'failure');

          expect(run, ['app']);
        },
      );

      test(
        'when main takes tool/s82.txt too, a file of no part, and its head is pushed again there, writing app/s81.txt alone, '
        'then the app, which its last commit touches, runs, as its checks may read tool/s82.txt, which no run of its own was over.',
        () async {
          await pull.merge({'tool/s82.txt': 'S82\n'});
          await pull.push([
            {'app/s81.txt': 'S81\n'},
          ]);

          final run = await pull.partsRun(before: passed, checks: 'success');

          expect(run, ['app']);
        },
      );

      test(
        'when its head is pushed again on main, writing app/s81.txt otherwise, '
        'then the app, which its last commit touches, runs.',
        () async {
          await pull.push([
            {'app/s81.txt': 'S81, otherwise\n'},
          ]);

          final run = await pull.partsRun(before: passed, checks: 'success');

          expect(run, ['app']);
        },
      );
    },
  );

  group(
    'Given a repository of two parts, server, of server/, and app, of app/, '
    'and a pull request whose head is two commits over main, writing server/s80.txt and server/s81.txt,',
    () {
      late _Pull pull;

      setUpAll(() async {
        pull = await _Pull.start();
        await pull.push([
          {'server/s80.txt': 'S80\n'},
          {'server/s81.txt': 'S81\n'},
        ]);
      });

      test(
        'when its checks take their parts, its branch line/3f1a of the repository itself, '
        'then both parts run, as the units of a line have had no run there.',
        () async {
          final run = await pull.partsRun(branch: 'line/3f1a');

          expect(run, ['server', 'app']);
        },
      );

      test(
        'when its checks take their parts, its branch line/3f1a of a fork, '
        'then the server alone runs, as a fork\'s branch may take any name.',
        () async {
          final run = await pull.partsRun(branch: 'line/3f1a', fork: true);

          expect(run, ['server']);
        },
      );
    },
  );

  group(
    'Given a land\'s pull request from unit/S81, its head writing app/s81.txt over a commit writing server/s80.txt, whose checks passed, '
    'and server/s80.txt never merged,',
    () {
      late _Pull pull;
      late String passed;

      setUp(() async {
        pull = await _Pull.start();
        passed = await pull.push([
          {'server/s80.txt': 'S80\n'},
          {'app/s81.txt': 'S81\n'},
        ]);
      });

      test(
        'when its head is pushed again on main, one commit writing both files, its tree the one that passed, '
        'then the server runs with the app, as no run of its own checked server/s80.txt.',
        () async {
          await pull.push([
            {'server/s80.txt': 'S80\n', 'app/s81.txt': 'S81\n'},
          ]);

          final run = await pull.partsRun(before: passed, checks: 'success');

          expect(run, ['server', 'app']);
        },
      );
    },
  );
}

/// A pull request on GitHub as its checks' checkout has it (mechanics
/// only): a repository, `origin` to its checkout, whose main holds
/// notes.txt; its head, [push]ed over main's tip; and its merge commit, of
/// main's tip and its head, which its checkout holds, with the checks'
/// scripts, its two parts, server, of server/, and app, of app/, and a `gh`
/// that answers a commit's checks.
final class _Pull {
  _Pull._(this._folder);

  final String _folder;
  String _head = '';

  String get _origin => '$_folder/origin';
  String get _checkout => '$_folder/checkout';

  static Future<_Pull> start() async {
    final pull = _Pull._(await scratchFolder('pull'));
    await Directory(pull._origin).create();
    await pull._git(['init', '-q', '-b', 'main']);
    // GitHub gives any commit of a repository's by its id.
    await pull._git(['config', 'uploadpack.allowAnySHA1InWant', 'true']);
    await pull._commit({'notes.txt': 'Notes\n'});
    return pull;
  }

  /// Has [commits], each the files it writes, on main's tip, as its head;
  /// returns the head.
  Future<String> push(List<Map<String, String>> commits) async {
    await _git(['checkout', '-q', '--detach', 'main']);
    for (final files in commits) {
      await _commit(files);
    }
    return _head = await _git(['rev-parse', 'HEAD']);
  }

  /// Has a commit writing [files] merged on main.
  Future<void> merge(Map<String, String> files) async {
    await _git(['checkout', '-q', 'main']);
    await _commit(files);
  }

  /// The files its checks read it changes, its branch [branch], of a fork
  /// when [fork].
  Future<List<String>> changed({
    required String branch,
    bool fork = false,
  }) async {
    await _checkedOut();
    final read = await _run(
      ['tool/ci/tests.sh', '--change'],
      await _event(branch: branch, fork: fork),
    );
    final diff = await _run([
      'git',
      'diff',
      '--name-only',
      ...read.split(' '),
    ], const {});
    return diff.split('\n');
  }

  /// The parts that run, its branch [branch], of a fork when [fork], pushed
  /// again from [before], whose `checks` ended [checks], or just opened with
  /// none.
  Future<List<String>> partsRun({
    String? before,
    String? checks,
    String branch = 'unit/S81',
    bool fork = false,
  }) async {
    await _checkedOut();
    final server = Directory.current.path;
    final touched = await heldProgram('tool/ci_touched.dart');
    writeExecutable('$_folder/bin/dart', '''
#!/bin/sh
shift 2
exec '${Platform.resolvedExecutable}' --packages='$server/.dart_tool/package_config.json' '$touched' "\$@"
''');
    writeExecutable('$_folder/bin/gh', '''
#!/bin/sh
case "\$2" in
  repos/owner/app/commits/$before/check-runs*)
    echo '{"check_runs":[{"conclusion":"$checks","app":{"slug":"github-actions"}}]}' ;;
  *) exit 1 ;;
esac
''');
    final printed = await _run([
      'tool/ci/parts.sh',
      '--pull',
    ], await _event(branch: branch, fork: fork, before: before));
    return [
      for (final line in printed.split('\n'))
        if (line.endsWith('=true')) line.split('=').first,
    ];
  }

  /// Its merge commit checked out, with the checks' scripts beside it.
  Future<void> _checkedOut() async {
    await _git(['checkout', '-q', '--detach', 'main']);
    await _git([
      'merge',
      '-q',
      '--no-ff',
      '-m',
      'Merge the pull request',
      _head,
    ]);
    await _git(['update-ref', 'refs/pull/1/merge', 'HEAD']);
    await Process.run('git', ['clone', '-q', '--no-local', _origin, _checkout]);
    await _run(['git', 'fetch', '-q', 'origin', 'refs/pull/1/merge'], const {});
    await _run(['git', 'checkout', '-q', 'FETCH_HEAD'], const {});
    final repository = Directory.current.parent.path;
    for (final script in ['tests.sh', 'parts.sh']) {
      copyExecutable(
        '$repository/tool/ci/$script',
        '$_checkout/tool/ci/$script',
      );
    }
    writeExecutable('$_checkout/tool/ci/fetch.sh', '#!/bin/sh\n');
    await File(
      '$_checkout/tool/ci/parts.txt',
    ).writeAsString('server server/\napp app/\n');
    await Directory('$_checkout/ruddr_server').create();
  }

  /// The environment GitHub gives a run of its checks: its event, a push
  /// from [before] when given, its opening else.
  Future<Map<String, String>> _event({
    required String branch,
    bool fork = false,
    String? before,
  }) async {
    final event = File('$_folder/event.json');
    await event.writeAsString(
      jsonEncode({
        'action': before == null ? 'opened' : 'synchronize',
        'before': ?before,
        'pull_request': {
          'head': {
            'ref': branch,
            'repo': {'id': fork ? 2 : 1},
          },
          'base': {
            'repo': {'id': 1},
          },
        },
      }),
    );
    return {
      'GITHUB_EVENT_NAME': 'pull_request',
      'GITHUB_EVENT_PATH': event.path,
      'GITHUB_REPOSITORY': 'owner/app',
      'PATH': '$_folder/bin:${Platform.environment['PATH']}',
    };
  }

  Future<void> _commit(Map<String, String> files) async {
    for (final MapEntry(key: path, value: text) in files.entries) {
      await File('$_origin/$path').create(recursive: true);
      await File('$_origin/$path').writeAsString(text);
      await _git(['add', path]);
    }
    await _git(['commit', '-q', '-m', files.keys.join(', ')]);
  }

  Future<String> _git(List<String> args) => _ran(
    [
      'git',
      ...['-c', 'user.name=Test', '-c', 'user.email=test@example.com'],
      ...args,
    ],
    _origin,
    scratchGit,
  );

  Future<String> _run(List<String> command, Map<String, String> environment) =>
      _ran(command, _checkout, {...scratchGit, ...environment});

  static Future<String> _ran(
    List<String> command,
    String folder,
    Map<String, String> environment,
  ) async {
    final ran = await Process.run(
      command.first,
      command.skip(1).toList(),
      workingDirectory: folder,
      environment: environment,
    );
    if (ran.exitCode != 0) {
      throw StateError('${command.join(' ')}: ${ran.stdout}${ran.stderr}');
    }
    return '${ran.stdout}'.trim();
  }
}
