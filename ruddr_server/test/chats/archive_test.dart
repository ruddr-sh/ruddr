import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// Archive and Reopen (S101; agents.md, A chat's menu, Archived chats): an
/// archived chat waits at the list's foot, its agent paused as Pause
/// pauses it, and a coordinator's Archive takes its members along; Reopen
/// resumes each, the coordinator first.
void main() {
  withServerpod('Archive and Reopen', (builder, _) {
    /// Starts [name], a member of [coordinator]'s team in the implementer
    /// role, reporting [session], its first turn ended, idle; returns its
    /// chat.
    Future<Chat> memberIn(
      PauseWorld world,
      AgentView coordinator, {
      required String name,
      required String session,
    }) async {
      final started = await world.team.start(
        tokenOf(world.core, coordinator.chatId),
        role: 'implementer',
        name: name,
        task: 'Review the change',
      );
      final member = world.agents.chats.values.singleWhere(
        (chat) =>
            chat.coordinatorChatId == coordinator.chatId &&
            chat.memberName == started,
      );
      await until(() => world.agentOf(member.id!) != null);
      final agent = world.agentOf(member.id!)!;
      await world.status(agent.id, 'idle');
      await until(() => world.agents.waitingCount(member.id!) == 0);
      final path = '${(await scratchFolder()).path}/$session.jsonl';
      await writeLines(path, []);
      await world.labelSession(agent.id, sessionId: session, path: path);
      final ended = DateTime.now().toUtc();
      await appendLines(path, [
        claudePrompt('task-$session', 'Review the change', ended),
        claudeReply('reply-$session', 'Reviewed.', ended, tokens: 40000),
        claudeTurnEnd('end-$session', ended),
      ]);
      await rowRead(
        world.list,
        member.id!,
        (row) => row.lastTurnEndedAt == ended,
      );
      await until(() => world.agents.heldOf(member.id!).isEmpty);
      return member;
    }

    /// Launches a coordinator reporting [session], its one turn ended,
    /// idle.
    Future<AgentView> coordinatorIn(
      PauseWorld world, {
      required String session,
    }) async {
      final agent = await world.launch();
      final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
      final path = '${(await scratchFolder()).path}/$session.jsonl';
      await writeLines(path, [
        claudeReply('reply-$session', 'Ready.', at, tokens: 40000),
        claudeTurnEnd('end-$session', at),
      ]);
      await world.labelSession(agent.id, sessionId: session, path: path);
      await world.status(agent.id, 'idle');
      return agent;
    }

    /// Waits until [chatIds] are paused, as their pauses go on.
    Future<void> untilPaused(PauseWorld world, List<int> chatIds) => until(
      () => chatIds.every((chatId) => world.stateOf(chatId).pausedAt != null),
    );

    // A member that stopped at its own question as it started fresh is no
    // longer on its way: it goes with its coordinator (S604).
    group(
      'Given a coordinator reporting session "s604-lead", idle, '
      'and its member review, started fresh and stopped with no status,',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat member;

        setUp(() async {
          world = await PauseWorld.start(
            builder,
            roles: await teamRoles(),
            attentionAfter: const Duration(milliseconds: 500),
          );
          coordinator = await coordinatorIn(world, session: 's604-lead');
          member = await memberIn(
            world,
            coordinator,
            name: 'review',
            session: 's604-member',
          );
          await world.agents.startFresh(member.id!);
          await until(
            () => world.list.rowOf(member.id!)?.stopped == AgentStop.noStatus,
            what: 'the member told as stopped',
          );
        });

        group('when the coordinator is archived,', () {
          setUp(() async {
            await world.pauses.archive(coordinator.chatId);
            await untilPaused(world, [coordinator.chatId]);
            await until(
              () => world.agentOf(member.id!) == null,
              what: "the member's terminal ended",
            );
          });

          test('then both are marked archived.', () {
            expect(
              [
                for (final chatId in [coordinator.chatId, member.id!])
                  world.stateOf(chatId).archivedAt != null,
              ],
              [true, true],
            );
          });

          test('then the member is told as stopped no more.', () {
            expect(world.list.rowOf(member.id!)?.stopped, isNull);
          });
        });
      },
    );

    group(
      'Given a coordinator reporting session "s101-lead" and its member review reporting "s101-member", both idle,',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat member;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await coordinatorIn(world, session: 's101-lead');
          member = await memberIn(
            world,
            coordinator,
            name: 'review',
            session: 's101-member',
          );
        });

        group('when the coordinator is archived,', () {
          late List<Chat> rows;
          late List<ChatListRow?> listed;

          setUpAll(() async {
            await world.pauses.archive(coordinator.chatId);
            await untilPaused(world, [coordinator.chatId, member.id!]);
            final db = builder.build();
            rows = [
              (await Chat.db.findById(db, coordinator.chatId))!,
              (await Chat.db.findById(db, member.id!))!,
            ];
            listed = [
              world.list.rowOf(coordinator.chatId),
              world.list.rowOf(member.id!),
            ];
          });

          test(
            'then both are marked archived on their rows, and paused on their sessions.',
            () {
              expect(
                [
                  for (final row in rows)
                    (
                      row.agentState.archivedAt != null,
                      row.agentState.pausedAt != null,
                      row.sessionId,
                    ),
                ],
                [(true, true, 's101-lead'), (true, true, 's101-member')],
              );
            },
          );

          test('then the list\'s rows of both say archived.', () {
            expect(
              [for (final row in listed) row?.archivedAt != null],
              [true, true],
            );
          });
        });
      },
    );

    group(
      'Given a coordinator whose agent was stopped, and its member review running on, reporting "s101-member-3", idle,',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat member;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await coordinatorIn(world, session: 's101-lead-3');
          member = await memberIn(
            world,
            coordinator,
            name: 'review',
            session: 's101-member-3',
          );
          await world.agents.stop(coordinator.id);
          await until(() => world.stateOf(coordinator.chatId).endedAt != null);
        });

        test(
          'when the coordinator is archived, '
          'then its member pauses too, on its session.',
          () async {
            await world.pauses.archive(coordinator.chatId);
            await untilPaused(world, [member.id!]);

            final row = (await Chat.db.findById(builder.build(), member.id!))!;
            expect(
              [row.agentState.archivedAt != null, row.sessionId],
              [true, 's101-member-3'],
            );
          },
        );
      },
    );

    group(
      'Given an archived chat still working on its turn, reporting session "s101-archive-wait", its pause waiting for the turn\'s end,',
      () {
        late PauseWorld world;
        late AgentView old;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          old = await claudeIn(
            world,
            session: 's101-archive-wait',
            state: 'working',
          );
          await world.pauses.archive(old.chatId);
          await until(() => world.list.rowOf(old.chatId)?.pausing == true);
        });

        group('when it is reopened, and its turn ends after,', () {
          late AgentColumns row;
          late List<List<String>> runs;

          setUpAll(() async {
            final reopened = world.pauses.reopen(old.chatId);
            await until(() => world.stateOf(old.chatId).archivedAt == null);
            // Its turn ends as hc tells it: its pause goes on from there.
            world.terminals.status(old.id, 'idle');
            await reopened;
            // Until it stands: paused, or back on its session.
            await until(
              () =>
                  world.stateOf(old.chatId).pausedAt != null ||
                  world.runsOf(old.chatId).length > 1,
            );
            row = world.stateOf(old.chatId);
            runs = world.runsOf(old.chatId);
          });

          test('then it is archived no more, and paused no more.', () {
            expect([row.archivedAt, row.pausedAt], [null, null]);
          });

          test('then its session resumed once its pause ended.', () {
            expect(runs, [
              isNot(contains('--resume')),
              containsAllInOrder(['--resume', 's101-archive-wait']),
            ]);
          });
        });
      },
    );

    group(
      'Given a coordinator reporting session "s101-lead-2" and its member review reporting "s101-member-2", both archived and paused,',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat member;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await coordinatorIn(world, session: 's101-lead-2');
          member = await memberIn(
            world,
            coordinator,
            name: 'review',
            session: 's101-member-2',
          );
          await world.pauses.archive(coordinator.chatId);
          await untilPaused(world, [coordinator.chatId, member.id!]);
        });

        group('when the coordinator is reopened,', () {
          late List<Chat> rows;
          late List<List<String>> runs;
          late List<int> order;

          setUpAll(() async {
            await world.pauses.reopen(coordinator.chatId);
            final db = builder.build();
            rows = [
              (await Chat.db.findById(db, coordinator.chatId))!,
              (await Chat.db.findById(db, member.id!))!,
            ];
            runs = [
              world.runsOf(coordinator.chatId).last,
              world.runsOf(member.id!).last,
            ];
            order = [
              for (final chatId in [coordinator.chatId, member.id!])
                world.core.calls.lastIndexWhere(
                  (call) =>
                      call.$1 == 'terminal.run' &&
                      (call.$2['labels'] as Map?)?['ruddr.chat'] == '$chatId',
                ),
            ];
          });

          test(
            'then both are archived no more, and paused no more.',
            () {
              expect(
                [
                  for (final row in rows)
                    (
                      row.agentState.archivedAt,
                      row.agentState.pausedAt,
                      row.agentState.hcAddress != null,
                    ),
                ],
                [(null, null, true), (null, null, true)],
              );
            },
          );

          test('then each resumes its own session.', () {
            expect(runs, [
              containsAllInOrder(['--resume', 's101-lead-2']),
              containsAllInOrder(['--resume', 's101-member-2']),
            ]);
          });

          test('then the coordinator came back before its member.', () {
            expect(order.first, lessThan(order.last));
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
