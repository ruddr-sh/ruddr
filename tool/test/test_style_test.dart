import 'dart:io';

import 'package:test/test.dart';

/// The check, compiled once for every run.
late String check;

/// A scratch git repository whose `main` branch holds `a_test.dart`,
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
    await git(['init', '--quiet', '--initial-branch', 'main']);
    write('test/a_test.dart', kept);
    await git(['add', '--all']);
    await git(['commit', '--quiet', '--message', 'Base']);
  });

  test(
    'Given a test file changed since main with a when clause split across two strings, '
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
    'Given a test file changed since main whose description ends a clause in each string and begins the next with when, then, and or but, '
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
    'Given a test file whose group\'s setUp was taken out since main, leaving it one test and no setup, '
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
    'Given a test file changed since main with a group holding one test and its setUp, '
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
    'Given a test file changed since main that waits a second with Future.delayed, '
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

  test('Given a test file changed since main that calls sleep, '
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
    'Given a test file changed since main that yields a turn with Future.delayed of Duration.zero, '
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
    'Given main holding a group of one test in a_test.dart, and a change since to that file\'s other lines alone, '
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
    'Given a test file changed since main whose wait reads hc\'s mirror for an ended terminal, '
    'when the changes are checked, '
    'then the check reports the ended terminal read where it fades, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when its agent ends, '
      'then its row shows it ended.', () async {
    await until(
      () => world.agents.gateway.terminals[id]?.live == false,
      what: 'its terminal ended',
    );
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
    'Given a test file changed since main whose wait reads the fleet\'s view as not live, or gone, '
    'when the changes are checked, '
    'then the check reports the ended terminal read where it fades, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when its agent ends, '
      'then its row shows it ended.', () async {
    await until(
      () => !(world.agents.agents[id]?.live ?? true),
      what: 'its agent ended',
    );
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
    'Given a test file changed since main whose wait reads whether hc\'s mirror holds a terminal, '
    'when the changes are checked, '
    'then the check reports hc\'s mirror read in a wait, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when hc runs its agent, '
      'then its row shows it.', () async {
    await until(
      () => world.agents.gateway.terminals.containsKey(id),
      what: 'hc to hold its terminal',
    );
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
    'Given a test file changed since main whose wait reads that hc\'s mirror no longer holds a terminal, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when hc removes its agent, '
      'then its row shows none.', () async {
    await until(
      () => !world.agents.gateway.terminals.containsKey(id),
      what: 'hc to drop its terminal',
    );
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
    'Given a test file changed since main whose wait reads a row\'s turn\'s end, '
    'when the changes are checked, '
    'then the check reports the row\'s turn\'s end in a wait, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when its turn ends, '
      'then its row shows it.', () async {
    await until(
      () => world.list.rowOf(chatId)?.lastTurnEndedAt == at,
      what: 'its row to end its turn',
    );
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
    'Given a test file changed since main whose waits are terminalEnded, hcHolds and rowRead, '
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

  test(
    'Given a test file changed since main that awaits a stream\'s first event with no bound, '
    'when the changes are checked, '
    'then the check reports the wait with no bound, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    final event = await world.events.first;
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: a wait with no bound — bound it with '
              '.timeout(), or wait through untilDone '
              '(test/hc/support/waits.dart), which names what it waited on\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since main that awaits a stream\'s first event with a timeout, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    final event = await world.events.first.timeout(hangAfter);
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
    'Given a test file changed since main that awaits a stream\'s first event through then, with no bound, '
    'when the changes are checked, '
    'then the check reports the wait with no bound, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    final id = await world.events.first.then((event) => event.id);
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: a wait with no bound — bound it with '
              '.timeout(), or wait through untilDone '
              '(test/hc/support/waits.dart), which names what it waited on\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since main that awaits a completer\'s future with no bound, '
    'when the changes are checked, '
    'then the check reports the wait with no bound, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    await opened.future;
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: a wait with no bound — bound it with '
              '.timeout(), or wait through untilDone '
              '(test/hc/support/waits.dart), which names what it waited on\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since main whose setUp awaits a completer\'s future with no bound, '
    'when the changes are checked, '
    'then the check reports the wait with no bound at the setUp\'s await, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  group('Given a chat at rest,', () {
    setUp(() async {
      opening = world.open();
      await opened.future;
    });

    test('when its agent ends, '
        'then its row shows it ended.', () {});
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: a wait with no bound — bound it with '
              '.timeout(), or wait through untilDone '
              '(test/hc/support/waits.dart), which names what it waited on\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since main whose setUpAll reads a field of a stream\'s first event with no bound, '
    'when the changes are checked, '
    'then the check reports the wait with no bound at the setUpAll\'s await, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  group('Given a chat at rest,', () {
    setUpAll(() async {
      rows = (await world.list.watch().first).rows!;
    });

    test('when its agent ends, '
        'then its row shows it ended.', () {});
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:4: a wait with no bound — bound it with '
              '.timeout(), or wait through untilDone '
              '(test/hc/support/waits.dart), which names what it waited on\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since main whose setUpAll waits for a stream\'s first event, and its setUp for a completer\'s future, each through untilDone, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  group('Given a chat at rest,', () {
    setUpAll(() async {
      final first = await untilDone(world.list.watch().first, 'the list');
      rows = first.rows!;
    });

    setUp(() async {
      opening = world.open();
      await untilDone(opened.future, 'its thread open');
    });

    test('when its agent ends, '
        'then its row shows it ended.', () {});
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
    'Given a test file changed since main that loops over a stream with await for and no bound, '
    'when the changes are checked, '
    'then the check reports the wait with no bound at its await, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when its agent ends, '
      'then its row shows it ended.', () async {
    await for (final event in world.events) {
      if (event.ended) break;
    }
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: a wait with no bound — bound it with '
              '.timeout(), or wait through untilDone '
              '(test/hc/support/waits.dart), which names what it waited on\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since main that waits for a stream\'s first event through untilDone, naming what it waits on, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    await untilDone(world.events.first, 'its first event');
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

  test('Given a test file changed since main that awaits Future.any, '
      'when the changes are checked, '
      'then the check reports nothing, exiting 0.', () async {
    write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    await Future.any([opening, closing]);
  });
}
''');

    final result = await style(['check']);

    expect(
      (result.exitCode, result.stdout),
      (0, 'test_style: 1 changed test file, no misses.\n'),
    );
  });

  test(
    'Given a test file changed since main that keeps a stream\'s wait for its switch before the action and awaits it after, with no bound, '
    'when the changes are checked, '
    'then the check reports the wait with no bound, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    final switched = world.events.firstWhere((event) => event.switched);
    await world.open();
    await switched;
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:7: a wait with no bound — bound it with '
              '.timeout(), or wait through untilDone '
              '(test/hc/support/waits.dart), which names what it waited on\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since main that keeps a stream\'s wait for its switch before the action and awaits it after with a timeout, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    final switched = world.events.firstWhere((event) => event.switched);
    await world.open();
    await switched.timeout(hangAfter);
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
    'Given a test file changed since main that awaits an expectLater of a stream\'s events in order with no bound, '
    'when the changes are checked, '
    'then the check reports the wait with no bound, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    await expectLater(world.events, emitsInOrder([opened, shown]));
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: a wait with no bound — bound it with '
              '.timeout(), or wait through untilDone '
              '(test/hc/support/waits.dart), which names what it waited on\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since main that awaits an expectLater of a future\'s completion, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    await expectLater(world.opened, completion(isTrue));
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
    'Given a test file changed since main that awaits a process\'s exit code with no bound, '
    'when the changes are checked, '
    'then the check reports the wait with no bound, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    final exit = await process.exitCode;
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: a wait with no bound — bound it with '
              '.timeout(), or wait through untilDone '
              '(test/hc/support/waits.dart), which names what it waited on\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since main that awaits Future.any through a prefixed import of dart:async, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
import 'dart:async' as async;

void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    await async.Future.any([opening, closing]);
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
    'Given a test file changed since main that waits for a chat\'s record with the server\'s until, bounded by its timeout, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    await world.agents.until(chatId, (record) => record.paused, timeout: hangAfter);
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
    'Given a test file changed since main whose Given keeps a stream\'s first event with no bound in its setUp and whose when awaits it, '
    'when the changes are checked, '
    'then the check reports the wait with no bound at the when\'s await, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  group('Given a token kept behind it,', () {
    late Future<void> told;

    setUp(() {
      told = world.heard().first;
    });

    test('when the phone pairs, '
        'then its token is kept.', () async {
      await told;
    });
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:11: a wait with no bound — bound it with '
              '.timeout(), or wait through untilDone '
              '(test/hc/support/waits.dart), which names what it waited on\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since main that awaits a first event kept with a timeout, then keeps the next with none and awaits it, '
    'when the changes are checked, '
    'then the check reports the second wait alone, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens twice, '
      'then each opening is heard.', () async {
    var heard = world.events.first.timeout(hangAfter);
    await heard;
    heard = world.events.first;
    await heard;
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:8: a wait with no bound — bound it with '
              '.timeout(), or wait through untilDone '
              '(test/hc/support/waits.dart), which names what it waited on\n',
        ),
      );
    },
  );

  test(
    'Given main holding in a_test.dart an await for over a stream kept with a timeout, and a change since to that stream\'s declaration alone that drops its timeout, '
    'when the changes are checked, '
    'then the check reports the await for as a wait with no bound, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when its agent ends, '
      'then its row shows it ended.', () async {
    final input = world.events.timeout(hangAfter);
    await for (final event in input) {
      if (event.ended) break;
    }
  });
}
''');
      await git(['commit', '--quiet', '--all', '--message', 'Bounded loop']);
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when its agent ends, '
      'then its row shows it ended.', () async {
    final input = world.events;
    await for (final event in input) {
      if (event.ended) break;
    }
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:6: a wait with no bound — bound it with '
              '.timeout(), or wait through untilDone '
              '(test/hc/support/waits.dart), which names what it waited on\n',
        ),
      );
    },
  );

  test(
    'Given main holding in a_test.dart an expectLater of a stream kept with a timeout, and a change since to that stream\'s declaration alone that drops its timeout, '
    'when the changes are checked, '
    'then the check reports the expectLater as a wait with no bound, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    final input = world.events.timeout(hangAfter);
    await expectLater(input, emitsInOrder([opened, shown]));
  });
}
''');
      await git(['commit', '--quiet', '--all', '--message', 'Bounded events']);
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    final input = world.events;
    await expectLater(input, emitsInOrder([opened, shown]));
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:6: a wait with no bound — bound it with '
              '.timeout(), or wait through untilDone '
              '(test/hc/support/waits.dart), which names what it waited on\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since main with an until that names nothing it waits on, '
    'when the changes are checked, '
    'then the check reports the wait that names nothing, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    await until(() => world.thread.isNotEmpty);
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: a wait that names nothing — say what it waits '
              'on with what:, which its timeout names, or, on an API that '
              'takes no what:, bound it with timeout:\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since main with an until whose what: is null, '
    'when the changes are checked, '
    'then the check reports the wait that names nothing, exiting 1.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    await until(() => world.thread.isNotEmpty, what: null);
  });
}
''');

      final result = await style(['check']);

      expect(
        (result.exitCode, result.stdout),
        (
          1,
          'test/a_test.dart:5: a wait that names nothing — say what it waits '
              'on with what:, which its timeout names, or, on an API that '
              'takes no what:, bound it with timeout:\n',
        ),
      );
    },
  );

  test(
    'Given a test file changed since main with an until naming what it waits on with what:, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    await until(() => world.thread.isNotEmpty, what: 'its thread');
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
    'Given main holding in a_test.dart a first event awaited with no bound and an until that names nothing, and a change since to that file\'s other lines alone, '
    'when the changes are checked, '
    'then the check reports nothing, exiting 0.',
    () async {
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    final event = await world.events.first;
    await until(() => world.thread.isNotEmpty);
  });
}

void helper() {}
''');
      await git(['commit', '--quiet', '--all', '--message', 'Old waits']);
      write('test/a_test.dart', '''
void main() {
  test('Given a chat at rest, '
      'when it opens, '
      'then its thread shows.', () async {
    final event = await world.events.first;
    await until(() => world.thread.isNotEmpty);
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

  test('Given the repository with no change since main, '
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
