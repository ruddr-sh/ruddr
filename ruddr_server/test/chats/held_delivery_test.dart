import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart';
import 'held_messages_test.dart' show teamOf;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart' show codexIn;

void main() {
  withServerpod('Delivering held messages', (builder, _) {
    group(
      'Given a coordinator and its paused reviewer with a message from the coordinator waiting,',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat reviewer;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          (coordinator, reviewer) = await teamOf(world, 'review-caller');
          await world.team.send(
            tokenOf(world.core, coordinator.chatId),
            'reviewer',
            'Review the parser',
          );
          await until(() => world.agentOf(reviewer.id!)?.live ?? false);
        });

        group('when the resumed reviewer becomes ready,', () {
          late List<String> delivered;

          setUpAll(() async {
            final agent = world.agentOf(reviewer.id!)!;
            await world.status(agent.id, 'idle');
            await untilHeld(builder, reviewer.id!, [
              ('Review the parser', HeldState.typed),
            ]);
            delivered = world.typedInto(agent.id);
          });

          test('then hc types the text in as from the coordinator.', () {
            expect(delivered, [
              '<hc from="${coordinator.id}">Review the parser</hc>',
            ]);
          });
        });
      },
    );

    group(
      'Given Codex with its first message typed and awaiting transcript confirmation,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          agent = await world.launch(kind: AgentKind.codex, task: 'First');
          await world.status(agent.id, 'idle');
          await untilHeld(builder, agent.chatId, [('First', HeldState.typed)]);
          path = '${(await scratchFolder()).path}/codex.jsonl';
          await writeLines(path, []);
          await world.labelSession(
            agent.id,
            sessionId: 'review-codex',
            path: path,
          );
        });

        group('when Codex records that user message,', () {
          late List<(String, HeldState)> held;

          setUpAll(() async {
            await appendLines(path, [
              jsonEncode({
                'timestamp': DateTime.now().toUtc().toIso8601String(),
                'type': 'event_msg',
                'payload': {
                  'type': 'item_completed',
                  'item': {
                    'type': 'UserMessage',
                    'id': 'review-first',
                    'content': [
                      {'text': 'First'},
                    ],
                  },
                },
              }),
            ]);
            try {
              await untilHeld(builder, agent.chatId, []);
            } on TimeoutException {
              // Assert the observable state if confirmation never arrives.
            }
            held = await heldOnDisk(builder, agent.chatId);
          });

          test('then the held message leaves the database.', () {
            expect(held, isEmpty);
          });
        });
      },
    );

    test(
      'Given a paused Codex chat, '
      'when you send it "/plan Make the build green", which Codex refuses as it works, and it comes back at rest, '
      'then it is typed that command, once.',
      () async {
        final world = await PauseWorld.start(builder);
        final agent = await codexIn(
          world,
          session: 's791-${DateTime.now().microsecondsSinceEpoch}',
          state: 'idle',
        );
        await world.pauses.pause(agent.chatId);

        await world.agents.sendToChat(
          agent.chatId,
          '/plan Make the build green',
        );
        final back = await world.readyResumed(agent);
        await untilHeld(builder, agent.chatId, [
          ('/plan Make the build green', HeldState.typed),
        ]);

        expect(world.typedInto(back.id), ['/plan Make the build green']);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
