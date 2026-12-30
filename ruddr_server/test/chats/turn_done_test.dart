import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';

/// A turn ends as hc says `done`, as well as `idle` (S38's probe: hc says
/// `done` after a turn, for a minute and more): what waited for the agent
/// to be ready goes in then (SPEC §21).
void main() {
  withServerpod('A turn ended as hc says done', (builder, _) {
    group(
      'Given a Claude chat paused to resume session "d-held", with "First" sent to it,',
      () {
        late PauseWorld world;
        late AgentView paused;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (paused, _) = await world.pausedChat('d-held');
          await world.agents.sendToChat(paused.chatId, 'First');
        });

        group('when its resumed agent says its turn is done,', () {
          late List<String> typed;

          setUpAll(() async {
            await until(() => world.resumedAgentOf(paused) != null);
            final resumed = world.resumedAgentOf(paused)!;
            await world.status(resumed.id, 'done');
            await untilHeld(builder, paused.chatId, [
              ('First', HeldState.typed),
            ]);
            await until(() => world.agents.waitingCount(paused.chatId) == 0);
            await world.agents.gateway.get(resumed.id);
            typed = world.typedInto(resumed.id);
          });

          test('then "First" is typed into it, once.', () {
            expect(typed, ['First']);
          });
        });
      },
    );

    group(
      'Given a coordinator, idle, its member "reviewer" paused to resume session "d-up", '
      'and "Ask @reviewer for a second pass" sent to the coordinator,',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat reviewer;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await world.launch();
          await world.status(coordinator.id, 'idle');
          final name = await world.team.start(
            tokenOf(world.core, coordinator.chatId),
            role: 'implementer',
            name: 'reviewer',
            task: 'Review the change',
          );
          reviewer = world.agents.chats.values.singleWhere(
            (chat) =>
                chat.coordinatorChatId == coordinator.chatId &&
                chat.memberName == name,
          );
          await until(() => world.agentOf(reviewer.id!) != null);
          final member = world.agentOf(reviewer.id!)!;
          await world.status(member.id, 'idle');
          await until(() => world.agents.waitingCount(reviewer.id!) == 0);
          final path = '${(await scratchFolder()).path}/d-up.jsonl';
          await writeLines(path, []);
          await world.labelSession(member.id, sessionId: 'd-up', path: path);
          final ended = DateTime.now().toUtc();
          await appendLines(path, [
            claudePrompt('task', 'Review the change', ended),
            claudeReply('reviewed', 'Reviewed.', ended, tokens: 40000),
            claudeTurnEnd('reviewed-end', ended),
          ]);
          await rowRead(
            world.list,
            reviewer.id!,
            (row) => row.lastTurnEndedAt == ended,
          );
          await until(() => world.agents.heldOf(reviewer.id!).isEmpty);
          await world.pauses.pause(reviewer.id!);
          await world.agents.sendToChat(
            coordinator.chatId,
            'Ask @reviewer for a second pass',
          );
          await until(() => world.runsOf(reviewer.id!).length == 2);
        });

        group('when the reviewer\'s resumed agent says its turn is done,', () {
          late List<String> typed;

          setUpAll(() async {
            await until(() => world.agentOf(reviewer.id!)?.live ?? false);
            await world.status(world.agentOf(reviewer.id!)!.id, 'done');
            await untilHeld(builder, coordinator.chatId, [
              ('Ask @reviewer for a second pass', HeldState.typed),
            ]);
            await until(
              () => world.agents.waitingCount(coordinator.chatId) == 0,
            );
            await world.agents.gateway.get(coordinator.id);
            typed = world.typedInto(coordinator.id);
          });

          test('then the message goes into the coordinator, once.', () {
            expect(typed, ['Ask @reviewer for a second pass']);
          });
        });
      },
    );

    group(
      'Given a coordinator, idle, its member "reviewer" paused to resume session "d-late", '
      '"Ask @reviewer for a second pass" sent to the coordinator, '
      'and the reviewer\'s resume waiting for its row to be written,',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late String resumed;
        late Completer<void> release;

        setUpAll(() async {
          var armed = false;
          final writing = Completer<void>();
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          world = await PauseWorld.start(
            builder,
            roles: await teamRoles(),
            // The resume's row write, the first chat write after its run,
            // waits for the test.
            agentSessions: <T>(Future<T> Function(Session) action) async {
              if (armed && T == Chat) {
                armed = false;
                writing.complete();
                await release.future;
              }
              return action(builder.build());
            },
          );
          coordinator = await world.launch();
          await world.status(coordinator.id, 'idle');
          await world.pausedMember(
            coordinator,
            name: 'reviewer',
            session: 'd-late',
          );
          world.terminals.onRun = (address) {
            resumed = address;
            armed = true;
          };
          await world.agents.sendToChat(
            coordinator.chatId,
            'Ask @reviewer for a second pass',
          );
          await untilDone(writing.future, 'the reviewer\'s row\'s write begun');
          await until(() => world.agents.agents.containsKey(resumed));
        });

        group(
          'when the reviewer\'s resumed agent says its turn is done before that row is written,',
          () {
            late List<String> typed;

            setUpAll(() async {
              await world.status(resumed, 'done');
              release.complete();
              await untilHeld(builder, coordinator.chatId, [
                ('Ask @reviewer for a second pass', HeldState.typed),
              ]);
              await until(
                () => world.agents.waitingCount(coordinator.chatId) == 0,
              );
              await world.agents.gateway.get(coordinator.id);
              typed = world.typedInto(coordinator.id);
            });

            test('then the message goes into the coordinator, once.', () {
              expect(typed, ['Ask @reviewer for a second pass']);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
