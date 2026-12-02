import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';

/// What an Antigravity chat's row says it runs (S259, round 2): a call
/// you deny on its dialog gets no result, nor its turn an end, as agy
/// writes no step for it, so its rest ends it
/// (AgentProgram.transcriptEndsEveryCall); and its words for what it does
/// now, its newest progress note, the words of a step of its model's that
/// calls a tool (S255's step words; AgentProgram.stepWords).
void main() {
  withServerpod(
    'An Antigravity chat\'s running command',
    (builder, _) {
      group(
        'Given an Antigravity chat at work whose conversation is S259\'s probe as far as its call of `touch denied.txt`, its row running that command,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUp(() async {
            world = await ChatWorld.start(builder);
            agent = await world.launch(kind: AgentKind.antigravity);
            await world.report(agent.id, 'working');
            await world.recordFor(
              agent,
              [
                for (final line in Kit.named(
                  'antigravity',
                ).lines('transcripts/probe.jsonl'))
                  if ((jsonDecode(line) as Map)['step_index'] as int <= 26)
                    line,
              ],
              session: 'c0ffee00-0000-4000-8000-000000000259',
            );
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.runningCommand ==
                  'touch denied.txt',
            );
          });

          test(
            'when agy rests, as it does once you deny it on its dialog, writing no step, '
            'then its row runs no command.',
            () async {
              await world.report(agent.id, 'idle');
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.status?.state ==
                    AgentState.idle,
              );

              expect(world.list.rowOf(agent.chatId)?.runningCommand, isNull);
            },
          );

          test(
            'when its dialog asks you, '
            'then its row still runs `touch denied.txt`.',
            () async {
              await world.report(agent.id, 'blocked');
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.status?.state ==
                    AgentState.blocked,
              );

              expect(
                world.list.rowOf(agent.chatId)?.runningCommand,
                'touch denied.txt',
              );
            },
          );
        },
      );

      group(
        'Given an Antigravity chat hc reports working, its conversation empty,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String steps;

          setUp(() async {
            world = await ChatWorld.start(builder);
            agent = await world.launch(kind: AgentKind.antigravity);
            steps = await world.recordFor(
              agent,
              const [],
              session: 'c0ffee00-0000-4000-8000-000000000261',
            );
            await world.report(agent.id, 'working');
          });

          test(
            'when it gains S259\'s live turn\'s message and its call of `ls`, the call\'s step holding the words "I\'ll list them." too, '
            'then its row says "I\'ll list them.".',
            () async {
              final turn = Kit.named(
                'antigravity',
              ).lines('transcripts/turn.jsonl').toList();
              await appendLines(steps, [
                turn[0],
                jsonEncode({
                  ...jsonDecode(turn[1]) as Map<String, Object?>,
                  'content': 'I\'ll list them.',
                }),
              ]);
              await until(
                () => world.list.rowOf(agent.chatId)?.status?.message != null,
              );

              expect(
                world.list.rowOf(agent.chatId)?.status?.message,
                'I\'ll list them.',
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
