import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/claude/claude_sessions.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/folder_moves.dart';
import 'package:test/test.dart';

import '../transcripts/support/packed.dart';
import 'support/outside_homes.dart';

/// The sessions that ran outside the app (SPEC §8.5), read from scratch
/// homes the tests write.
void main() {
  const a = '0b0e5d9c-1111-4a1a-8a1a-000000000001';
  const b = '0b0e5d9c-2222-4a1a-8a1a-000000000002';
  const c = '0b0e5d9c-3333-4a1a-8a1a-000000000003';

  OutsideSessions sessionsOf(OutsideHomes homes) => OutsideSessions(
    homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
  );

  group(
    'Given a server that found Claude\'s home alone, no other agent\'s, and Claude\'s session in a folder,',
    () {
      late OutsideHomes homes;
      late String folder;

      setUpAll(() async {
        homes = await OutsideHomes.create();
        folder = await homes.folder('claude-alone');
        await homes.claudeSession(a, cwd: folder);
      });

      test(
        'when its sessions are read from the homes it found and the folder is listed for Claude, '
        'then Claude\'s session comes in.',
        () async {
          final outside = OutsideSessions.ofHomes({
            AgentKind.claude: homes.claude,
          });
          final sessions = await outside!.list(
            AgentKind.claude,
            folder,
            held: (_) => const {},
          );

          expect(sessions.map((session) => session.id), [a]);
        },
      );
    },
  );

  test(
    'Given a server that found no agent\'s home, '
    'when its sessions are read from the homes it found, '
    'then it reads none.',
    () {
      expect(OutsideSessions.ofHomes(const {}), isNull);
    },
  );

  test(
    'Given a folder with a Codex session of yours and the one of a subagent it started, '
    'when the folder is listed to bring one in, '
    'then yours alone is offered (S975).',
    () async {
      final homes = await OutsideHomes.create();
      final folder = await homes.folder('with-subagent');
      await homes.codexRollout(a, cwd: folder);
      final subagent = File(await homes.codexRollout(b, cwd: folder));
      final [first, ...rest] = await subagent.readAsLines();
      final meta = jsonDecode(first) as Map<String, Object?>;
      await subagent.writeAsString(
        [
          jsonEncode({
            ...meta,
            'payload': {
              ...meta['payload']! as Map<String, Object?>,
              'parent_thread_id': a,
              'thread_source': 'subagent',
            },
          }),
          ...rest,
        ].map((line) => '$line\n').join(),
      );

      final sessions = await sessionsOf(
        homes,
      ).list(AgentKind.codex, folder, held: (_) => const {});

      expect([for (final session in sessions) session.id], [a]);
    },
  );

  group('Given a valid Codex rollout beside one with a non-text cwd,', () {
    late OutsideHomes homes;
    late String folder;

    setUpAll(() async {
      homes = await OutsideHomes.create();
      folder = await homes.folder('malformed-cwd');
      await homes.codexRollout(
        a,
        cwd: folder,
        firstMessage: 'Keep this session',
      );
      final malformed = File(await homes.codexRollout(b, cwd: folder));
      await malformed.writeAsString(
        '${jsonEncode({
          'type': 'session_meta',
          'payload': {'id': b, 'cwd': 42},
        })}\n',
      );
    });

    group('when the folder is listed,', () {
      Object? error;
      List<AgentSession> sessions = [];

      setUpAll(() async {
        try {
          sessions = await sessionsOf(homes).list(
            AgentKind.codex,
            folder,
            held: (_) => const {},
          );
        } on Object catch (caught) {
          error = caught;
        }
      });

      test('then malformed metadata does not fail the request.', () {
        expect(error, isNull);
      });

      test('then the valid session remains available.', () {
        expect(sessions.map((session) => session.id), [a]);
      });
    });
  });

  test(
    'Given a folder with an underscore, a dot and a space, '
    'when Claude\'s directory for it is named, '
    'then every character but an ASCII letter or digit is a dash.',
    () {
      expect(
        ClaudeSessions.projectOf('/home/me/my_app.v2/a b'),
        '-home-me-my-app-v2-a-b',
      );
    },
  );

  test(
    'Given a folder with an accented letter and an emoji, '
    'when Claude\'s directory for it is named, '
    'then each of their UTF-16 units is a dash.',
    () {
      expect(
        ClaudeSessions.projectOf('/home/me/café/🙂'),
        '-home-me-caf----',
      );
    },
  );

  test(
    'Given a folder 213 characters long, sixteen deep-folder folders deep, '
    'when Claude\'s directory for it is named, '
    'then it is its first 200 as dashes and letters, a dash and its hash in base 36, as Claude 2.1.328 names it.',
    () {
      expect(
        ClaudeSessions.projectOf(
          '/home/me/projects/deep-folder/deep-folder/deep-folder/'
          'deep-folder/deep-folder/deep-folder/deep-folder/deep-folder/'
          'deep-folder/deep-folder/deep-folder/deep-folder/deep-folder/'
          'deep-folder/deep-folder/deep-folder/app',
        ),
        '-home-me-projects-deep-folder-deep-folder-deep-folder-deep-folder-'
        'deep-folder-deep-folder-deep-folder-deep-folder-deep-folder-'
        'deep-folder-deep-folder-deep-folder-deep-folder-deep-folder-'
        'deep-folder-de-8lv1i6',
      );
    },
  );

  group('Given three Claude sessions of a folder, written at three times,', () {
    late OutsideHomes homes;
    late String folder;

    setUpAll(() async {
      homes = await OutsideHomes.create();
      folder = await homes.folder('app');
      await homes.claudeSession(
        a,
        cwd: folder,
        firstMessage: 'Oldest',
        at: DateTime.utc(2026, 11, 5),
      );
      await homes.claudeSession(
        b,
        cwd: folder,
        firstMessage: 'Newest',
        at: DateTime.utc(2026, 11, 7),
      );
      await homes.claudeSession(
        c,
        cwd: folder,
        firstMessage: 'Middle',
        at: DateTime.utc(2026, 11, 6),
      );
    });

    test(
      'when they are listed, '
      'then they come newest first, each with its first message and last activity.',
      () async {
        final sessions = await sessionsOf(
          homes,
        ).list(AgentKind.claude, folder, held: (_) => const {});

        expect(
          [
            for (final session in sessions)
              (session.id, session.firstMessage, session.lastActivityAt),
          ],
          [
            (b, 'Newest', DateTime.utc(2026, 11, 7)),
            (c, 'Middle', DateTime.utc(2026, 11, 6)),
            (a, 'Oldest', DateTime.utc(2026, 11, 5)),
          ],
        );
      },
    );

    test(
      'when they are listed with one of them held, '
      'then the held one is left out.',
      () async {
        final sessions = await sessionsOf(
          homes,
        ).list(AgentKind.claude, folder, held: (_) => {c});

        expect([for (final session in sessions) session.id], [b, a]);
      },
    );

    test(
      'when they are listed with no record of a running session, '
      'then each is not running.',
      () async {
        final sessions = await sessionsOf(
          homes,
        ).list(AgentKind.claude, folder, held: (_) => const {});

        expect(
          sessions.map((session) => session.state).toSet(),
          {SessionState.notRunning},
        );
      },
    );
  });

  group('Given 21 Claude sessions of a folder,', () {
    late OutsideHomes homes;
    late String folder;

    setUpAll(() async {
      homes = await OutsideHomes.create();
      folder = await homes.folder('many');
      for (var i = 0; i < 21; i++) {
        await homes.claudeSession(
          '0b0e5d9c-4444-4a1a-8a1a-${'$i'.padLeft(12, '0')}',
          cwd: folder,
          at: DateTime.utc(2026, 11, 7).add(Duration(minutes: i)),
        );
      }
    });

    test(
      'when they are listed, '
      'then the 20 newest come.',
      () async {
        final sessions = await sessionsOf(
          homes,
        ).list(AgentKind.claude, folder, held: (_) => const {});

        expect(
          (sessions.length, sessions.last.id),
          (20, '0b0e5d9c-4444-4a1a-8a1a-000000000001'),
        );
      },
    );
  });

  group('Given Claude sessions whose transcripts need reading with care,', () {
    late OutsideHomes homes;
    late String folder;
    late List<AgentSession> sessions;

    setUpAll(() async {
      homes = await OutsideHomes.create();
      folder = await homes.folder('my-app');
      // Another folder with the same directory name: `my_app` beside it.
      await homes.claudeSession(
        a,
        cwd: '${File(folder).parent.path}/my_app',
        directoryOf: folder,
      );
      await homes.claudeSession(
        b,
        cwd: folder,
        firstMessage: 'Line one\n\n  line two\t${'x' * 300}',
      );
      await homes.claudeSession(c, cwd: folder, firstMessage: null);
      // Not a session id: a file name Claude doesn't make.
      await File(
        '${homes.claude}/projects/${ClaudeSessions.projectOf(folder)}/notes.jsonl',
      ).writeAsString('{}\n');
    });

    group('when they are listed,', () {
      setUpAll(() async {
        sessions = await sessionsOf(
          homes,
        ).list(AgentKind.claude, folder, held: (_) => const {});
      });

      test('then only this folder\'s sessions come.', () {
        expect({for (final session in sessions) session.id}, {b, c});
      });

      test(
        'then a long first message comes on one line of 200 characters.',
        () {
          final message = sessions
              .firstWhere((session) => session.id == b)
              .firstMessage!;

          expect(
            (message.length, message.startsWith('Line one line two x')),
            (200, true),
          );
        },
      );

      test('then a session with no message of yours has none.', () {
        expect(
          sessions.firstWhere((session) => session.id == c).firstMessage,
          isNull,
        );
      });
    });
  });

  group('Given Claude sessions with records of their processes,', () {
    late OutsideHomes homes;
    late String folder;
    late OutsideProcess idle;
    late OutsideProcess busy;
    late OutsideProcess reused;
    const d = '0b0e5d9c-5555-4a1a-8a1a-000000000004';
    const e = '0b0e5d9c-6666-4a1a-8a1a-000000000005';

    setUpAll(() async {
      homes = await OutsideHomes.create();
      folder = await homes.folder('running');
      for (final id in [a, b, c, d, e]) {
        await homes.claudeSession(id, cwd: folder);
      }
      idle = await OutsideProcess.start();
      busy = await OutsideProcess.start();
      reused = await OutsideProcess.start();
      final ended = await OutsideProcess.start();
      final endedPid = ended.pid;
      final endedStart = ended.procStart;
      Process.killPid(endedPid, ProcessSignal.sigkill);
      while (Directory('/proc/$endedPid').existsSync()) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await homes.record(idle.pid, sessionId: a, procStart: idle.procStart);
      await homes.record(
        busy.pid,
        sessionId: b,
        procStart: busy.procStart,
        status: 'busy',
      );
      // A pid the system gave to another process since.
      await homes.record(reused.pid, sessionId: c, procStart: '1');
      await homes.record(endedPid, sessionId: d, procStart: endedStart);
    });

    group('when they are listed,', () {
      late Map<String, SessionState?> states;

      setUpAll(() async {
        states = {
          for (final session in await sessionsOf(
            homes,
          ).list(AgentKind.claude, folder, held: (_) => const {}))
            session.id: session.state,
        };
      });

      test('then the idle one\'s process runs it, idle.', () {
        expect(states[a], SessionState.runningIdle);
      });

      test('then the busy one\'s process runs it, busy.', () {
        expect(states[b], SessionState.runningBusy);
      });

      test('then one whose pid runs another process since is not running.', () {
        expect(states[c], SessionState.notRunning);
      });

      test('then one whose process ended is not running.', () {
        expect(states[d], SessionState.notRunning);
      });

      test('then one with no record is not running.', () {
        expect(states[e], SessionState.notRunning);
      });
    });
  });

  group(
    'Given a Claude session and a record that can\'t be read, of a process that runs,',
    () {
      late OutsideHomes homes;
      late String folder;

      setUpAll(() async {
        homes = await OutsideHomes.create();
        folder = await homes.folder('broken');
        await homes.claudeSession(a, cwd: folder);
        final writing = await OutsideProcess.start();
        await Directory('${homes.claude}/sessions').create();
        await File(
          '${homes.claude}/sessions/${writing.pid}.json',
        ).writeAsString('{"pid": ${writing.pid}, "sessionId": "');
      });

      test(
        'when it is listed, '
        'then its state is unknown.',
        () async {
          final sessions = await sessionsOf(
            homes,
          ).list(AgentKind.claude, folder, held: (_) => const {});

          expect(sessions.single.state, SessionState.unknown);
        },
      );
    },
  );

  group(
    'Given a Claude session and a broken record of a process that ended,',
    () {
      late OutsideHomes homes;
      late String folder;

      setUpAll(() async {
        homes = await OutsideHomes.create();
        folder = await homes.folder('stale');
        await homes.claudeSession(a, cwd: folder);
        final ended = await OutsideProcess.start();
        final pid = ended.pid;
        Process.killPid(pid, ProcessSignal.sigkill);
        while (Directory('/proc/$pid').existsSync()) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        await Directory('${homes.claude}/sessions').create();
        await File('${homes.claude}/sessions/$pid.json').writeAsString('{');
      });

      test(
        'when it is listed, '
        'then it is not running.',
        () async {
          final sessions = await sessionsOf(
            homes,
          ).list(AgentKind.claude, folder, held: (_) => const {});

          expect(sessions.single.state, SessionState.notRunning);
        },
      );
    },
  );

  group('Given a Claude session and records the server may not read,', () {
    late OutsideHomes homes;
    late String folder;

    setUpAll(() async {
      homes = await OutsideHomes.create();
      folder = await homes.folder('locked');
      await homes.claudeSession(a, cwd: folder);
      final records = await Directory('${homes.claude}/sessions').create();
      await Process.run('chmod', ['000', records.path]);
      addTearDown(() => Process.run('chmod', ['700', records.path]));
    });

    test(
      'when it is listed, '
      'then its state is unknown.',
      () async {
        final sessions = await sessionsOf(
          homes,
        ).list(AgentKind.claude, folder, held: (_) => const {});

        expect(sessions.single.state, SessionState.unknown);
      },
    );
  });

  group('Given a Codex rollout of a folder, packed away,', () {
    late OutsideHomes homes;
    late String folder;

    setUp(() async {
      homes = await OutsideHomes.create();
      folder = await homes.folder('codex-packed');
      await packsAway(
        await homes.codexRollout(a, cwd: folder, firstMessage: 'Older'),
      );
    });

    test(
      'when the folder\'s are listed, '
      'then it comes with its first message.',
      () async {
        final sessions = await sessionsOf(
          homes,
        ).list(AgentKind.codex, folder, held: (_) => const {});

        expect(
          [for (final session in sessions) (session.id, session.firstMessage)],
          [(a, 'Older')],
        );
      },
    );

    test(
      'when it\'s looked for by its thread id, '
      'then its rollout is found by the name it was written by.',
      () async {
        final found = await sessionsOf(homes).find(AgentKind.codex, folder, a);

        expect(found?.path, endsWith('-$a.jsonl'));
      },
    );
  });

  group('Given Codex rollouts of a folder and of another one,', () {
    late OutsideHomes homes;
    late String folder;

    setUpAll(() async {
      homes = await OutsideHomes.create();
      folder = await homes.folder('codex-app');
      await homes.codexRollout(
        a,
        cwd: folder,
        firstMessage: 'Older',
        at: DateTime.utc(2026, 11, 6),
      );
      await homes.codexRollout(
        b,
        cwd: folder,
        firstMessage: 'Newer',
        at: DateTime.utc(2026, 11, 7),
      );
      await homes.codexRollout(c, cwd: await homes.folder('elsewhere'));
    });

    test(
      'when the folder\'s are listed, '
      'then they come newest first, each with its first message and no state.',
      () async {
        final sessions = await sessionsOf(
          homes,
        ).list(AgentKind.codex, folder, held: (_) => const {});

        expect(
          [
            for (final session in sessions)
              (session.id, session.firstMessage, session.state),
          ],
          [(b, 'Newer', null), (a, 'Older', null)],
        );
      },
    );

    test(
      'when one of the folder\'s is looked for by its thread id, '
      'then its rollout is found.',
      () async {
        final found = await sessionsOf(homes).find(AgentKind.codex, folder, a);

        expect(found?.path, endsWith('-$a.jsonl'));
      },
    );

    test(
      'when the other folder\'s is looked for in this folder, '
      'then none is found.',
      () async {
        final found = await sessionsOf(homes).find(AgentKind.codex, folder, c);

        expect(found, isNull);
      },
    );
  });

  group('Given a Claude session of a folder,', () {
    late OutsideHomes homes;
    late String folder;

    setUpAll(() async {
      homes = await OutsideHomes.create();
      folder = await homes.folder('find');
      await homes.claudeSession(a, cwd: folder, firstMessage: 'Find me');
    });

    test(
      'when it is looked for in its folder, '
      'then it is found with its transcript and first message.',
      () async {
        final found = await sessionsOf(
          homes,
        ).find(AgentKind.claude, folder, a);

        expect(
          (found?.path, found?.firstMessage),
          (
            '${homes.claude}/projects/${ClaudeSessions.projectOf(folder)}/$a.jsonl',
            'Find me',
          ),
        );
      },
    );

    test(
      'when it is looked for in its folder written with a trailing slash, '
      'then it is found.',
      () async {
        final found = await sessionsOf(
          homes,
        ).find(AgentKind.claude, '$folder/', a);

        expect(found?.id, a);
      },
    );

    test(
      'when it is looked for in another folder, '
      'then none is found.',
      () async {
        final found = await sessionsOf(
          homes,
        ).find(AgentKind.claude, await homes.folder('other'), a);

        expect(found, isNull);
      },
    );

    test(
      'when a path is given as its id, '
      'then none is found.',
      () async {
        final found = await sessionsOf(
          homes,
        ).find(AgentKind.claude, folder, '../find/$a');

        expect(found, isNull);
      },
    );
  });

  group(
    'Given Codex\'s rollout of thread $a and Grok\'s session $b, titled "Count the files", each recorded in the folder sled, '
    'and sled renamed to ledger since, its old path a link to it, as a project\'s rename leaves it (S388),',
    () {
      late OutsideSessions sessions;
      late String ledger;

      setUpAll(() async {
        final homes = await OutsideHomes.create();
        final sled = await homes.folder('sled');
        ledger = '${Directory(sled).parent.path}/ledger';
        await homes.codexRollout(a, cwd: sled);
        await homes.grokSession(b, cwd: sled, title: 'Count the files');
        await moveLinked(sled, ledger, Undos());
        sessions = OutsideSessions(
          homes: {AgentKind.codex: homes.codex, AgentKind.grok: homes.grok},
        );
      });

      test(
        'when Codex\'s thread is looked for in ledger, '
        'then its rollout is found.',
        () async {
          final found = await sessions.find(AgentKind.codex, ledger, a);

          expect(found?.path, endsWith('-$a.jsonl'));
        },
      );

      test(
        'when Grok\'s session is looked for in ledger, '
        'then it is found, by its title.',
        () async {
          final found = await sessions.find(AgentKind.grok, ledger, b);

          expect([found?.id, found?.title], [b, 'Count the files']);
        },
      );
    },
  );
}
