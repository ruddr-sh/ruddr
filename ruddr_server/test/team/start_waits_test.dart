import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../agents/support/outside_homes.dart';
import '../chats/support/compaction_world.dart' show claudeTurnEnd;
import '../chats/support/pause_chats.dart';
import '../chats/support/pause_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/team_support.dart';

/// `ruddr agent start` while Pause all stands (S696; SPEC §21): its member
/// waits, its chat made and its task held, and the coordinator is told so;
/// it starts at Resume all, after its coordinator, in the order it was
/// asked, a restart of the server in between or not. A session a
/// coordinator brings in waits the same way, and a chat you start runs.
void main() {
  withServerpod(
    'A start under Pause all',
    (builder, endpoints) {
      // No chat an earlier scenario's Pause all held holds this one's.
      setUp(() => holdNoChat(builder));

      /// The chats of coordinator [lead]'s team, its own included, that
      /// [world]'s hc was asked to run an agent for after its first [calls]
      /// calls, in order (mechanics only).
      List<int> ranAfter(PauseWorld world, int lead, int calls) => [
        for (final (method, params) in world.core.calls.skip(calls))
          if (method == 'terminal.run')
            if (int.parse((params['labels']! as Map)['ruddr.chat']! as String)
                case final chatId
                when chatId == lead ||
                    world.chatOf(chatId).coordinatorChatId == lead)
              chatId,
      ];

      /// A coordinator of [session] in its turn in [world], Pause all pulled,
      /// the token its agent calls with, and its transcript's path (mechanics
      /// only).
      Future<(AgentView, String, String)> pulledAtWork(
        PauseWorld world,
        String session,
      ) async {
        final (lead, path) = await idleChat(world, session);
        await typedTurn(world, lead, path, 'Build the team.');
        await world.pauses.pauseAll();
        return (lead, tokenOf(world.core, lead.chatId), path);
      }

      /// [world]'s team as the CLI's calls reach it (mechanics only).
      void servesCalls(PauseWorld world) {
        RuddrServices.team = world.team;
        addTearDown(() => RuddrServices.team = null);
      }

      group(
        'Given a coordinator in its turn as you pull Pause all,',
        () {
          late PauseWorld world;
          late AgentView lead;
          late String token;

          setUpAll(() async {
            await holdNoChat(builder);
            world = await PauseWorld.start(builder, roles: await teamRoles());
            servesCalls(world);
            (lead, token, _) = await pulledAtWork(world, 's696-lead');
          });

          group(
            'when its agent runs `ruddr agent start implementer` with "Fix the parser",',
            () {
              late String answer;
              late int member;
              late ChatListRow row;
              late List<int> ran;

              setUpAll(() async {
                final calls = world.core.calls.length;

                answer = await endpoints.team.start(
                  builder,
                  token,
                  'implementer',
                  null,
                  null,
                  'Fix the parser',
                );

                member = world.agents.chats.values
                    .singleWhere((it) => it.coordinatorChatId == lead.chatId)
                    .id!;
                await until(
                  () => world.list.rowOf(member) != null,
                  what: 'its row',
                );
                row = world.list.rowOf(member)!;
                ran = ranAfter(world, lead.chatId, calls);
              });

              test(
                'then it\'s told that all is paused, and when it starts.',
                () {
                  expect(
                    answer,
                    'all is paused: implementer starts as soon as the owner '
                    'resumes all, chat $member',
                  );
                },
              );

              test('then nothing runs for it.', () {
                expect(ran, isEmpty);
              });

              test('then it counts as one Pause all holds, paused.', () {
                expect((row.inPauseAll, row.pausedAt != null), (true, true));
              });
            },
          );
        },
      );

      /// A coordinator of [session] in its turn as you pulled Pause all, whose
      /// agent then started [names], in that order, before the server restarted:
      /// the server after it, the coordinator, and its transcript's path
      /// (mechanics only).
      Future<(PauseWorld, AgentView, String)> startedBeforeRestart(
        String session,
        List<String> names,
      ) async {
        await holdNoChat(builder);
        final roles = await teamRoles();
        final before = await PauseWorld.start(builder, roles: roles);
        final (lead, token, path) = await pulledAtWork(before, session);
        for (final name in names) {
          await before.team.start(
            token,
            role: 'implementer',
            name: name,
            task: 'Fix the $name',
          );
        }
        await before.close();
        final world = await PauseWorld.start(
          builder,
          core: before.core,
          terminals: before.terminals,
          roles: roles,
        );
        return (world, lead, path);
      }

      /// Coordinator [lead]'s turn in [world] ends, its transcript at [path],
      /// and Pause all has it (mechanics only).
      Future<void> comesToRest(
        PauseWorld world,
        AgentView lead,
        String path,
      ) async {
        await appendLines(path, [
          claudeTurnEnd('built', DateTime.now().toUtc()),
        ]);
        world.terminals.status(lead.id, 'idle');
        await until(
          () => world.stateOf(lead.chatId).pausedAt != null,
          what: 'the coordinator paused',
        );
      }

      /// The names of those of [lead]'s team that [world]'s hc was asked to
      /// start after its first [calls] calls, in order (mechanics only).
      List<String> startedAfter(PauseWorld world, AgentView lead, int calls) =>
          [
            for (final chatId in ranAfter(world, lead.chatId, calls))
              world.chatOf(chatId).memberName ?? 'coordinator',
          ];

      group(
        'Given a coordinator in its turn as you pull Pause all, whose agent then started "parser", "lexer" and "printer", in that order, before the server restarted,',
        () {
          late PauseWorld world;
          late AgentView lead;
          late String path;

          setUpAll(() async {
            (world, lead, path) = await startedBeforeRestart('s696-order', [
              'parser',
              'lexer',
              'printer',
            ]);
          });

          group(
            'when its turn ends, and you pull Resume all, hc slow to start the first,',
            () {
              late List<String> ran;

              /// Those hc was asked to start by the time it started the first.
              late List<String> ranMeanwhile;
              late List<List<Object?>> typed;

              setUpAll(() async {
                await comesToRest(world, lead, path);
                final calls = world.core.calls.length;
                List<String> started() => startedAfter(world, lead, calls);
                final answer = world.core.onCall;
                world.core.onCall = (method, params) async {
                  if (method != 'terminal.run') return answer(method, params);
                  world.core.onCall = answer;
                  try {
                    await until(
                      () => started().length > 1,
                      within: absentFor,
                      what: 'another start beside the first',
                    );
                  } on TimeoutException {
                    // None came, as none should yet.
                  }
                  ranMeanwhile = started();
                  return answer(method, params);
                };

                await world.pauses.resumeAll();

                await until(
                  () => started().length == 3,
                  what: 'the three members launched',
                );
                ran = started();
                typed = [];
                for (final chatId in ranAfter(world, lead.chatId, calls)) {
                  await until(
                    () => world.agentOf(chatId) != null,
                    what: 'its agent up',
                  );
                  final agent = world.agentOf(chatId)!;
                  await world.status(agent.id, 'idle');
                  await until(
                    () => world.typedInto(agent.id).isNotEmpty,
                    what: 'its task typed',
                  );
                  typed.add([
                    for (final (into, words, _) in sends(world.core))
                      if (into == agent.id) words,
                  ]);
                }
              });

              test(
                'then they start in the order it asked them, while it stays at rest (S783).',
                () {
                  expect(ran, ['parser', 'lexer', 'printer']);
                },
              );

              test(
                'then none is started before hc started the first (S988).',
                () {
                  expect(ranMeanwhile, ['parser']);
                },
              );

              test('then each is given its task.', () {
                expect(typed, [
                  ['Fix the parser'],
                  ['Fix the lexer'],
                  ['Fix the printer'],
                ]);
              });
            },
          );
        },
      );

      test(
        'Given a coordinator in its turn as you pull Pause all, whose agent then started "parser" and "lexer", in that order, before the server restarted, '
        'when its turn ends, and you pull Resume all, hc refusing to start the first, '
        'then the second starts after it all the same (S988).',
        () async {
          final (world, lead, path) = await startedBeforeRestart('s988-fails', [
            'parser',
            'lexer',
          ]);
          await comesToRest(world, lead, path);
          final calls = world.core.calls.length;
          final answer = world.core.onCall;
          world.core.onCall = (method, params) async {
            if (method != 'terminal.run') return answer(method, params);
            world.core.onCall = answer;
            throw FakeHcError('spawn_failed', 'could not start Claude');
          };

          await world.pauses.resumeAll();
          await until(
            () => startedAfter(world, lead, calls).contains('lexer'),
            what: 'lexer launched',
          );

          expect(startedAfter(world, lead, calls), ['parser', 'lexer']);
        },
      );

      test(
        'Given a coordinator in its turn as you pull Pause all, its member "parser" paused by you before, '
        'when its agent runs `ruddr agent fresh` for "parser", '
        'then it\'s told that all is paused, and nothing runs for it.',
        () async {
          final world = await PauseWorld.start(
            builder,
            roles: await teamRoles(),
          );
          servesCalls(world);
          final (lead, path) = await idleChat(world, 's696-fresh');
          final member = await pausedMember(
            world,
            lead,
            'parser',
            's696-fresh-m',
          );
          await typedTurn(world, lead, path, 'Build the team.');
          await world.pauses.pauseAll();
          final calls = world.core.calls.length;

          final answer = await endpoints.team.fresh(
            builder,
            tokenOf(world.core, lead.chatId),
            'parser',
          );

          expect(
            [answer, ranAfter(world, lead.chatId, calls)],
            [
              'all is paused: parser starts fresh as soon as the owner '
                  'resumes all, chat ${member.id}',
              <int>[],
            ],
          );
        },
      );

      test(
        'Given a coordinator and another chat, both held by Pause all, the coordinator resumed since by you alone, '
        'when its agent runs `ruddr agent start implementer` with "Fix the parser", '
        'then it\'s told that all is paused still, and nothing runs for it.',
        () async {
          final world = await PauseWorld.start(
            builder,
            roles: await teamRoles(),
          );
          servesCalls(world);
          final (lead, _) = await idleChat(world, 's696-let-go');
          final (other, _) = await idleChat(world, 's696-held');
          await world.pauses.pauseAll();
          await until(
            () =>
                world.stateOf(lead.chatId).pausedAt != null &&
                world.stateOf(other.chatId).pausedAt != null,
            what: 'both paused',
          );
          await world.agents.resume(lead.chatId);
          final calls = world.core.calls.length;

          final answer = await endpoints.team.start(
            builder,
            tokenOf(world.core, lead.chatId),
            'implementer',
            null,
            null,
            'Fix the parser',
          );

          final member = world.agents.chats.values
              .singleWhere((it) => it.coordinatorChatId == lead.chatId)
              .id!;
          expect(
            [answer, ranAfter(world, lead.chatId, calls)],
            [
              'all is paused: implementer starts as soon as the owner '
                  'resumes all, chat $member',
              <int>[],
            ],
          );
        },
      );

      test(
        'Given a coordinator in its turn as you pull Pause all, '
        'when you start a chat yourself, '
        'then it runs.',
        () async {
          final world = await PauseWorld.start(
            builder,
            roles: await teamRoles(),
          );
          await pulledAtWork(world, 's696-yours');

          final yours = await world.launch();

          expect(
            world.agents.recordOf(yours.chatId)?.liveTerminal?.address,
            yours.id,
          );
        },
      );

      group(
        'Given a coordinator in its turn as you pull Pause all, and a Claude session of its project at rest in a process of its own,',
        () {
          const session = '5e55e540-0696-4a1a-8a1a-000000000001';
          late PauseWorld world;
          late AgentView lead;
          late String token;

          setUpAll(() async {
            await holdNoChat(builder);
            final homes = await OutsideHomes.create();
            await homes.claudeSession(
              session,
              cwd: await homes.folder('server-work'),
              firstMessage: 'Build the server',
            );
            await homes.claudeRuns(session);
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              outside: homes.sessions,
            );
            servesCalls(world);
            (lead, token, _) = await pulledAtWork(world, 's696-brings');
          });

          group(
            'when its agent brings it in as "server", and you pull Resume all,',
            () {
              late String answer;
              late int member;
              late List<int> before;
              late List<List<String>> after;

              setUpAll(() async {
                final calls = world.core.calls.length;

                answer = await endpoints.team.bringIn(
                  builder,
                  token,
                  'implementer',
                  'server',
                  session,
                  AgentKind.claude,
                  true,
                );
                member = world.agents.chats.values
                    .singleWhere((it) => it.coordinatorChatId == lead.chatId)
                    .id!;
                before = ranAfter(world, lead.chatId, calls);
                await world.pauses.resumeAll();
                await until(
                  () => world.runsOf(member).isNotEmpty,
                  what: 'its session resumed',
                );
                after = world.runsOf(member);
              });

              test(
                'then it\'s told that all is paused, and when it comes in.',
                () {
                  expect(
                    answer,
                    'all is paused: server comes in as soon as the owner '
                    'resumes all, chat $member',
                  );
                },
              );

              test('then nothing ran for it before Resume all.', () {
                expect(before, isEmpty);
              });

              test('then its session resumes once after it.', () {
                expect(
                  [
                    for (final argv in after)
                      argv[argv.indexOf('--resume') + 1],
                  ],
                  [session],
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
