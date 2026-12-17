import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../chats/support/resume_world.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/subscriptions.dart';
import '../team/support/team_support.dart' show runOf;
import '../transcripts/support/fixtures.dart';
import 'support/grok_lines.dart';

/// A Grok subscription's refused login (S319; agents.md, Login;
/// other-agents.md, Each Grok subscription is a login file): each login is
/// its own, Main's Grok's own `auth.json`, Second's its login file. A chat
/// a login stopped opens that login's check, "Log Grok in on Second" for
/// Second's, naming what you run to log it in there, and it is tried once
/// that login works again, whether its file changes and whoami, under it,
/// says it's in, a turn on it gets through, or you answer its check; never
/// when another login does.
void main() {
  withServerpod(
    'A Grok subscription\'s refused login',
    (builder, _) {
      /// [agent] of [world], a Grok chat's, blocked on its sign-in as hc
      /// reports it, its transcript then stopping on its login as Grok's kit
      /// recorded it (mechanics only).
      Future<void> stopsOnSignIn(
        ResumeWorld world,
        ({String agentId, int chatId, String path}) agent,
      ) async {
        world.chats.terminals.status(
          agent.agentId,
          'blocked',
          kind: 'auth',
          msg: 'Sign in to Grok',
        );
        await world.chats.agents.until(
          agent.chatId,
          (record) => record.liveTerminal?.status == AgentState.blocked,
        );
        await world.writes(
          agent.path,
          Kit.named('grok').lines('transcripts/login.jsonl'),
        );
        await until(
          () =>
              world.interruptionOf(agent.chatId)?.cause ==
              InterruptionCause.login,
          what: 'its login\'s stop',
        );
      }

      /// The `terminal.run`s [world]'s hc was asked for chat [chatId]
      /// (mechanics only).
      int runsOf(ResumeWorld world, int chatId) => [
        for (final (method, params) in world.chats.core.calls)
          if (method == 'terminal.run' &&
              (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
            params,
      ].length;

      /// The login check chat [chatId] opened, the first of its project's.
      Decision? checkOf(ResumeWorld world, int chatId) =>
          world.decisions!.decisionIn(
            world.chats.agents.chat(chatId)!.projectId!,
            'login/c1',
          );

      group(
        'Given Grok\'s Second kept, its login file not there, a Grok agent on Main and one on Second, each of its own project, each blocked on its sign-in as hc says, its recorded transcript stopping on its login, Grok\'s own login file not there either, and whoami saying a login works once its file is there,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) onMain;
          late ({String agentId, int chatId, String path}) onSecond;
          late int secondId;
          late String main;
          late String second;
          late List<String?> asked;
          late Subscriptions subscriptions;

          setUp(() async {
            final folder = (await scratchFolder()).path;
            main = '$folder/auth.json';
            second = '$folder/second/auth.json';
            asked = [];
            subscriptions = await keptSubscriptions(builder);
            secondId = (await subscriptions.addLogin(
              AgentKind.grok,
              'Second',
              second,
            )).id!;
            int? startsOn;
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(DateTime.utc(2026, 12, 17, 6, 8, 42)),
              checks: true,
              subscriptions: subscriptions,
              startsOn: () async => startsOn,
              loginFiles: {AgentKind.grok: main},
              homes: {AgentKind.grok: (await scratchFolder()).path},
              loggedIn: (vendor, {file}) async {
                asked.add(file);
                return File(file ?? main).exists();
              },
            );
            onMain = await world.idleAgent(
              'grok-main-login',
              kind: AgentKind.grok,
            );
            startsOn = secondId;
            onSecond = await world.idleAgent(
              'grok-second-login',
              kind: AgentKind.grok,
            );
            await stopsOnSignIn(world, onMain);
            await stopsOnSignIn(world, onSecond);
          });

          test(
            'when Second\'s chat\'s check is read, '
            'then it is "Log Grok in on Second", naming what you run to log it in there.',
            () async {
              final check = checkOf(world, onSecond.chatId)!;
              final version = (await untilDone(
                world.decisions!.get(check.id!).first,
                'its check',
              )).version!;

              expect(
                [for (final block in version.blocks) block.text],
                [
                  'Log Grok in on Second',
                  'Grok\'s login on Second stopped its agents, and Ruddr can\'t '
                      'log in for you. Run `GROK_AUTH_PATH=\'$second\' grok login` in '
                      'a terminal. Once it works again, each agent it stopped '
                      'goes on where it stopped, and this check settles itself.',
                ],
              );
            },
          );

          group(
            'when Grok\'s own login file is written at 06:14, and the clock comes to 06:14:30,',
            () {
              setUp(() async {
                world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14));
                await File(main).writeAsString('{}');
                world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14, 30));
                await until(
                  () => runsOf(world, onMain.chatId) == 2,
                  what: 'Main\'s chat relaunched',
                );
              });

              test(
                'then Second\'s chat waits on its own check, untried.',
                () {
                  expect(
                    [
                      runsOf(world, onSecond.chatId),
                      world.interruptionOf(onSecond.chatId)?.nextTryAt,
                      checkOf(world, onSecond.chatId)?.state,
                    ],
                    [1, isNull, DecisionState.waiting],
                  );
                },
              );
            },
          );

          group(
            'when you remove Second in Providers while its chat waits, add Grok\'s Second again with a login file of its own, which is then written at 06:14, and the clock comes to 06:14:30,',
            () {
              late String renewed;
              late int againId;

              setUp(() async {
                renewed =
                    '${(await scratchFolder()).path}/second-again/auth.json';
                await subscriptions.remove(secondId);
                againId = (await subscriptions.addLogin(
                  AgentKind.grok,
                  'Second',
                  renewed,
                )).id!;
                world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14));
                await File(renewed).create(recursive: true);
                await File(renewed).writeAsString('{}');
                world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14, 30));
                await until(
                  () => runsOf(world, onSecond.chatId) == 2,
                  what: 'Second\'s chat relaunched',
                );
              });

              test(
                'then Second\'s chat relaunches with the new file in GROK_AUTH_PATH, labelled with the new Second (S391).',
                () {
                  final run = runOf(world.chats.core, onSecond.chatId);

                  expect(
                    [
                      (run['env']! as Map)['GROK_AUTH_PATH'],
                      (run['labels']! as Map)['ruddr.subscription'],
                    ],
                    [renewed, '$againId'],
                  );
                },
              );
            },
          );

          group(
            'when Second\'s login file is written at 06:14, and the clock comes to 06:14:30,',
            () {
              setUp(() async {
                // The reads each stop made of its own login (S371) are
                // before it.
                asked.clear();
                world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14));
                await File(second).create(recursive: true);
                await File(second).writeAsString('{}');
                world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14, 30));
                await until(
                  () => runsOf(world, onSecond.chatId) == 2,
                  what: 'Second\'s chat relaunched',
                );
              });

              test(
                'then Second\'s chat relaunches with that file in GROK_AUTH_PATH, labelled with Second.',
                () {
                  final run = runOf(world.chats.core, onSecond.chatId);

                  expect(
                    [
                      (run['env']! as Map)['GROK_AUTH_PATH'],
                      (run['labels']! as Map)['ruddr.subscription'],
                    ],
                    [second, '$secondId'],
                  );
                },
              );

              test(
                'then whoami was asked again under Second\'s login file alone, and Main\'s chat waits, untried.',
                () {
                  expect(
                    [
                      asked,
                      runsOf(world, onMain.chatId),
                      world.interruptionOf(onMain.chatId)?.nextTryAt,
                    ],
                    [
                      [second],
                      1,
                      isNull,
                    ],
                  );
                },
              );
            },
          );

          test(
            'when you answer Second\'s check Done at 06:14, and the clock comes to 06:14:30, '
            'then Second\'s chat relaunches, and Main\'s waits, untried.',
            () async {
              world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14));
              final check = checkOf(world, onSecond.chatId)!;
              await world.decisions!.answer(check.id!, version: 1, options: []);
              world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14, 30));
              await until(
                () => runsOf(world, onSecond.chatId) == 2,
                what: 'Second\'s chat relaunched',
              );

              expect(
                [
                  runsOf(world, onMain.chatId),
                  world.interruptionOf(onMain.chatId)?.nextTryAt,
                ],
                [1, isNull],
              );
            },
          );

          test(
            'when a third Grok agent on Second, idle, has a turn that gets through at 06:14, and the clock comes to 06:14:30, '
            'then Second\'s stopped chat relaunches, and Main\'s waits, untried.',
            () async {
              final third = await world.idleAgent(
                'grok-second-through',
                kind: AgentKind.grok,
              );
              final at = DateTime.utc(2026, 12, 17, 6, 14);
              world.clock.moveTo(at);
              await world.status(third.agentId, 'working');
              await world.writes(third.path, [
                grokUser('grok-second-through', 0, 'Go on.', at),
                grokReply('grok-second-through', 1, 'Done.', at),
                grokTurn('grok-second-through', 1, at),
              ]);
              await world.status(third.agentId, 'idle');
              world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14, 30));
              await until(
                () => runsOf(world, onSecond.chatId) == 2,
                what: 'Second\'s chat relaunched',
              );

              expect(
                [
                  runsOf(world, onMain.chatId),
                  world.interruptionOf(onMain.chatId)?.nextTryAt,
                ],
                [1, isNull],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
