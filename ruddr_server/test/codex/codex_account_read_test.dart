import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/machine/usage_reading.dart';
import 'package:test/test.dart';

import '../machine/support/fake_accounts.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// A Codex login's account, read through its own app server under its
/// home (S572; subscriptions.md, *Codex's subscriptions*): a sign-in is
/// named by the account `account/read` gives, and each login's windows
/// come from `account/rateLimits/read` under its home, `CODEX_HOME`, its
/// databases Main's, with the plan its account names, on a stand-in of
/// Codex's app server.
void main() {
  final resetsAt = DateTime.utc(2026, 12, 26, 20, 55);
  final readAt = DateTime.utc(2026, 12, 23, 8, 50);

  /// Accounts reading Codex through [accounts]' stand-in, Main's home
  /// [main] beside each login's (mechanics only).
  ProviderAccounts readsOf(FakeAccounts accounts, String main) {
    final reads = ProviderAccounts(
      reads: {AgentKind.codex: accounts.codex},
      homes: {AgentKind.codex: main},
      now: () => readAt,
    );
    addTearDown(reads.close);
    return reads;
  }

  group(
    'Given Codex\'s app server signed in as the ChatGPT account second@example.org on its Plus plan, its week 60% used, and a login\'s home beside Main\'s,',
    () {
      late FakeAccounts accounts;
      late String main;
      late String home;

      setUp(() async {
        final folder = (await scratchFolder()).path;
        main = '$folder/main';
        home = '$folder/logins/codex/0123456789abcdef';
        await Directory(main).create();
        await Directory(home).create(recursive: true);
        accounts = await FakeAccounts.start();
        await accounts.codexHolds(
          rateLimits: {
            'primary': codexWindow(
              used: 60,
              minutes: 10080,
              resetsAt: resetsAt,
            ),
            'planType': 'plus',
          },
          resetsLeft: 0,
          account: {
            'type': 'chatgpt',
            'email': 'second@example.org',
            'planType': 'plus',
          },
        );
      });

      group('when the login\'s account is read,', () {
        late LoginStatus? read;

        setUp(() async {
          read = await readsOf(
            accounts,
            main,
          ).signedInAs(AgentKind.codex, file: '$home/auth.json');
        });

        test('then it reads in, as second@example.org.', () {
          expect((read?.loggedIn, read?.account), (true, 'second@example.org'));
        });

        test(
          'then its app server ran in the login\'s home, its databases Main\'s.',
          () {
            expect(accounts.codexHomes(), [home, main]);
          },
        );
      });

      group('when the login\'s windows are read,', () {
        late UsageReading? read;

        setUp(() async {
          read = await readsOf(
            accounts,
            main,
          ).readLogin(AgentKind.codex, '$home/auth.json');
        });

        test(
          'then its week reads 60% used, on the plan its account names, as OpenAI names it, Plus (A449).',
          () {
            expect(
              [
                for (final window in read?.windows ?? const <UsageWindow>[])
                  (window.kind, window.usedPercent, window.plan),
              ],
              [(UsageWindowKind.week, 60.0, 'Plus')],
            );
          },
        );

        test(
          'then its app server ran in the login\'s home, its databases Main\'s.',
          () {
            expect(accounts.codexHomes(), [home, main]);
          },
        );
      });
    },
  );

  group(
    'Given Codex\'s app server signed in on an API key, which names no account, and a login\'s home beside Main\'s,',
    () {
      late FakeAccounts accounts;
      late String main;
      late String home;

      setUp(() async {
        final folder = (await scratchFolder()).path;
        main = '$folder/main';
        home = '$folder/logins/codex/0123456789abcdef';
        await Directory(main).create();
        await Directory(home).create(recursive: true);
        accounts = await FakeAccounts.start();
        await accounts.codexHolds(
          rateLimits: const {},
          resetsLeft: 0,
          account: {'type': 'apiKey'},
        );
      });

      test(
        'when the login\'s account is read, '
        'then it reads in, as no account.',
        () async {
          final read = await readsOf(
            accounts,
            main,
          ).signedInAs(AgentKind.codex, file: '$home/auth.json');

          expect((read?.loggedIn, read?.account), (true, null));
        },
      );
    },
  );

  group(
    'Given Codex\'s app server reading a login\'s week 30% used on the plan `prolite`, and a login\'s home beside Main\'s,',
    () {
      late FakeAccounts accounts;
      late String main;
      late String home;

      setUp(() async {
        final folder = (await scratchFolder()).path;
        main = '$folder/main';
        home = '$folder/logins/codex/0123456789abcdef';
        await Directory(main).create();
        await Directory(home).create(recursive: true);
        accounts = await FakeAccounts.start();
        await accounts.codexHolds(
          rateLimits: {
            'primary': codexWindow(
              used: 30,
              minutes: 10080,
              resetsAt: resetsAt,
            ),
            'planType': 'prolite',
          },
          resetsLeft: 0,
        );
      });

      test(
        'when the login\'s windows are read, '
        'then its week is on Pro 100, as Codex\'s own /status names that plan (A449).',
        () async {
          final read = await readsOf(
            accounts,
            main,
          ).readLogin(AgentKind.codex, '$home/auth.json');

          expect(
            [
              for (final window in read?.windows ?? const <UsageWindow>[])
                (window.kind, window.plan),
            ],
            [(UsageWindowKind.week, 'Pro 100')],
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s app server reading a login\'s week 30% used on the plan `ent99`, which Codex 0.180 names none, and a login\'s home beside Main\'s,',
    () {
      late FakeAccounts accounts;
      late String main;
      late String home;

      setUp(() async {
        final folder = (await scratchFolder()).path;
        main = '$folder/main';
        home = '$folder/logins/codex/0123456789abcdef';
        await Directory(main).create();
        await Directory(home).create(recursive: true);
        accounts = await FakeAccounts.start();
        await accounts.codexHolds(
          rateLimits: {
            'primary': codexWindow(
              used: 30,
              minutes: 10080,
              resetsAt: resetsAt,
            ),
            'planType': 'ent99',
          },
          resetsLeft: 0,
        );
      });

      test(
        'when the login\'s windows are read, '
        'then its week is on ent99, carried as read (A449).',
        () async {
          final read = await readsOf(
            accounts,
            main,
          ).readLogin(AgentKind.codex, '$home/auth.json');

          expect(
            [
              for (final window in read?.windows ?? const <UsageWindow>[])
                (window.kind, window.plan),
            ],
            [(UsageWindowKind.week, 'ent99')],
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s app server signed in as no account, and a login\'s home beside Main\'s,',
    () {
      late FakeAccounts accounts;
      late String main;
      late String home;

      setUp(() async {
        final folder = (await scratchFolder()).path;
        main = '$folder/main';
        home = '$folder/logins/codex/0123456789abcdef';
        await Directory(main).create();
        await Directory(home).create(recursive: true);
        accounts = await FakeAccounts.start();
        await accounts.codexHolds(rateLimits: const {}, resetsLeft: 0);
      });

      test(
        'when the login\'s account is read, '
        'then it reads out.',
        () async {
          final read = await readsOf(
            accounts,
            main,
          ).signedInAs(AgentKind.codex, file: '$home/auth.json');

          expect((read?.loggedIn, read?.account), (false, null));
        },
      );
    },
  );
}
