import 'dart:io';

import 'package:test/test.dart';

/// The check, compiled once for every run.
late String check;

/// A scratch git repository whose `projects` branch holds `a_test.dart`,
/// where the check runs.
late Directory repo;

/// A test file whose descriptions, groups and waits all keep the rules.
const kept = '''
void main() {
  group('Given a chat at rest,', () {
    setUp(() {});

    test('when it opens, '
        'then its thread shows.', () {});
  });
}
''';

void main() {
  setUpAll(() async {
    final build = await Directory.systemTemp.createTemp('test-style-tool-');
    addTearDown(() => build.delete(recursive: true));
    check = '${build.path}/test_style.dill';
    final compiled = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'test_style.dart',
      '-o',
      check,
    ]);
    if (compiled.exitCode != 0) throw StateError('${compiled.stderr}');
  });

  setUp(() async {
    repo = await Directory.systemTemp.createTemp('test-style-repo-');
    addTearDown(() => repo.delete(recursive: true));
    await git(['init', '--quiet', '--initial-branch', 'projects']);
    write('test/a_test.dart', kept);
    await git(['add', '--all']);
    await git(['commit', '--quiet', '--message', 'Base']);
  });

  test(
    'Given a test file changed since projects with a when clause split across two strings, '
    'when the changes are checked, '
    'then the check reports the split at its second string, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, when it '
      'opens, then its thread shows.', () {});
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:3: a clause split across strings — keep each '
              'clause in one string literal, each literal ending with its comma '
              'or period and the next starting with Given, when, then, and or '
              'but\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since projects whose description ends a clause in each string and begins the next with when, then, and or but, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'and its draft kept, '
      'when it opens, '
      'then its thread shows, '
      'but its composer stays empty.', () {});
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (0, 'test_style: 1 changed test file, no misses.\n'),
      );
    },
  );

  test(
    'Given a test file whose group\'s setUp was taken out since projects, leaving it one test and no setup, '
    'when the changes are checked, '
    'then the check reports the group, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  group('Given a chat at rest,', () {
    test('when it opens, '
        'then its thread shows.', () {});
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:2: a group of one test — flatten it into its test, '
              "its description the start of the test's\n",
        ),
      );
    },
  );

  test(
    'Given a test file changed since projects with a group holding one test and its setUp, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write(
        'test/a_test.dart',
        kept.replaceFirst('setUp(() {});', '''
setUp(() {});

    tearDown(() {});'''),
      );

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (0, 'test_style: 1 changed test file, no misses.\n'),
      );
    },
  );

  test(
    'Given a test file changed since projects that waits a second with Future.delayed, '
    'when the changes are checked, '
    'then the check reports the sleep, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    await Future<void>.delayed(const Duration(seconds: 1));
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: a sleep — await the condition the test waits '
              'for, or control the clock, never a fixed delay\n',
        ),
      );
    },
  );

  test('Given a test file changed since projects that calls sleep, '
      'when the changes are checked, '
      'then the check reports the sleep, exiting 1.', () async {
    write('test/a_test.dart', '''
import 'dart:io';

void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () {
    sleep(const Duration(milliseconds: 50));
  });
}
''');

    final result = await style(['check']);

    expect(
      (result.exitCode, result.stdout),
      (
        1,
        'test/a_test.dart:7: a sleep — await the condition the test waits '
            'for, or control the clock, never a fixed delay\n',
      ),
    );
  });

  test(
    'Given a test file changed since projects that yields a turn with Future.delayed of Duration.zero, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    await Future.delayed(Duration.zero);
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (0, 'test_style: 1 changed test file, no misses.\n'),
      );
    },
  );

  test(
    'Given projects holding a group of one test in a_test.dart, and a change since to that file\'s other lines alone, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  group('Given a chat at rest,', () {
    test('when it opens, '
        'then its thread shows.', () {});
  });
}

void helper() {}
''');
      await git(['commit', '--quiet', '--all', '--message', 'Old group']);
      write('test/a_test.dart', '''
void main() {
  group('Given a chat at rest,', () {
    test('when it opens, '
        'then its thread shows.', () {});
  });
}

void helper() => print('changed');
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (0, 'test_style: 1 changed test file, no misses.\n'),
      );
    },
  );

  test(
    'Given a new test file git does not track yet, with a group holding one test and no setup, '
    'when the changes are checked, '
    'then the check reports the group, exiting 1.',
    () async {
      write('test/b_test.dart', '''
void main() {
  group('Given a chat at rest,', () {
    test('when it opens, '
        'then its thread shows.', () {});
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/b_test.dart:2: a group of one test — flatten it into its test, '
              "its description the start of the test's\n",
        ),
      );
    },
  );

  test(
    'Given a test file changed since projects whose wait reads hc\'s mirror for an ended terminal, '
    'when the changes are checked, '
    'then the check reports the ended terminal read where it fades, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when its agent ends, '
      'then its row shows it ended.', () async {
    await until(() => world.agents.gateway.terminals[id]?.live == false);
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: an ended terminal read where it fades — hc\'s '
              'mirror and the fleet drop a terminal once the server removes '
              'it: wait on its chat\'s record with terminalEnded '
              '(test/hc/support/waits.dart)\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since projects whose wait reads the fleet\'s view as not live, or gone, '
    'when the changes are checked, '
    'then the check reports the ended terminal read where it fades, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when its agent ends, '
      'then its row shows it ended.', () async {
    await until(() => !(world.agents.agents[id]?.live ?? true));
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: an ended terminal read where it fades — hc\'s '
              'mirror and the fleet drop a terminal once the server removes '
              'it: wait on its chat\'s record with terminalEnded '
              '(test/hc/support/waits.dart)\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since projects whose wait reads whether hc\'s mirror holds a terminal, '
    'when the changes are checked, '
    'then the check reports hc\'s mirror read in a wait, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when hc runs its agent, '
      'then its row shows it.', () async {
    await until(() => world.agents.gateway.terminals.containsKey(id));
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: hc\'s mirror read in a wait — wait with hcHolds '
              'for what only hc tells, or on the chat\'s record with '
              'terminalEnded or rowRead (test/hc/support/waits.dart)\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since projects whose wait reads that hc\'s mirror no longer holds a terminal, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when hc removes its agent, '
      'then its row shows none.', () async {
    await until(() => !world.agents.gateway.terminals.containsKey(id));
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (0, 'test_style: 1 changed test file, no misses.\n'),
      );
    },
  );

  test(
    'Given a test file changed since projects whose wait reads a row\'s turn\'s end, '
    'when the changes are checked, '
    'then the check reports the row\'s turn\'s end in a wait, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when its turn ends, '
      'then its row shows it.', () async {
    await until(() => world.list.rowOf(chatId)?.lastTurnEndedAt == at);
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: a row\'s turn\'s end in a wait — its record '
              'takes that end after its row: wait with rowRead '
              '(test/hc/support/waits.dart), which waits for both\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since projects whose waits are terminalEnded, hcHolds and rowRead, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when its turn ends, '
      'then its row shows it.', () async {
    await terminalEnded(world.agents, chatId, id);
    await hcHolds(world.agents.gateway, address: id);
    await rowRead(world.list, chatId, (row) => row.lastTurnEndedAt == at);
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (0, 'test_style: 1 changed test file, no misses.\n'),
      );
    },
  );

  test('Given the repository with no change since projects, '
      'when the check is run with no command, '
      'then it prints its usage and nothing else, exiting 2.', () async {
    final result = await style([]);

    expect(
      (
        result.exitCode,
        result.stdout,
        '${result.stderr}'.trimRight().split('\n').last,
      ),
      (2, '', 'Usage: dart run tool/test_style.dart check [--base <rev>]'),
    );
  });
}

/// Runs the check in [repo] with [arguments].
Future<ProcessResult> style(List<String> arguments) => Process.run(
  Platform.resolvedExecutable,
  [check, ...arguments],
  workingDirectory: repo.path,
);

/// Runs git in [repo], with no settings of the machine's.
Future<ProcessResult> git(List<String> arguments) async {
  final result = await Process.run(
    'git',
    arguments,
    workingDirectory: repo.path,
    environment: {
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

void write(String path, String content) {
  File('${repo.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(content);
}
