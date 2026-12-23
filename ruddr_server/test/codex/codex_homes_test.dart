import 'dart:io';

import 'package:ruddr_server/src/codex/codex_program.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/codex_homes.dart';

/// A Codex subscription's own home (S572; subscriptions.md, *Codex's
/// subscriptions*; L491, 1.1 and 1.2): readied as each process about to
/// start on it is, it holds its own login, and links every other entry of
/// Main's home, made again each time, so an entry a newer Codex added is
/// there too; never Main's login, its locks, its databases or its app
/// server's folders. Its launch gives its hooks the state Main's have,
/// re-keyed to its own path, and Main's home stays as it was.
void main() {
  const codex = CodexProgram();

  group(
    'Given Main\'s home holding config.toml, hooks.json, sessions, skills, its login with its two locks, state_5.sqlite with its -wal and -shm, and the app server\'s two folders, and a second login\'s home holding its own login,',
    () {
      late String main;
      late String second;
      late Map<String, String> mainBefore;

      setUpAll(() async {
        final folder = (await scratchFolder()).path;
        main = '$folder/main';
        second = '$folder/second';
        await mainHome(main, [
          'config.toml',
          'hooks.json',
          'sessions/',
          'skills/',
          'auth.json',
          'auth.lock',
          'auth.json.lock',
          'state_5.sqlite',
          'state_5.sqlite-wal',
          'state_5.sqlite-shm',
          'app-server-control/',
          'app-server-daemon/',
        ]);
        await Directory(second).create();
        await File('$second/auth.json').writeAsString('second, made up');
        mainBefore = await snapshotOf(main);
      });

      group('when the second login is readied for a process,', () {
        setUpAll(() async {
          await codex.readyLogin('$second/auth.json', home: main);
        });

        test(
          'then each of Main\'s other entries is in it, a link to Main\'s own.',
          () {
            expect(linksIn(second), {
              'config.toml': '$main/config.toml',
              'hooks.json': '$main/hooks.json',
              'sessions': '$main/sessions',
              'skills': '$main/skills',
            });
          },
        );

        test(
          'then of all it holds, its own login alone is no link, as it was.',
          () {
            expect(
              [
                for (final entry in Directory(
                  second,
                ).listSync(followLinks: false))
                  if (entry is! Link)
                    (entry.path, File(entry.path).readAsStringSync()),
              ],
              [('$second/auth.json', 'second, made up')],
            );
          },
        );

        test('then Main\'s home is as it was.', () async {
          expect(await snapshotOf(main), mainBefore);
        });
      });
    },
  );

  group(
    'Given a second login\'s home readied once on Main\'s home holding config.toml and skills, and memories added to Main\'s since,',
    () {
      late String main;
      late String second;

      setUpAll(() async {
        final folder = (await scratchFolder()).path;
        main = '$folder/main';
        second = '$folder/second';
        await mainHome(main, ['config.toml', 'skills/']);
        await Directory(second).create();
        await codex.readyLogin('$second/auth.json', home: main);
        await Directory('$main/memories').create();
      });

      test(
        'when it\'s readied again, '
        'then memories is in it too, a link to Main\'s.',
        () async {
          await codex.readyLogin('$second/auth.json', home: main);

          expect(linksIn(second), {
            'config.toml': '$main/config.toml',
            'memories': '$main/memories',
            'sessions': '$main/sessions',
            'skills': '$main/skills',
          });
        },
      );
    },
  );

  group(
    'Given a second login\'s home readied once on Main\'s home holding config.toml and skills, and skills removed from Main\'s since,',
    () {
      late String main;
      late String second;

      setUpAll(() async {
        final folder = (await scratchFolder()).path;
        main = '$folder/main';
        second = '$folder/second';
        await mainHome(main, ['config.toml', 'skills/']);
        await Directory(second).create();
        await codex.readyLogin('$second/auth.json', home: main);
        await Directory('$main/skills').delete(recursive: true);
      });

      test(
        'when it\'s readied again, '
        'then its link to skills is gone, config.toml\'s and sessions\' left.',
        () async {
          await codex.readyLogin('$second/auth.json', home: main);

          expect(linksIn(second), {
            'config.toml': '$main/config.toml',
            'sessions': '$main/sessions',
          });
        },
      );
    },
  );

  group(
    'Given Main\'s config.toml trusting Ruddr\'s SessionStart hook in its hooks.json, keeping another of its hooks there trusted and off, and trusting a project\'s hook, and a second login\'s home,',
    () {
      late String main;
      late String second;
      late String here;
      late String flagValue;
      late String configBefore;

      setUpAll(() async {
        final folder = (await scratchFolder()).path;
        main = '$folder/main';
        second = '$folder/second';
        await Directory(main).create();
        await Directory(second).create();
        // The second home as Codex names it, its links resolved.
        here = Directory(second).resolveSymbolicLinksSync();
        configBefore = [
          '[hooks.state."$main/hooks.json:session_start:0:0"]',
          'trusted_hash = "sha256:ruddr-session-start-made-up"',
          '',
          '[hooks.state."$main/hooks.json:stop:1:0"]',
          'trusted_hash = "sha256:a-stop-hook-made-up"',
          'enabled = false',
          '',
          '[hooks.state."/srv/atlas/.codex/hooks.json:pre_tool_use:0:0"]',
          'trusted_hash = "sha256:atlas-made-up"',
          '',
        ].join('\n');
        await File('$main/config.toml').writeAsString(configBefore);
      });

      group('when the second login is readied for a launch,', () {
        late Map<String, dynamic> states;

        setUpAll(() async {
          final flags = await codex.readyLogin(
            '$second/auth.json',
            home: main,
          );
          flagValue = flags.last;
          states = statesOf(flags);
        });

        test(
          'then its launch gives the second home\'s SessionStart hook the trust Main\'s has.',
          () {
            expect(states['$here/hooks.json:session_start:0:0'], {
              'trusted_hash': 'sha256:ruddr-session-start-made-up',
            });
          },
        );

        test(
          'then the hook turned off in Main stays off there, trusted as in Main.',
          () {
            expect(states['$here/hooks.json:stop:1:0'], {
              'trusted_hash': 'sha256:a-stop-hook-made-up',
              'enabled': false,
            });
          },
        );

        test(
          'then the project\'s hook, keyed the same in every home, is left to config.toml.',
          () {
            expect(states.keys, [
              '$here/hooks.json:session_start:0:0',
              '$here/hooks.json:stop:1:0',
            ]);
          },
        );

        test(
          'then its flag is one `-c` Codex reads beside config.toml, which stays as it was.',
          () {
            expect(
              [
                flagValue.startsWith('hooks.state='),
                File('$main/config.toml').readAsStringSync(),
              ],
              [true, configBefore],
            );
          },
        );
      });
    },
  );

  test(
    'Given Main\'s config.toml with no hooks\' state, and a second login\'s home, '
    'when the second login is readied for a launch, '
    'then its launch takes no flag of it.',
    () async {
      final folder = (await scratchFolder()).path;
      await Directory('$folder/main').create();
      await Directory('$folder/second').create();
      await File('$folder/main/config.toml').writeAsString('model = "o"\n');

      final flags = await codex.readyLogin(
        '$folder/second/auth.json',
        home: '$folder/main',
      );

      expect(flags, isEmpty);
    },
  );

  test(
    'Given Main\'s config.toml of no TOML, and a second login\'s home, '
    'when the second login is readied for a launch, '
    'then its launch takes no flag of it, and the log says why.',
    () async {
      final folder = (await scratchFolder()).path;
      await Directory('$folder/main').create();
      await Directory('$folder/second').create();
      await File('$folder/main/config.toml').writeAsString('[hooks\n');
      final log = <String>[];

      final flags = await codex.readyLogin(
        '$folder/second/auth.json',
        home: '$folder/main',
        log: log.add,
      );

      expect(
        [flags, log.single.startsWith('Codex\'s hooks\' state couldn\'t')],
        [isEmpty, true],
      );
    },
  );

  group(
    'Given Main\'s home holding config.toml, which names its model, hooks.json, sessions, skills and memories,',
    () {
      late String main;
      late String folder;

      setUpAll(() async {
        folder = (await scratchFolder()).path;
        main = '$folder/main';
        await mainHome(main, [
          'config.toml',
          'hooks.json',
          'sessions/',
          'skills/',
          'memories/',
        ]);
        await File('$main/config.toml').writeAsString('model = "made-up"\n');
      });

      group(
        'when a fresh second login\'s home is readied twice at once, as two chats moving to it at a limit, twenty times over,',
        () {
          late List<Map<String, String>> linked;
          late List<String> logged;

          setUpAll(() async {
            linked = [];
            logged = [];
            for (var round = 0; round < 20; round++) {
              final home = '$folder/second-$round';
              await Directory(home).create();
              await Future.wait([
                for (var ready = 0; ready < 2; ready++)
                  codex.readyLogin(
                    '$home/auth.json',
                    home: main,
                    log: logged.add,
                  ),
              ]);
              linked.add(linksIn(home));
            }
          });

          test(
            'then each time each of Main\'s entries is in it, a link to Main\'s own (S572\'s round 1).',
            () {
              expect(linked, [
                for (var round = 0; round < 20; round++)
                  {
                    'config.toml': '$main/config.toml',
                    'hooks.json': '$main/hooks.json',
                    'sessions': '$main/sessions',
                    'skills': '$main/skills',
                    'memories': '$main/memories',
                  },
              ]);
            },
          );

          test('then neither ready logged a link it couldn\'t make.', () {
            expect(logged, isEmpty);
          });
        },
      );
    },
  );

  test(
    'Given Main\'s home holding config.toml alone, as a Codex signed in and never run, and a second login\'s home holding its own login, '
    'when the second login is readied for a process, '
    'then its sessions are Main\'s, a link to a folder made in Main\'s home, as a session started on it is Main\'s (S572\'s round 2).',
    () async {
      final folder = (await scratchFolder()).path;
      final main = '$folder/main';
      final second = '$folder/second';
      await mainHome(main, ['config.toml']);
      await Directory(second).create();
      await File('$second/auth.json').writeAsString('second, made up');

      await codex.readyLogin('$second/auth.json', home: main);

      expect(
        [linksIn(second), await FileSystemEntity.isDirectory('$main/sessions')],
        [
          {
            'config.toml': '$main/config.toml',
            'sessions': '$main/sessions',
          },
          true,
        ],
      );
    },
  );

  test(
    'Given Main\'s home holding sessions, and a second login\'s home gone, as a restore that left Codex\'s login folders out brings its subscription back with none, '
    'when the second login is readied for a process, '
    'then nothing is thrown, and the log says its home is gone (S572\'s round 2).',
    () async {
      final folder = (await scratchFolder()).path;
      final main = '$folder/main';
      final second = '$folder/second';
      await mainHome(main, ['sessions/']);
      final log = <String>[];

      Object? thrown;
      try {
        await codex.readyLogin('$second/auth.json', home: main, log: log.add);
      } on Object catch (error) {
        thrown = error;
      }

      expect(
        [thrown, log],
        [
          null,
          ['$second is gone: none of Main\'s home is linked in it'],
        ],
      );
    },
  );

  group(
    'Given Main\'s home holding sessions, and a second login\'s home among Codex\'s login folders holding a sessions folder of its own,',
    () {
      late String main;
      late String logins;
      late String second;

      setUpAll(() async {
        final folder = (await scratchFolder()).path;
        main = '$folder/main';
        logins = '$folder/logins';
        second = '$logins/codex/0123456789abcdef';
        await mainHome(main, ['sessions/']);
        await Directory('$second/sessions').create(recursive: true);
      });

      test(
        'when a rollout Codex names under that home\'s sessions is kept, '
        'then it\'s kept at that home\'s own path, which holds it (S572\'s round 2).',
        () {
          final rollout = '$second/sessions/2026/12/23/rollout-made-up.jsonl';

          expect(
            codex.keptTranscriptOf(rollout, logins: logins, home: main),
            rollout,
          );
        },
      );
    },
  );
}
