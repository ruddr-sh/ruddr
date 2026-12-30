import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/chat_world.dart' show rowsTold;
import 'support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/pause_chats.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart' show transcriptOf;

/// A pause takes a chat out of work where you see it counted, from its
/// request on (S379; the owner, 2026-12-07: "Paused chats should leave the
/// 'working' on the focused tab immediately"): the change of its row that
/// first says pausing is the one Focus and the phone's count read, and a
/// coordinator's pause says pausing on each of its running members' rows
/// before its own, whatever its starts wait on. At work is the agent's own
/// turn as its machine knows it (shell.md, *At work is the agent's own
/// turn*), which the row never says at rest before it: while a
/// coordinator's pause waits on its starts, before any record takes it,
/// each row says pausing and at work, its turn going on; a resume brings it
/// back once its agent works, never before.
void main() {
  withServerpod(
    'A pause and at work',
    (builder, _) {
      /// Whether one of [rows] says pausing.
      bool saysPausing(List<ChatListRow> rows) =>
          rows.any((row) => row.pausing == true);

      // No chat an earlier scenario's Pause all held holds this one's.
      setUp(() => holdNoChat(builder));

      group(
        'Given a Claude chat at work on your message "Check the parser.",',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(builder);
            final String path;
            (agent, path) = await idleChat(world, 'aw-one');
            await typedTurn(world, agent, path, 'Check the parser.');
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.atWork == true,
            );
          });

          tearDown(() => world.close());

          test(
            'when you pause it, '
            'then its row has said pausing by the time the pause is under way.',
            () async {
              final rows = rowsTold(world.list, agent.chatId);
              await world.pauses.begin(agent.chatId);

              expect(saysPausing(rows), true);
            },
          );
        },
      );

      group(
        'Given two Claude chats at work, on your messages "Check the parser." and "Check the lexer.",',
        () {
          late PauseWorld world;
          late AgentView parser;
          late AgentView lexer;

          setUp(() async {
            world = await PauseWorld.start(builder);
            final String parserPath;
            final String lexerPath;
            (parser, parserPath) = await idleChat(world, 'aw-parser');
            (lexer, lexerPath) = await idleChat(world, 'aw-lexer');
            await typedTurn(world, parser, parserPath, 'Check the parser.');
            await typedTurn(world, lexer, lexerPath, 'Check the lexer.');
            for (final agent in [parser, lexer]) {
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.atWork == true,
              );
            }
          });

          tearDown(() => world.close());

          test(
            'when you pull Pause all, '
            'then each one\'s row has said pausing by the time the pauses are under way.',
            () async {
              final parserRows = rowsTold(world.list, parser.chatId);
              final lexerRows = rowsTold(world.list, lexer.chatId);
              await world.pauses.pauseAll();

              expect(
                [saysPausing(parserRows), saysPausing(lexerRows)],
                [true, true],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator at work on your message "Plan the parser.", '
        'and its member "implementer" at work on "Fix the parser.",',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUp(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, member) = await teamOf(world, 'aw-team');
            await typedTurn(
              world,
              coordinator,
              transcriptOf(world, coordinator),
              'Plan the parser.',
            );
            await typedTurn(
              world,
              member,
              transcriptOf(world, member),
              'Fix the parser.',
            );
            for (final agent in [coordinator, member]) {
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.atWork == true,
              );
            }
          });

          tearDown(() => world.close());

          test(
            'when you pause the coordinator, '
            'then each one\'s row has said pausing by the time its pause is under way.',
            () async {
              final coordinatorRows = rowsTold(world.list, coordinator.chatId);
              final memberRows = rowsTold(world.list, member.chatId);
              await world.pauses.begin(coordinator.chatId);

              expect(
                [saysPausing(coordinatorRows), saysPausing(memberRows)],
                [true, true],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator at work on your message "Plan the parser.", its member "implementer" at work on "Fix the parser.", '
        'and a second member "second" it starts, whose launch hc holds,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;
          late Completer<void> letLaunch;
          late Future<Object?> launched;
          Future<void>? pause;

          setUp(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, member) = await teamOf(world, 'aw-launch');
            await typedTurn(
              world,
              coordinator,
              transcriptOf(world, coordinator),
              'Plan the parser.',
            );
            await typedTurn(
              world,
              member,
              transcriptOf(world, member),
              'Fix the parser.',
            );
            for (final agent in [coordinator, member]) {
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.atWork == true,
              );
            }
            final launching = Completer<void>();
            letLaunch = Completer<void>();
            final answer = world.core.onCall;
            world.core.onCall = (method, params) async {
              if (method == 'terminal.run' && !launching.isCompleted) {
                launching.complete();
                await letLaunch.future;
              }
              return answer(method, params);
            };
            launched = world.team
                .start(
                  tokenOf(world.core, coordinator.chatId),
                  role: 'implementer',
                  name: 'second',
                  task: 'Write the parser docs',
                )
                .then<Object?>((value) => value, onError: (Object e) => e);
            await untilDone(launching.future, 'hc asked to run "second"');
          });

          tearDown(() async {
            if (!letLaunch.isCompleted) letLaunch.complete();
            await launched;
            await pause?.catchError((Object _) {});
            await world.close();
          });

          test(
            'when you pause the coordinator, '
            "then its member's row says pausing before the coordinator's row first does, and each says its turn goes on, at work, as their machines have it while the launch holds their pauses.",
            () async {
              final told = <ChatListRow>[];
              final listening = world.list.changes.listen((event) {
                if (event.row case final row?) told.add(row);
              });
              addTearDown(listening.cancel);
              pause = world.pauses.begin(coordinator.chatId);
              await until(
                () => told.any(
                  (row) =>
                      row.chatId == coordinator.chatId && row.pausing == true,
                ),
                what: "the coordinator's row says pausing",
              );

              final before = told.takeWhile(
                (row) =>
                    row.chatId != coordinator.chatId || row.pausing != true,
              );
              final memberThen = before
                  .where((row) => row.chatId == member.chatId)
                  .lastOrNull;
              final coordinatorThen = told.firstWhere(
                (row) =>
                    row.chatId == coordinator.chatId && row.pausing == true,
              );
              expect(
                (
                  member: (memberThen?.pausing, memberThen?.atWork),
                  coordinator: (
                    coordinatorThen.pausing,
                    coordinatorThen.atWork,
                  ),
                ),
                (member: (true, true), coordinator: (true, true)),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat pausing while its turn on your message "Run the parser tests." is open, hc reporting it idle before its transcript records that turn\'s end,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await PauseWorld.start(builder);
            (agent, path) = await idleChat(world, 'aw-idle');
            await typedTurn(world, agent, path, 'Run the parser tests.');
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.atWork == true,
            );
            await world.pauses.begin(agent.chatId);
            await world.status(agent.id, 'idle');
            await rowRead(
              world.list,
              agent.chatId,
              (row) =>
                  row.pausing == true && row.status?.state == AgentState.idle,
            );
          });

          tearDown(() => world.close());

          test(
            'when its row is read, '
            'then it says its turn open, its agent at rest, as the pause waits for that turn\'s end (S379).',
            () {
              final row = world.list.rowOf(agent.chatId)!;
              final step = world.agents
                  .recordOf(agent.chatId)
                  ?.openPause
                  ?.step
                  .name;

              expect(
                (row.turnOpen, row.atWork, step),
                (true, false, 'turnEnd'),
              );
            },
          );

          test(
            'when its transcript records that turn\'s end, '
            'then its row says its turn closed (S379).',
            () async {
              final at = DateTime.now().toUtc();
              await appendLines(path, [
                claudeReply('reply-parser', 'Done.', at, tokens: 40000),
                claudeTurnEnd('end-parser', at),
              ]);
              await world.agents.until(
                agent.chatId,
                (record) => !record.turnOpen,
              );

              expect(world.list.rowOf(agent.chatId)!.turnOpen, false);
            },
          );
        },
      );

      group('Given a Claude chat paused at rest,', () {
        late PauseWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          world = await PauseWorld.start(builder);
          (agent, path) = await world.pausedChat('aw-back');
        });

        tearDown(() => world.close());

        test(
          'when you resume it and its agent is back, idle, '
          'then its row stands at rest, no longer paused, before any turn of it.',
          () async {
            await world.agents.resume(agent.chatId);
            final back = await world.readyResumed(agent);
            await world.labelSession(back.id, sessionId: 'aw-back', path: path);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.agentId == back.id && row.pausedAt == null,
            );

            final row = world.list.rowOf(agent.chatId)!;
            expect((row.pausing, row.atWork), (false, false));
          },
        );

        test(
          'when you resume it and its agent takes your message "Go on with the parser." into a turn, '
          'then its row is at work.',
          () async {
            await world.agents.resume(agent.chatId);
            final back = await world.readyResumed(agent);
            await world.labelSession(back.id, sessionId: 'aw-back', path: path);
            await typedTurn(world, back, path, 'Go on with the parser.');
            await world.agents.until(
              agent.chatId,
              (record) => record.atWork,
            );

            expect(world.list.rowOf(agent.chatId)!.atWork, true);
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
