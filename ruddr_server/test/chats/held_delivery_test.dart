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
          late List<(String?, String?)> delivered;

          setUpAll(() async {
            final agent = world.agentOf(reviewer.id!)!;
            await world.status(agent.id, 'idle');
            await untilHeld(builder, reviewer.id!, [
              ('Review the parser', HeldState.typed),
            ]);
            delivered = [
              for (final (method, params) in world.core.calls)
                if (method == 'terminal.send' && params['terminal'] == agent.id)
                  (params['text'] as String?, params['caller'] as String?),
            ];
          });

          test('then hc receives the text with its original caller.', () {
            expect(delivered, [('Review the parser', coordinator.id)]);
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
  }, rollbackDatabase: RollbackDatabase.disabled);
}
