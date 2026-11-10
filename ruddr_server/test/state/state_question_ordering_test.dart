import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

void main() {
  withServerpod('Questions while hc answers', (builder, _) {
    group(
      'Given a coordinator with block build at v1 whose first question is being typed, with hc holding its answer,',
      () {
        late StateWorld world;
        late Teammate caller;
        late Completer<void> release;

        setUpAll(() async {
          world = await StateWorld.start(
            builder,
            clock: DateTime(2026, 11, 9, 17),
          );
          caller = await world.coordinatorOf('question-order');
          await world.state.set(
            caller.token,
            'build',
            title: 'Build',
            markdown: 'Compiling',
          );
          world.chats.terminals.status(caller.agent.id, 'working');
          await until(
            () =>
                world.chats.agents.agents[caller.agent.id]?.status?.state ==
                AgentState.working,
          );
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          final answer = world.chats.core.onCall;
          var first = true;
          world.chats.core.onCall = (method, params) async {
            if (method == 'terminal.send' && first) {
              first = false;
              await release.future;
            }
            return answer(method, params);
          };
          await world.state.ask(caller.chatId, 'build', 'How far?');
          await until(() => world.typedInto(caller.agent.id).isNotEmpty);
        });

        group(
          'when you ask another question, the agent answers the first and updates the block, and hc answers after the agent became ready,',
          () {
            late List<String> beforeAnswer;
            late List<String> typed;
            late StateBlock stored;
            late StateBlockView shown;

            setUpAll(() async {
              world.clock = DateTime(2026, 11, 9, 17, 1);
              await world.state.ask(caller.chatId, 'build', 'Which checks?');
              await world.state.reply(
                caller.token,
                'build',
                'q1',
                'In review.',
              );
              await world.state.set(
                caller.token,
                'build',
                markdown: 'Checking',
              );
              world.chats.terminals.status(caller.agent.id, 'idle');
              await until(
                () =>
                    world.chats.agents.agents[caller.agent.id]?.status?.state ==
                    AgentState.idle,
              );
              beforeAnswer = world.typedInto(caller.agent.id);
              release.complete();
              await world.typedUpTo(caller, 'build', 2);
              typed = world.typedInto(caller.agent.id);
              stored = (await world.rowsOf(caller)).single;
              shown =
                  (await world.state.watch(caller.chatId).first).blocks!.single;
            });

            test(
              'then the later question waits for the first answer and each is typed once.',
              () {
                expect(beforeAnswer, [
                  '<ruddr-watch>\nbuild question q1 · “How far?”\n</ruddr-watch>',
                ]);
                expect(typed, [
                  '<ruddr-watch>\nbuild question q1 · “How far?”\n</ruddr-watch>',
                  '<ruddr-watch>\nbuild question q2 · “Which checks?”\n</ruddr-watch>',
                ]);
              },
            );

            test(
              'then the update and the question receipt both remain on the row.',
              () {
                expect((stored.latestVersion, stored.typedUpTo), (2, 2));
                expect(shown.lines.map((line) => line.text), [
                  'Checking',
                  'Compiling',
                ]);
              },
            );

            test(
              'then the thread keeps both questions and the answer in receipt order.',
              () {
                expect(
                  [
                    for (final entry in shown.thread)
                      (entry.id, entry.kind, entry.question, entry.text),
                  ],
                  [
                    ('q1', StateEntryKind.question, null, 'How far?'),
                    ('q2', StateEntryKind.question, null, 'Which checks?'),
                    ('q3', StateEntryKind.answer, 'q1', 'In review.'),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
