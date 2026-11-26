import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

void main() {
  withServerpod('A pick alongside a pause', (builder, _) {
    group(
      'Given a working Codex chat on luna low with a terra high pick waiting and your Pause waiting for the same turn,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late Future<void> pausing;

        setUpAll(() async {
          final file = File('${(await scratchFolder()).path}/models.yaml');
          await file.writeAsString(
            'codex:\n  models:\n    luna: gpt-6-luna\n    terra: gpt-6.1-terra\n  efforts: [low, high]\n',
          );
          world = await PauseWorld.start(
            builder,
            models: ModelLists(path: file.path),
            picking: (
              compactionLimit: const Duration(milliseconds: 300),
              takeWithin: const Duration(milliseconds: 300),
            ),
          );
          agent = await codexIn(
            world,
            session: 'pick-pause',
            model: 'gpt-6-luna',
            effort: 'low',
            state: 'working',
          );
          await world.picks!.pick(
            agent.chatId,
            model: 'terra',
            effort: 'high',
          );
          pausing = world.pauses.pause(agent.chatId);
          await until(() => world.list.rowOf(agent.chatId)!.pausing == true);
        });

        group('when the agent finishes its turn,', () {
          late AgentColumns kept;
          late int runs;
          Object? failed;

          setUpAll(() async {
            world.terminals.status(agent.id, 'idle');
            try {
              await pausing.timeout(hangAfter);
            } on Object catch (error) {
              failed = error;
            }
            await until(
              () =>
                  !world.stateOf(agent.chatId).relaunching &&
                  !world.stateOf(agent.chatId).resuming,
            );
            kept = world.stateOf(agent.chatId);
            runs = world.runsOf(agent.chatId).length;
          });

          test(
            'then it pauses, keeps the pick for your Resume, and is typed no /model.',
            () {
              expect(failed, isNull);
              expect(kept.pausedAt, isNotNull);
              expect(
                [
                  kept.pick?.model,
                  kept.pick?.effort,
                  runs,
                  world
                      .typedInto(agent.id)
                      .where((text) => text.startsWith('/model')),
                ],
                ['gpt-6.1-terra', 'high', 1, isEmpty],
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
