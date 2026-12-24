import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeTurnEnd;
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

typedef _Team = ({
  PauseWorld world,
  AgentView coordinator,
  String path,
  Chat reviewer,
});

/// A message of yours that waits for the member its @ names (SPEC §21),
/// as you pull a pause after it (S685): the pull is the newer of the two,
/// so the message keeps nobody from pausing and wakes nobody, and goes on
/// as any @ message does once its own chat's agent is back. What an @ does
/// with no pause pulled since is held_mentions_test's.
void main() {
  withServerpod('What an @ holds as you pause', (builder, _) {
    // No chat an earlier scenario's Pause all held holds this one's.
    setUp(() => holdNoChat(builder));

    /// A coordinator, idle, and its member "reviewer", paused to resume
    /// [session] (mechanics only).
    Future<_Team> teamAsleep(String session) async {
      final world = await PauseWorld.start(builder, roles: await teamRoles());
      final (coordinator, path) = await idleChat(world, '$session-lead');
      final reviewer = await pausedMember(
        world,
        coordinator,
        'reviewer',
        session,
      );
      return (
        world: world,
        coordinator: coordinator,
        path: path,
        reviewer: reviewer,
      );
    }

    /// [team]'s reviewer's resumed terminal, reporting [session] and at work
    /// before it was ever ready (mechanics only).
    Future<String> reviewerWorks(_Team team, String session) async {
      final (:world, :coordinator, path: _, :reviewer) = team;
      await until(
        () => world.agentOf(reviewer.id!)?.live ?? false,
        what: 'the reviewer\'s terminal',
      );
      final back = world.agentOf(reviewer.id!)!.id;
      final path = '${(await scratchFolder()).path}/$session-back.jsonl';
      await writeLines(path, []);
      await world.labelSession(back, sessionId: session, path: path);
      await world.status(back, 'working');
      await world.agents.until(
        reviewer.id!,
        (record) => record.liveTerminal?.address == back,
        timeout: hangAfter,
      );
      return back;
    }

    /// [team]'s coordinator's turn ends, its agent at rest, unless its
    /// turn's end has stopped it already (mechanics only).
    Future<void> turnEnds(_Team team) async {
      final (:world, :coordinator, :path, reviewer: _) = team;
      final at = DateTime.now().toUtc();
      await appendLines(path, [
        claudeTurnEnd('end-${at.microsecondsSinceEpoch}', at),
      ]);
      await rowRead(
        world.list,
        coordinator.chatId,
        (row) => row.lastTurnEndedAt == at,
      );
      if (world.terminals.records.containsKey(coordinator.id)) {
        world.terminals.status(coordinator.id, 'idle');
      }
    }

    /// Waits until chat [chatId] is paused in [world] (mechanics only).
    Future<void> untilPaused(PauseWorld world, int chatId) =>
        world.agents.until(
          chatId,
          (record) => record.stand is m.Paused,
          timeout: hangAfter,
        );

    /// Whether each of [chatIds] is paused in [world].
    List<bool> pausedIn(PauseWorld world, List<int> chatIds) => [
      for (final chatId in chatIds)
        world.agents.recordOf(chatId)?.stand is m.Paused,
    ];

    /// What waits in chat [chatId] of [world], as its chat draws it: each
    /// message's words, and whom it waits for.
    List<(String?, String?)> waitingIn(PauseWorld world, int chatId) => [
      for (final item in world.agents.heldOf(chatId)) (item.text, item.toName),
    ];

    group(
      'Given a coordinator, idle, and "Ask @reviewer for a look" waiting in its chat for its member "reviewer", back for it and at work,',
      () {
        group(
          'when you pull Pause all, and the reviewer\'s turn ends,',
          () {
            late _Team team;
            late List<bool> paused;
            late List<String> typed;
            late List<(String?, String?)> waiting;

            setUpAll(() async {
              await holdNoChat(builder);
              team = await teamAsleep('at-all');
              await team.world.agents.sendToChat(
                team.coordinator.chatId,
                'Ask @reviewer for a look',
              );
              final back = await reviewerWorks(team, 'at-all');

              await team.world.pauses.pauseAll();
              await team.world.status(back, 'idle');
              final chatIds = [team.coordinator.chatId, team.reviewer.id!];
              for (final chatId in chatIds) {
                await untilPaused(team.world, chatId);
              }
              paused = pausedIn(team.world, chatIds);
              typed = team.world.typedInto(team.coordinator.id);
              waiting = waitingIn(team.world, team.coordinator.chatId);
            });

            test('then both are paused.', () {
              expect(paused, [true, true]);
            });

            test('then nothing went into the coordinator.', () {
              expect(typed, isEmpty);
            });

            test('then the message waits for the reviewer still.', () {
              expect(waiting, [('Ask @reviewer for a look', 'reviewer')]);
            });
          },
        );
      },
    );

    group(
      'Given a coordinator you paused with its team, "Ask @reviewer for a look" waiting in its chat since before for its member "reviewer",',
      () {
        late _Team team;

        setUp(() async {
          team = await teamAsleep('at-own');
          await team.world.agents.sendToChat(
            team.coordinator.chatId,
            'Ask @reviewer for a look',
          );
          final back = await reviewerWorks(team, 'at-own');
          await team.world.pauses.begin(team.coordinator.chatId);
          await team.world.status(back, 'idle');
          await untilPaused(team.world, team.coordinator.chatId);
        });

        test(
          'when the server starts again, '
          'then both stay paused, the message waking neither.',
          () async {
            final chatIds = [team.coordinator.chatId, team.reviewer.id!];
            await team.world.close();
            final world = await PauseWorld.start(
              builder,
              core: team.world.core,
              terminals: team.world.terminals,
              roles: await teamRoles(),
            );
            await world.agents.ready;

            expect(
              [
                pausedIn(world, chatIds),
                chatIds.map(world.agents.wakingHeld),
              ],
              [
                [true, true],
                [false, false],
              ],
            );
          },
        );

        test(
          'when you resume the coordinator alone, and the reviewer is ready after it, '
          'then the message brought the reviewer back, and goes in.',
          () async {
            final (:world, :coordinator, path: _, :reviewer) = team;
            await world.agents.resume(coordinator.chatId);
            await until(
              () => world.runsOf(reviewer.id!).length == 3,
              what: 'the reviewer\'s resume',
            );
            final lead = world.agentOf(coordinator.chatId)!.id;
            await world.status(lead, 'idle');
            await until(
              () => world.agentOf(reviewer.id!)?.live ?? false,
              what: 'the reviewer\'s new terminal',
            );
            await world.status(world.agentOf(reviewer.id!)!.id, 'idle');
            await until(
              () => world.typedInto(lead).isNotEmpty,
              what: 'the message',
            );

            expect(world.typedInto(lead), ['Ask @reviewer for a look']);
          },
        );
      },
    );

    group(
      'Given a coordinator, idle, "Ask @reviewer for a look" waiting in its chat for its member "reviewer", and the reviewer paused by you again since,',
      () {
        late _Team team;

        setUp(() async {
          team = await teamAsleep('at-again');
          await team.world.agents.sendToChat(
            team.coordinator.chatId,
            'Ask @reviewer for a look',
          );
          final back = await reviewerWorks(team, 'at-again');
          await team.world.pauses.begin(team.reviewer.id!);
          await team.world.status(back, 'idle');
          await untilPaused(team.world, team.reviewer.id!);
        });

        test(
          'when the server starts again, '
          'then the reviewer stays paused, the message waking it no more.',
          () async {
            final chatId = team.reviewer.id!;
            await team.world.close();
            final world = await PauseWorld.start(
              builder,
              core: team.world.core,
              terminals: team.world.terminals,
              roles: await teamRoles(),
            );
            await world.agents.ready;

            expect(
              [
                pausedIn(world, [chatId]),
                world.agents.wakingHeld(chatId),
              ],
              [
                [true],
                false,
              ],
            );
          },
        );

        test(
          'when you pause the coordinator, and resume it, '
          'then the reviewer is brought back.',
          () async {
            final (:world, :coordinator, path: _, :reviewer) = team;
            await world.pauses.pause(coordinator.chatId).timeout(hangAfter);
            await world.agents.resume(coordinator.chatId);
            await until(
              () => world.runsOf(reviewer.id!).length == 3,
              what: 'the reviewer\'s resume',
            );

            expect(
              world.runsOf(reviewer.id!).last,
              containsAllInOrder(['--resume', 'at-again']),
            );
          },
        );
      },
    );

    test(
      'Given a coordinator in its turn on "Split the work.", "Ask @reviewer for a look" waiting in its chat for its paused member "reviewer", and you paused the coordinator since, '
      'when you resume it before its turn ends, '
      'then the reviewer is brought back.',
      () async {
        final team = await teamAsleep('at-off');
        final (:world, :coordinator, :path, :reviewer) = team;
        await typedTurn(world, coordinator, path, 'Split the work.');
        await world.agents.sendToChat(
          coordinator.chatId,
          'Ask @reviewer for a look',
        );
        final back = await reviewerWorks(team, 'at-off');
        await world.pauses.begin(coordinator.chatId);
        await world.status(back, 'idle');
        await untilPaused(world, reviewer.id!);

        await world.agents.resume(coordinator.chatId);
        await until(
          () => world.runsOf(reviewer.id!).length == 3,
          what: 'the reviewer\'s resume',
        );

        expect(
          world.runsOf(reviewer.id!).last,
          containsAllInOrder(['--resume', 'at-off']),
        );
      },
    );

    test(
      'Given a coordinator in its turn on "Split the work.", "Ask @reviewer for a look" waiting in its chat for its paused member "reviewer", you paused the coordinator since, and the server restarted after that, '
      'when its turn ends, '
      'then it pauses, the message waiting still.',
      () async {
        final team = await teamAsleep('at-mid');
        final (world: before, :coordinator, :path, :reviewer) = team;
        await typedTurn(before, coordinator, path, 'Split the work.');
        await before.agents.sendToChat(
          coordinator.chatId,
          'Ask @reviewer for a look',
        );
        final back = await reviewerWorks(team, 'at-mid');
        await before.pauses.begin(coordinator.chatId);
        await before.status(back, 'idle');
        await untilPaused(before, reviewer.id!);
        await before.close();
        final world = await PauseWorld.start(
          builder,
          core: before.core,
          terminals: before.terminals,
          roles: await teamRoles(),
        );
        await world.agents.ready;

        await turnEnds((
          world: world,
          coordinator: coordinator,
          path: path,
          reviewer: reviewer,
        ));
        await untilPaused(world, coordinator.chatId);

        expect(
          [
            world.typedInto(coordinator.id),
            waitingIn(world, coordinator.chatId),
          ],
          [
            ['Split the work.'],
            [('Ask @reviewer for a look', 'reviewer')],
          ],
        );
      },
    );

    test(
      'Given a coordinator, idle, and "Ask @reviewer for a look", then "And check the lexer.", waiting in its chat for its member "reviewer", at work, '
      'when you pause the coordinator, and the turn it then takes ends, '
      'then it pauses, only "And check the lexer." gone in.',
      () async {
        final team = await teamAsleep('at-behind');
        final (:world, :coordinator, :path, :reviewer) = team;
        for (final text in [
          'Ask @reviewer for a look',
          'And check the lexer.',
        ]) {
          await world.agents.sendToChat(coordinator.chatId, text);
        }
        final back = await reviewerWorks(team, 'at-behind');

        await world.pauses.begin(coordinator.chatId);
        await world.status(back, 'idle');
        await until(
          () => world.typedInto(coordinator.id).isNotEmpty,
          what: 'your other message',
        );
        final at = DateTime.now().toUtc();
        await appendLines(path, [
          claudePrompt('lexer', 'And check the lexer.', at),
        ]);
        await world.status(coordinator.id, 'working');
        await turnEnds(team);
        await untilPaused(world, coordinator.chatId);

        expect(
          [
            world.typedInto(coordinator.id),
            waitingIn(world, coordinator.chatId),
          ],
          [
            ['And check the lexer.'],
            [('Ask @reviewer for a look', 'reviewer')],
          ],
        );
      },
    );

    test(
      'Given a coordinator in its turn on "Split the work.", which you paused with its team, and "Ask @reviewer for a look" sent to it since, its member "reviewer" back for it and at work, '
      'when you pause the reviewer again, and both turns end, '
      'then the coordinator pauses, the message waiting still.',
      () async {
        final team = await teamAsleep('at-after');
        final (:world, :coordinator, :path, :reviewer) = team;
        await typedTurn(world, coordinator, path, 'Split the work.');
        await world.pauses.begin(coordinator.chatId);
        await world.agents.sendToChat(
          coordinator.chatId,
          'Ask @reviewer for a look',
        );
        final back = await reviewerWorks(team, 'at-after');

        await world.pauses.begin(reviewer.id!);
        await world.status(back, 'idle');
        await turnEnds(team);
        await untilPaused(world, coordinator.chatId);

        expect(waitingIn(world, coordinator.chatId), [
          ('Ask @reviewer for a look', 'reviewer'),
        ]);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
