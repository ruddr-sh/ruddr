import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/model_part.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_usage.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/machine/usage_reading.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../transcripts/support/fixtures.dart';
import 'support/grok_kit.dart';

/// Grok's account, read through its own CLI as its kit's live run
/// recorded it (S318; other-agents.md, *Models from the agent*, *Usage,
/// read alike*): its models from `grok models`, each with the efforts its
/// model cache gives it; its month from `grok usage --json`; and its own
/// default, as its `config.toml` names it.
void main() {
  final kit = Kit.named('grok');

  group('Given Grok\'s recorded grok models, and the model cache it wrote,', () {
    group('when the server reads its models,', () {
      late List<ReadModel>? listed;

      setUpAll(() async {
        final reads = ModelReads(
          programs: {
            AgentKind.grok: Player(kit).programTaking('models.jsonl'),
          },
          homes: {AgentKind.grok: await grokModelsHome()},
        );
        addTearDown(reads.close);
        listed = await reads.read(AgentKind.grok);
      });

      test(
        'then it lists each model your login offers, in its order: Auto, then its default, Grok 4.7, at each of its contexts, its 256k by its name and its 500k by its name and size, each by its id with that context (S499).',
        () {
          expect(
            [for (final model in listed!.take(4)) (model.id, model.name)],
            [
              ('default', 'Auto'),
              ('grok-4.7[context=256k]', 'Grok 4.7'),
              ('grok-4.7[context=500k]', 'Grok 4.7 500k'),
              ('grok-4.6', 'Grok 4.6'),
            ],
          );
        },
      );

      test(
        'then GPT-6 Luna takes its reasoning\'s efforts, none to max, at each of its contexts, and Grok 4.7 its effort\'s, low to xhigh, at each of its (S499).',
        () {
          expect(
            [
              for (final model in listed!)
                if (model.id.startsWith('gpt-6-luna[') ||
                    model.id.startsWith('grok-4.7['))
                  [model.id, ...model.efforts],
            ],
            [
              ['grok-4.7[context=256k]', 'low', 'medium', 'high', 'xhigh'],
              ['grok-4.7[context=500k]', 'low', 'medium', 'high', 'xhigh'],
              [
                'gpt-6-luna[context=272k]',
                'none',
                'low',
                'medium',
                'high',
                'xhigh',
                'max',
              ],
              [
                'gpt-6-luna[context=1m]',
                'none',
                'low',
                'medium',
                'high',
                'xhigh',
                'max',
              ],
            ],
          );
        },
      );

      test(
        'then Composer 2.5, whose settings name no effort, takes none.',
        () {
          expect(
            [
              for (final model in listed!)
                if (model.id == 'composer-2.5') model.efforts,
            ],
            [isEmpty],
          );
        },
      );
    });

    test(
      'when the server reads them again, its home holding no model cache, as a logged-out Grok writes none, '
      'then the list it kept stays, and its log says its model cache is missing.',
      () async {
        final kept = '${(await scratchFolder()).path}/models.json';
        final first = ModelReads(
          programs: {
            AgentKind.grok: Player(kit).programTaking('models.jsonl'),
          },
          homes: {AgentKind.grok: await grokModelsHome()},
          keptAt: kept,
        );
        await first.read(AgentKind.grok);
        await first.close();
        final logged = <String>[];
        final again = ModelReads(
          programs: {
            AgentKind.grok: Player(kit).programTaking('models.jsonl'),
          },
          homes: {AgentKind.grok: (await scratchFolder()).path},
          keptAt: kept,
          log: logged.add,
        );
        addTearDown(again.close);

        final listed = await again.read(AgentKind.grok);

        expect(
          [
            [for (final model in listed!.take(2)) model.id],
            logged,
          ],
          [
            ['default', 'grok-4.7[context=256k]'],
            [startsWith('Grok\'s models: Grok\'s model cache: ')],
          ],
        );
      },
    );
  });

  test(
    'Given a Grok that prints "You are not authenticated." before its list of default alone, as a logged-out one does, '
    'when its models are read, '
    'then the read fails, saying it isn\'t logged in.',
    () async {
      final printed = [
        'You are not authenticated.',
        '',
        'Default model: default',
        '',
        'Available models:',
        '  * default (default)',
      ].join('\n');

      final read = talkWith(
        ['printf', '%s\n', printed],
        'Grok',
        (talk) => programOf(AgentKind.grok)!.models!.read(
          talk,
          home: '/nowhere',
        ),
        folder: (await scratchFolder()).path,
        wait: const Duration(seconds: 10),
      );

      await expectLater(
        read,
        throwsA(
          isA<AccountException>().having(
            (error) => error.message,
            'message',
            'Grok isn\'t logged in: You are not authenticated.',
          ),
        ),
      );
    },
  );

  group(
    'Given Grok\'s recorded usage, its period weekly, 25% used, resetting on Nov 20 at 20:00,',
    () {
      group('when the server reads its account,', () {
        late List<UsageWindow> windows;

        setUpAll(() async {
          final accounts = ProviderAccounts(
            reads: {
              AgentKind.grok: Player(kit).program('usage/logged_in.jsonl'),
            },
          );
          addTearDown(accounts.close);
          windows = (await accounts.read(AgentKind.grok))!.windows;
        });

        test(
          'then it reads one window, Grok\'s week, of no name, 25% used, resetting then.',
          () {
            expect(
              [
                for (final window in windows)
                  (
                    window.vendor,
                    window.name,
                    window.kind,
                    window.usedPercent,
                    window.resetsAt,
                  ),
              ],
              [
                (
                  AgentKind.grok,
                  null,
                  UsageWindowKind.week,
                  25.0,
                  DateTime.utc(2026, 11, 20, 20),
                ),
              ],
            );
          },
        );

        test('then its length is a week, as any account\'s week.', () {
          expect(windows.single.minutes, UsageReading.week);
        });
      });
    },
  );

  test(
    'Given Grok\'s recorded usage, its week 25% used, and Second\'s login file at /srv/ruddr/logins/second/auth.json, '
    'when the server reads Second\'s account, '
    'then Grok reads it with that file in GROK_AUTH_PATH, its week 25% used.',
    () async {
      final named = '${(await scratchFolder()).path}/named';
      final accounts = ProviderAccounts(
        reads: {
          AgentKind.grok: [
            'sh',
            '-c',
            'printf %s "\$GROK_AUTH_PATH" > "\$0"; exec "\$@"',
            named,
            ...Player(kit).program('usage/logged_in.jsonl'),
          ],
        },
      );
      addTearDown(accounts.close);

      final reading = await accounts.readLogin(
        AgentKind.grok,
        '/srv/ruddr/logins/second/auth.json',
      );

      final window = reading!.windows.single;
      expect(
        [
          File(named).readAsStringSync(),
          (window.kind, window.minutes, window.usedPercent),
        ],
        [
          '/srv/ruddr/logins/second/auth.json',
          (UsageWindowKind.week, UsageReading.week, 25.0),
        ],
      );
    },
  );

  test(
    'Given Grok\'s recorded whoami, logged in, and Second\'s login file at /srv/ruddr/logins/second/auth.json, '
    'when the server reads whether Second\'s login works, '
    'then Grok reads it with that file in GROK_AUTH_PATH, and it works.',
    () async {
      final named = '${(await scratchFolder()).path}/named';
      final accounts = ProviderAccounts(
        logins: {
          AgentKind.grok: [
            'sh',
            '-c',
            'printf %s "\$GROK_AUTH_PATH" > "\$0"; exec "\$@"',
            named,
            ...Player(kit).program('login/logged_in.jsonl'),
          ],
        },
      );
      addTearDown(accounts.close);

      final works = await accounts.loggedIn(
        AgentKind.grok,
        file: '/srv/ruddr/logins/second/auth.json',
      );

      expect(
        [File(named).readAsStringSync(), works],
        ['/srv/ruddr/logins/second/auth.json', true],
      );
    },
  );

  test(
    'Given Grok\'s recorded usage, read in a home of no login, '
    'when the server reads its account, '
    'then the read fails with the last words Grok said on its error output.',
    () async {
      final accounts = ProviderAccounts(
        reads: {AgentKind.grok: Player(kit).program('usage/logged_out.jsonl')},
      );
      addTearDown(accounts.close);

      await expectLater(
        accounts.read(AgentKind.grok),
        throwsA(
          isA<AccountException>().having(
            (error) => error.message,
            'message',
            'Grok ended with 1: Alternatively, run `grok login` on a machine '
                'with a browser.',
          ),
        ),
      );
    },
  );

  test(
    'Given Grok\'s recorded usage, printed after a line its login shell printed, '
    'when the server reads its account, '
    'then it reads the same week, 25% used.',
    () async {
      final printed = [
        'Welcome to the probe\'s shell',
        for (final line in kit.lines('usage/logged_in.jsonl'))
          if (jsonDecode(line) case {'out': final String said}) said,
      ];

      final reading = await talkWith(
        ['printf', '%s\n', ...printed],
        'Grok',
        programOf(AgentKind.grok)!.account!.readOf(DateTime.now),
        folder: (await scratchFolder()).path,
        wait: const Duration(seconds: 10),
      );

      final window = reading!.windows.single;
      expect(
        (window.kind, window.minutes, window.usedPercent),
        (UsageWindowKind.week, UsageReading.week, 25.0),
      );
    },
  );

  test(
    'Given Grok\'s recorded whoami, logged in, '
    'when the server asks whether its login works, '
    'then it does.',
    () async {
      final accounts = ProviderAccounts(
        logins: {AgentKind.grok: Player(kit).program('login/logged_in.jsonl')},
      );
      addTearDown(accounts.close);

      expect(await accounts.loggedIn(AgentKind.grok), isTrue);
    },
  );

  test(
    'Given Grok\'s recorded whoami, in a home of no login, '
    'when the server asks whether its login works, '
    'then it doesn\'t.',
    () async {
      final accounts = ProviderAccounts(
        logins: {
          AgentKind.grok: Player(kit).program('login/logged_out.jsonl'),
        },
      );
      addTearDown(accounts.close);

      expect(await accounts.loggedIn(AgentKind.grok), isFalse);
    },
  );

  test(
    'Given a Grok usage answer of its month, resetting on Mar 31, 2027, the month before it ending on Feb 28, '
    'when it is read, '
    'then its length runs from Feb 28: 31 days.',
    () {
      final reading = GrokAccount.usageOf({
        'status': 'ok',
        'period': 'monthly',
        'usedPercent': 10,
        'resetsAt': '2027-03-31T08:00:00Z',
      }, DateTime.utc(2027, 3, 20));

      expect(reading?.windows.single.minutes, 31 * 24 * 60);
    },
  );

  test(
    'Given Grok printing a usage answer of its month, 25% used, resetting on Nov 20 at 20:00, '
    'when the server reads its account, '
    'then it reads one window, Grok\'s, of no name and no kind of its own, 25% used, resetting then, its length the month before it: 31 days.',
    () async {
      final answer = jsonEncode({
        'status': 'ok',
        'period': 'monthly',
        'usedPercent': 25,
        'resetsAt': '2026-11-20T20:00:00.000Z',
      });

      final reading = await talkWith(
        ['printf', '%s\n', answer],
        'Grok',
        programOf(AgentKind.grok)!.account!.readOf(DateTime.now),
        folder: (await scratchFolder()).path,
        wait: const Duration(seconds: 10),
      );

      expect(
        [
          for (final window in reading!.windows)
            (
              window.vendor,
              window.name,
              window.kind,
              window.usedPercent,
              window.resetsAt,
              window.minutes,
            ),
        ],
        [
          (
            AgentKind.grok,
            null,
            UsageWindowKind.unknown,
            25.0,
            DateTime.utc(2026, 11, 20, 20),
            31 * 24 * 60,
          ),
        ],
      );
    },
  );

  test(
    'Given Grok printing a usage answer of a yearly period, '
    'when the server reads its account, '
    'then the read fails, as Grok\'s usage answered in a form Ruddr doesn\'t read.',
    () async {
      final answer = jsonEncode({
        'status': 'ok',
        'period': 'yearly',
        'usedPercent': 25,
        'resetsAt': '2026-11-20T20:00:00.000Z',
      });

      final read = talkWith(
        ['printf', '%s\n', answer],
        'Grok',
        programOf(AgentKind.grok)!.account!.readOf(DateTime.now),
        folder: (await scratchFolder()).path,
        wait: const Duration(seconds: 10),
      );

      await expectLater(
        read,
        throwsA(
          isA<AccountException>().having(
            (error) => error.message,
            'message',
            'Grok\'s usage answered in a form Ruddr doesn\'t read',
          ),
        ),
      );
    },
  );

  test(
    'Given Grok printing a usage answer of a 5h period, as Antigravity names its five hours, '
    'when the server reads its account, '
    'then the read fails, as Grok\'s usage answered in a form Ruddr doesn\'t read.',
    () async {
      final answer = jsonEncode({
        'status': 'ok',
        'period': '5h',
        'usedPercent': 25,
        'resetsAt': '2026-11-20T20:00:00.000Z',
      });

      final read = talkWith(
        ['printf', '%s\n', answer],
        'Grok',
        programOf(AgentKind.grok)!.account!.readOf(DateTime.now),
        folder: (await scratchFolder()).path,
        wait: const Duration(seconds: 10),
      );

      await expectLater(
        read,
        throwsA(
          isA<AccountException>().having(
            (error) => error.message,
            'message',
            'Grok\'s usage answered in a form Ruddr doesn\'t read',
          ),
        ),
      );
    },
  );

  group(
    'Given a Grok home whose config.toml names, in its [models], what a pick wrote: gpt-6-luna[fast=false] at medium,',
    () {
      late String home;

      setUpAll(() async {
        home = (await scratchFolder()).path;
        await File('$home/config.toml').writeAsString(
          '[models]\n'
          'default = "gpt-6-luna[fast=false]"\n'
          'default_reasoning_effort = "medium"\n',
        );
      });

      test(
        'when the server reads Grok\'s own settings, '
        'then its default is gpt-6-luna, its settings left out, at medium.',
        () {
          final settings = programOf(AgentKind.grok)!.settingsIn(home);

          expect(
            (settings.model, settings.effortOf(settings.model)),
            ('gpt-6-luna', 'medium'),
          );
        },
      );
    },
  );

  test(
    'Given a Grok home whose config.toml names no [models], '
    'when the server reads Grok\'s own settings, '
    'then they name no default.',
    () async {
      final home = (await scratchFolder()).path;
      await File(
        '$home/config.toml',
      ).writeAsString('[cli]\nchannel = "stable"\n');

      final settings = programOf(AgentKind.grok)!.settingsIn(home);

      expect(
        (settings.model, settings.effortOf(settings.model)),
        (null, null),
      );
    },
  );

  test(
    'Given Grok printing a usage answer of its week, 40% used, its plan Premium, as 2.0.21 answers it, '
    'when the server reads its account, '
    'then its week carries its plan, Premium (S411).',
    () async {
      final answer = jsonEncode({
        'status': 'ok',
        'plan': 'Premium',
        'period': 'weekly',
        'usedPercent': 40,
        'resetsAt': '2026-12-22T18:00:00Z',
        'payAsYouGo': {'mode': 'unlimited', 'usedCents': 0},
        'partialFailure': null,
      });

      final reading = await talkWith(
        ['printf', '%s\n', answer],
        'Grok',
        programOf(AgentKind.grok)!.account!.readOf(DateTime.now),
        folder: (await scratchFolder()).path,
        wait: const Duration(seconds: 10),
      );

      expect(
        [
          for (final window in reading!.windows)
            (window.kind, window.usedPercent, window.plan),
        ],
        [(UsageWindowKind.week, 40.0, 'Premium')],
      );
    },
  );

  test(
    'Given Grok printing a whoami answer, signed in as sam@example.org, as 2.0.21 answers it, '
    'when the server reads its login\'s status, '
    'then it\'s logged in as sam@example.org (S411).',
    () async {
      final answer = jsonEncode({
        'status': 'authenticated',
        'isAuthenticated': true,
        'hasAccessToken': true,
        'hasRefreshToken': true,
        'userInfo': {
          'email': 'sam@example.org',
          'userId': 4242,
          'firstName': 'Sam',
          'lastName': 'Example',
        },
      });

      final status = await talkWith(
        ['printf', '%s\n', answer],
        'Grok',
        programOf(AgentKind.grok)!.account!.loginStatus,
        folder: (await scratchFolder()).path,
        wait: const Duration(seconds: 10),
      );

      expect((status.loggedIn, status.account), (true, 'sam@example.org'));
    },
  );

  test(
    'Given Grok\'s logout noting the file in GROK_AUTH_PATH and ending with 0, '
    'when the server signs out Second\'s login file at /srv/ruddr/logins/second/auth.json, '
    'then Grok ran with that file in GROK_AUTH_PATH (S411).',
    () async {
      final named = '${(await scratchFolder()).path}/named';
      final accounts = ProviderAccounts(
        logouts: {
          AgentKind.grok: [
            'sh',
            '-c',
            'printf %s "\$GROK_AUTH_PATH" > "\$0"',
            named,
          ],
        },
      );
      addTearDown(accounts.close);

      await accounts.signOut(
        AgentKind.grok,
        '/srv/ruddr/logins/second/auth.json',
      );

      expect(
        File(named).readAsStringSync(),
        '/srv/ruddr/logins/second/auth.json',
      );
    },
  );

  test(
    'Given Grok\'s logout ending with 1, saying "Error: offline", '
    'when the server signs out Second\'s login file, '
    'then the sign-out fails with Grok\'s words (S411).',
    () async {
      final accounts = ProviderAccounts(
        logouts: {
          AgentKind.grok: ['sh', '-c', 'echo "Error: offline" >&2; exit 1'],
        },
      );
      addTearDown(accounts.close);

      await expectLater(
        accounts.signOut(AgentKind.grok, '/srv/ruddr/logins/second/auth.json'),
        throwsA(
          isA<AccountException>().having(
            (error) => error.message,
            'message',
            'Error: offline',
          ),
        ),
      );
    },
  );
}
