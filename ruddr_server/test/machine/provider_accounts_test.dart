import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/credential_files.dart';
import 'package:ruddr_server/src/antigravity/antigravity_usage.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../contract/support/player.dart';
import 'support/fake_accounts.dart';

/// Each vendor's account read through its own program (S145): run in an
/// empty folder of the reads' own, one for every read, removed once they
/// close, a read that began before it too; a read that fails says why; a
/// program that never answers is stopped, by SIGKILL when it ignores
/// SIGTERM. The programs are the players of each agent's recorded kit
/// (S179), but for the hang no live run can record.
void main() {
  final claude = Player(Kit.named('claude'));
  final codex = Player(Kit.named('codex'));
  final antigravity = Player(Kit.named('antigravity'));

  /// A scratch file for where a player ran, gone after the test or group.
  Future<String> notes() async {
    final folder = await Directory.systemTemp.createTemp('notes.');
    addTearDown(() => folder.delete(recursive: true));
    return '${folder.path}/ran.json';
  }

  /// Where the player that wrote [notes] ran: its folder, and what that
  /// held.
  Future<({String path, List<String> holds})> ranIn(String notes) async {
    final json = jsonDecode(await File(notes).readAsString()) as Map;
    return (
      path: json['folder'] as String,
      holds: (json['holds'] as List).cast<String>(),
    );
  }

  group('Given Claude\'s recorded account, logged in,', () {
    group('when its account is read and the reads close,', () {
      late ({String path, List<String> holds}) folder;

      setUpAll(() async {
        final ran = await notes();
        final reads = ProviderAccounts(
          reads: {
            AgentKind.claude: claude.program(
              'usage/logged_in.jsonl',
              notes: ran,
            ),
          },
        );
        await reads.read(AgentKind.claude);
        await reads.close();
        folder = await ranIn(ran);
      });

      test(
        'then Claude ran in an empty folder of the reads\' own, under the system\'s temporary folder.',
        () {
          expect(
            [
              folder.path.startsWith(
                '${Directory.systemTemp.path}/ruddr-accounts.',
              ),
              folder.holds,
            ],
            [true, isEmpty],
          );
        },
      );

      test('then that folder is gone.', () {
        expect(Directory(folder.path).existsSync(), isFalse);
      });
    });
  });

  group(
    'Given a read of whether Codex\'s own login is in, begun in a zone of its own, as the server\'s start reads it, its program not answering,',
    () {
      group(
        'when the reads close from another zone, as the server\'s shutdown closes them,',
        () {
          final uncaught = <Object>[];
          late String read;

          setUpAll(() async {
            final under = await Directory.systemTemp.createTemp(
              'accounts-under.',
            );
            addTearDown(() => under.delete(recursive: true));
            final started = '${under.path}/started';
            final reads = ProviderAccounts(
              signedIns: {
                AgentKind.codex: [
                  '/bin/sh',
                  '-c',
                  'touch "\$0"; exec sleep 30',
                  started,
                ],
              },
              under: under,
            );
            late Future<String> reading;
            runZonedGuarded(
              () {
                reading = reads
                    .signedIn(AgentKind.codex)
                    .then(
                      (_) => 'answered',
                      onError: (Object error) => '$error',
                    );
              },
              (error, _) => uncaught.add(error),
            );
            await until(
              () => File(started).existsSync(),
              what: 'Codex\'s read to start',
            );
            await reads.close();
            read = await reading;
          });

          test(
            'then no error goes unhandled in the zone its read began in.',
            () {
              expect(uncaught, isEmpty);
            },
          );

          test('then its read failed, saying the reads closed.', () {
            expect(read, 'the reads closed');
          });
        },
      );
    },
  );

  group(
    'Given Claude\'s and Codex\'s recorded accounts, logged in,',
    () {
      group(
        'when both are read at once, the reads\' first, and the reads close,',
        () {
          late String claudeRanIn;
          late String codexRanIn;

          setUpAll(() async {
            final (claudeRan, codexRan) = (await notes(), await notes());
            final reads = ProviderAccounts(
              reads: {
                AgentKind.claude: claude.program(
                  'usage/logged_in.jsonl',
                  notes: claudeRan,
                ),
                AgentKind.codex: codex.program(
                  'usage/logged_in.jsonl',
                  notes: codexRan,
                ),
              },
            );
            await Future.wait([
              reads.read(AgentKind.claude),
              reads.read(AgentKind.codex),
            ]);
            await reads.close();
            claudeRanIn = (await ranIn(claudeRan)).path;
            codexRanIn = (await ranIn(codexRan)).path;
          });

          test('then Claude and Codex ran in the same folder.', () {
            expect(codexRanIn, claudeRanIn);
          });

          test('then no folder either ran in is left.', () {
            expect(
              [
                Directory(claudeRanIn).existsSync(),
                Directory(codexRanIn).existsSync(),
              ],
              [false, false],
            );
          });
        },
      );
    },
  );

  group('Given Claude\'s recorded account, logged in,', () {
    group(
      'when the reads\' first read starts, and the reads close before its folder is made,',
      () {
        late Directory under;
        Object? failure;

        setUpAll(() async {
          under = await Directory.systemTemp.createTemp('accounts-under.');
          addTearDown(() => under.delete(recursive: true));
          final reads = ProviderAccounts(
            reads: {AgentKind.claude: claude.program('usage/logged_in.jsonl')},
            under: under,
          );
          final reading = reads.read(AgentKind.claude);
          await reads.close();
          try {
            await reading;
          } on AccountException catch (error) {
            failure = error;
          }
        });

        test('then the read fails, saying it stopped.', () {
          expect(
            failure,
            isA<AccountException>().having(
              (error) => error.message,
              'message',
              'Claude\'s read stopped',
            ),
          );
        });

        test('then no folder of the reads\' is left.', () {
          expect(under.listSync(), isEmpty);
        });
      },
    );
  });

  test(
    'Given Claude\'s recorded account, logged out in a home of no login, '
    'when its account is read, '
    'then it reads no windows: Claude says it has none.',
    () async {
      final reads = ProviderAccounts(
        reads: {AgentKind.claude: claude.program('usage/logged_out.jsonl')},
      );
      addTearDown(reads.close);

      expect(await reads.read(AgentKind.claude), isNull);
    },
  );

  test(
    'Given Codex\'s recorded account, logged out in a home of no login, '
    'when its account is read, '
    'then the read fails with Codex\'s refusal.',
    () async {
      final reads = ProviderAccounts(
        reads: {AgentKind.codex: codex.program('usage/logged_out.jsonl')},
      );
      addTearDown(reads.close);

      await expectLater(
        reads.read(AgentKind.codex),
        throwsA(
          isA<AccountException>().having(
            (error) => error.message,
            'message',
            'Codex refused: codex account authentication required to read rate limits',
          ),
        ),
      );
    },
  );

  test(
    'Given Antigravity\'s recorded account, logged in, played only for the flags it was recorded with, '
    'when its account is read with its usage subcommand\'s flags, '
    'then it reads Gemini Models\' week, 25% used, resetting on Nov 20 at 20:00.',
    () async {
      final reads = ProviderAccounts(
        reads: {
          AgentKind.antigravity: [
            ...antigravity.program('usage/logged_in.jsonl'),
            '--argv',
            ...const AntigravityAccount().flags,
          ],
        },
      );
      addTearDown(reads.close);

      final reading = await reads.read(AgentKind.antigravity);

      expect(
        [
          for (final window in reading?.windows ?? const <UsageWindow>[])
            (window.name, window.kind, window.usedPercent, window.resetsAt),
        ],
        [
          (
            'Gemini Models',
            UsageWindowKind.week,
            25.0,
            DateTime.utc(2026, 11, 20, 20),
          ),
        ],
      );
    },
  );

  test(
    'Given Antigravity\'s recorded account, logged out in a home of no login, played only for the flags it was recorded with, '
    'when its account is read with its usage subcommand\'s flags, '
    'then the read fails with the words agy wrote on its error output as it ended.',
    () async {
      final reads = ProviderAccounts(
        reads: {
          AgentKind.antigravity: [
            ...antigravity.program('usage/logged_out.jsonl'),
            '--argv',
            ...const AntigravityAccount().flags,
          ],
        },
      );
      addTearDown(reads.close);

      await expectLater(
        reads.read(AgentKind.antigravity),
        throwsA(
          isA<AccountException>().having(
            (error) => error.message,
            'message',
            'Antigravity ended with 1: Error: Please sign in to view account usage. '
                'Launch the CLI without arguments to sign in.',
          ),
        ),
      );
    },
  );

  group(
    'Given Codex\'s app server that ends before it answers its account\'s read, writing nothing on its error output,',
    () {
      late FakeAccounts accounts;

      setUp(() async {
        accounts = await FakeAccounts.start();
        await accounts.codexFails('exit');
      });

      test(
        'when its account is read, '
        'then the read fails, saying Codex ended with 1 before it answered.',
        () async {
          final reads = ProviderAccounts(
            reads: {AgentKind.codex: accounts.codex},
          );
          addTearDown(reads.close);

          await expectLater(
            reads.read(AgentKind.codex),
            throwsA(
              isA<AccountException>().having(
                (error) => error.message,
                'message',
                'Codex ended with 1 before it answered',
              ),
            ),
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s app server that never answers its account\'s read, and ignores SIGTERM,',
    () {
      late FakeAccounts accounts;

      setUpAll(() async {
        accounts = await FakeAccounts.start();
        await accounts.codexFails('hang');
      });

      group('when its account is read with a minute to answer,', () {
        Object? failure;
        late int pid;

        setUpAll(() async {
          final minute = TimerGate(const Duration(minutes: 1));
          final reads = ProviderAccounts(
            reads: {AgentKind.codex: accounts.codex},
            wait: minute.delay,
          );
          addTearDown(reads.close);
          final read = minute.run(() async {
            try {
              await reads.read(AgentKind.codex);
            } on AccountException catch (error) {
              failure = error;
            }
          });
          // Its minute passes once it was asked, however late this machine
          // starts it (S800).
          await until(
            () =>
                minute.pending &&
                accounts.codexCalls().contains('account/rateLimits/read'),
            what: 'its account\'s read',
          );
          minute.fire();
          await untilDone(read, 'the read\'s end');
          pid = await accounts.codexPid();
        });

        test('then the read fails, saying Codex didn\'t answer in time.', () {
          expect(
            failure,
            isA<AccountException>().having(
              (error) => error.message,
              'message',
              'Codex didn\'t answer within 60 s',
            ),
          );
        });

        test('then its failure says that it took too long (S864).', () {
          expect(
            failure,
            isA<AccountException>().having(
              (error) => error.tookTooLong,
              'tookTooLong',
              isTrue,
            ),
          );
        });

        test('then its app server is stopped.', () {
          expect(Directory('/proc/$pid').existsSync(), isFalse);
        });
      });
    },
  );

  group(
    'Given Second\'s token, and a login profile that exports CLAUDE_CODE_OAUTH_TOKEN as another token,',
    () {
      const token = 'sk-ant-oat01-s371-second-made-up';
      late String home;

      setUpAll(() async {
        final folder = await Directory.systemTemp.createTemp('profile.');
        addTearDown(() => folder.delete(recursive: true));
        home = folder.path;
        await File('$home/.bash_profile').writeAsString(
          "export CLAUDE_CODE_OAUTH_TOKEN='sk-ant-oat01-s371-profile-made-up'\n",
        );
      });

      group(
        'when Claude\'s login status is read under Second\'s token, through bash as a launch runs it, its program logged in under Second\'s token alone,',
        () {
          late LoginStatus? status;
          late List<FileSystemEntity> left;

          setUpAll(() async {
            final files = '$home/token-files';
            final reads = ProviderAccounts(
              tokenLogins: {
                AgentKind.claude: (file) => [
                  'env',
                  'HOME=$home',
                  ...LoginShell.bash.credential('CLAUDE_CODE_OAUTH_TOKEN'),
                  file,
                  '/bin/sh',
                  '-c',
                  r'if [ "$CLAUDE_CODE_OAUTH_TOKEN" = "$0" ]; then '
                      r'echo "{\"loggedIn\": true, \"loginExpiresAt\": null}"; '
                      r'else '
                      r'echo "{\"loggedIn\": false, \"loginExpiresAt\": null}"; '
                      r'exit 1; fi',
                  token,
                ],
              },
              credentials: CredentialFiles(files),
            );
            status = await reads.loginStatus(AgentKind.claude, token: token);
            await reads.close();
            left = Directory(files).listSync();
          });

          test(
            'then it reads Second\'s login in, its token set after the profile ran.',
            () {
              expect(status?.loggedIn, isTrue);
            },
          );

          test('then no token\'s file is left.', () {
            expect(left, isEmpty);
          });
        },
      );
    },
  );
}
