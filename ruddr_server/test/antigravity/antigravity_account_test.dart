import 'package:ruddr_server/src/antigravity/antigravity_usage.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';

/// Antigravity's usage by model group (S259): its `/usage` command's
/// answer, each group's buckets a window of their own, named by their
/// group, through the window every agent's reads as (UsageWindow), so
/// Providers draws them with no line of the app's. Its login's status is
/// that same read (S384): agy has no command of its own that tells it.
void main() {
  final player = Player(Kit.named('antigravity'));

  group(
    'Given Antigravity\'s /usage answer: "Gemini Models" with its week 25% used, resetting on Dec 7, '
    'and "Claude and GPT models" with its week and its five hours not started, each wholly left,',
    () {
      final answer = {
        'name': 'usage',
        'data': {
          'groups': [
            {
              'name': 'Gemini Models',
              'buckets': [
                {
                  'id': 'gemini-weekly',
                  'window': 'weekly',
                  'remaining_fraction': 0.75,
                  'reset_time': '2026-12-07T07:47:41Z',
                },
              ],
            },
            {
              'name': 'Claude and GPT models',
              'buckets': [
                {
                  'id': '3p-weekly',
                  'window': 'weekly',
                  'remaining_fraction': 1,
                  'reset_time': '1970-01-01T00:00:00Z',
                },
                {
                  'id': '3p-5h',
                  'window': '5h',
                  'remaining_fraction': 1,
                  'reset_time': '1970-01-01T00:00:00Z',
                },
              ],
            },
          ],
        },
      };

      group('when it is read at Nov 30, 10:00,', () {
        late List<UsageWindow> windows;

        setUpAll(() {
          windows = AntigravityAccount.usageOf(
            answer,
            DateTime.utc(2026, 11, 30, 10),
          )!.windows;
        });

        test(
          'then each bucket reads as its group\'s window, a week or five hours, in order.',
          () {
            expect(
              [
                for (final window in windows)
                  (window.name, window.kind, window.minutes),
              ],
              [
                ('Gemini Models', UsageWindowKind.week, 10080),
                ('Claude and GPT models', UsageWindowKind.week, 10080),
                ('Claude and GPT models', UsageWindowKind.fiveHours, 300),
              ],
            );
          },
        );

        test(
          'then each reads its share used, Gemini\'s week resetting on Dec 7, a window not started with no reset.',
          () {
            expect(
              [
                for (final window in windows)
                  (window.usedPercent, window.resetsAt),
              ],
              [
                (25.0, DateTime.utc(2026, 12, 7, 7, 47, 41)),
                (0.0, null),
                (0.0, null),
              ],
            );
          },
        );

        test('then each is Antigravity\'s, read at Nov 30, 10:00.', () {
          expect(
            {for (final window in windows) (window.vendor, window.readAt)},
            {(AgentKind.antigravity, DateTime.utc(2026, 11, 30, 10))},
          );
        });
      });
    },
  );

  test(
    'Given a /usage answer whose only bucket names a window of a day, '
    'when it is read, '
    'then it reads as no windows, so its row says not reported.',
    () {
      expect(
        AntigravityAccount.usageOf({
          'name': 'usage',
          'data': {
            'groups': [
              {
                'name': 'Gemini Models',
                'buckets': [
                  {
                    'window': 'daily',
                    'remaining_fraction': 0.5,
                    'reset_time': '2026-12-01T00:00:00Z',
                  },
                ],
              },
            ],
          },
        }, DateTime.utc(2026, 11, 30)),
        isNull,
      );
    },
  );

  test(
    'Given its usage as its kit recorded it logged in, '
    'when the server reads its login\'s status, '
    'then it\'s in, with no time it runs out.',
    () async {
      final accounts = ProviderAccounts(
        logins: {
          AgentKind.antigravity: player.program('usage/logged_in.jsonl'),
        },
      );
      addTearDown(accounts.close);

      final status = await accounts.loginStatus(AgentKind.antigravity);

      expect((status?.loggedIn, status?.expiresAt), (true, null));
    },
  );

  test(
    'Given its usage as its kit recorded it in a home of no login, '
    'when the server reads its login\'s status, '
    'then it\'s out.',
    () async {
      final accounts = ProviderAccounts(
        logins: {
          AgentKind.antigravity: player.program('usage/logged_out.jsonl'),
        },
      );
      addTearDown(accounts.close);

      final status = await accounts.loginStatus(AgentKind.antigravity);

      expect(status?.loggedIn, isFalse);
    },
  );

  test(
    'Given its usage ending with 1 on "Error: request failed: connection refused", '
    'when the server reads its login\'s status, '
    'then the read fails with those words, telling neither.',
    () async {
      final accounts = ProviderAccounts(
        logins: {
          AgentKind.antigravity: [
            '/bin/sh',
            '-c',
            'echo "Error: request failed: connection refused" >&2; exit 1',
          ],
        },
      );
      addTearDown(accounts.close);
      Object? failed;

      try {
        await accounts.loginStatus(AgentKind.antigravity);
      } on AccountException catch (error) {
        failed = error.message;
      }

      expect(
        failed,
        'Antigravity\'s usage ended with 1: '
        'Error: request failed: connection refused',
      );
    },
  );

  test(
    'Given agy\'s login status ending with 0, '
    'when the server reads whether Antigravity\'s own login is in (S580), '
    'then it\'s in.',
    () async {
      final accounts = ProviderAccounts(
        signedIns: {
          AgentKind.antigravity: ['/bin/sh', '-c', 'exit 0'],
        },
      );
      addTearDown(accounts.close);

      final signedIn = await accounts.signedIn(AgentKind.antigravity);

      expect(signedIn, isTrue);
    },
  );

  test(
    'Given agy\'s login status ending with 1 on "Error: not signed in; run \'agy login\' to sign in", as S580\'s probe saw it, '
    'when the server reads whether Antigravity\'s own login is in, '
    'then it\'s out.',
    () async {
      final accounts = ProviderAccounts(
        signedIns: {
          AgentKind.antigravity: [
            '/bin/sh',
            '-c',
            'echo "Error: not signed in; run \'agy login\' to sign in" >&2; '
                'exit 1',
          ],
        },
      );
      addTearDown(accounts.close);

      final signedIn = await accounts.signedIn(AgentKind.antigravity);

      expect(signedIn, isFalse);
    },
  );

  test(
    'Given agy\'s login status ending with 1 on "Error: request failed: connection refused", '
    'when the server reads whether Antigravity\'s own login is in, '
    'then the read fails with those words, telling neither.',
    () async {
      final accounts = ProviderAccounts(
        signedIns: {
          AgentKind.antigravity: [
            '/bin/sh',
            '-c',
            'echo "Error: request failed: connection refused" >&2; exit 1',
          ],
        },
      );
      addTearDown(accounts.close);
      Object? failed;

      try {
        await accounts.signedIn(AgentKind.antigravity);
      } on AccountException catch (error) {
        failed = error.message;
      }

      expect(
        failed,
        'Antigravity\'s login status ended with 1: '
        'Error: request failed: connection refused',
      );
    },
  );
}
