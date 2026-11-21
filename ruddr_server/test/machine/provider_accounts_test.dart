import 'dart:io';

import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:test/test.dart';

import 'support/fake_accounts.dart';

/// Each vendor's account read through its own program (S145): run in an
/// empty folder of the reads' own, one for every read, removed once they
/// close, a read that began before it too; a read that fails says why; a
/// program that never answers is stopped, by SIGKILL when it ignores
/// SIGTERM.
void main() {
  group('Given Claude\'s account reading its week 35% used,', () {
    late FakeAccounts accounts;

    setUpAll(() async {
      accounts = await FakeAccounts.start();
      await accounts.claudeHolds({
        'seven_day': claudeWindow(
          used: 35,
          resetsAt: DateTime.utc(2026, 11, 15),
        ),
      });
    });

    group('when its account is read and the reads close,', () {
      late ({String path, List<String> holds}) folder;

      setUpAll(() async {
        final reads = ProviderAccounts(claude: accounts.claude);
        await reads.readClaude();
        await reads.close();
        folder = await accounts.claudeFolder();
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
    'Given Claude\'s account reading its week 35% used, and Codex\'s its week 25% used with 2 resets left,',
    () {
      late FakeAccounts accounts;

      setUpAll(() async {
        accounts = await FakeAccounts.start();
        await accounts.claudeHolds({
          'seven_day': claudeWindow(
            used: 35,
            resetsAt: DateTime.utc(2026, 11, 15),
          ),
        });
        await accounts.codexHolds(
          rateLimits: {
            'primary': codexWindow(
              used: 25,
              minutes: 10080,
              resetsAt: DateTime.utc(2026, 11, 15),
            ),
          },
          resetsLeft: 2,
        );
      });

      group(
        'when both are read at once, the reads\' first, and the reads close,',
        () {
          late String claudeRanIn;
          late String codexRanIn;

          setUpAll(() async {
            final reads = ProviderAccounts(
              claude: accounts.claude,
              codex: accounts.codex,
            );
            await Future.wait([reads.readClaude(), reads.readCodex()]);
            await reads.close();
            claudeRanIn = (await accounts.claudeFolder()).path;
            codexRanIn = await accounts.codexFolder();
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

  group('Given Claude\'s account reading its week 35% used,', () {
    late FakeAccounts accounts;

    setUpAll(() async {
      accounts = await FakeAccounts.start();
      await accounts.claudeHolds({
        'seven_day': claudeWindow(
          used: 35,
          resetsAt: DateTime.utc(2026, 11, 15),
        ),
      });
    });

    group(
      'when the reads\' first read starts, and the reads close before its folder is made,',
      () {
        late Directory under;
        Object? failure;

        setUpAll(() async {
          under = await Directory.systemTemp.createTemp('accounts-under.');
          addTearDown(() => under.delete(recursive: true));
          final reads = ProviderAccounts(claude: accounts.claude, under: under);
          final reading = reads.readClaude();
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

  group('Given Claude refusing to tell its account\'s usage,', () {
    late FakeAccounts accounts;

    setUpAll(() async {
      accounts = await FakeAccounts.start();
      await accounts.claudeFails('refuse');
    });

    test(
      'when its account is read, '
      'then the read fails with Claude\'s refusal.',
      () async {
        final reads = ProviderAccounts(claude: accounts.claude);
        addTearDown(reads.close);

        await expectLater(
          reads.readClaude(),
          throwsA(
            isA<AccountException>().having(
              (error) => error.message,
              'message',
              'Claude refused: usage unavailable',
            ),
          ),
        );
      },
    );
  });

  group(
    'Given Codex\'s app server that never answers its account\'s read, and ignores SIGTERM,',
    () {
      late FakeAccounts accounts;

      setUpAll(() async {
        accounts = await FakeAccounts.start();
        await accounts.codexFails('hang');
      });

      group('when its account is read with 5 seconds to answer,', () {
        Object? failure;
        late int pid;

        setUpAll(() async {
          final reads = ProviderAccounts(
            codex: accounts.codex,
            wait: const Duration(seconds: 5),
          );
          addTearDown(reads.close);
          try {
            await reads.readCodex();
          } on AccountException catch (error) {
            failure = error;
          }
          pid = await accounts.codexPid();
        });

        test('then the read fails, saying Codex didn\'t answer in time.', () {
          expect(
            failure,
            isA<AccountException>().having(
              (error) => error.message,
              'message',
              'Codex didn\'t answer within 5 s',
            ),
          );
        });

        test('then its app server is stopped.', () {
          expect(Directory('/proc/$pid').existsSync(), isFalse);
        });
      });
    },
  );
}
