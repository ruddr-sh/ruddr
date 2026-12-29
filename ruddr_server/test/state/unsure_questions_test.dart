import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../agents/support/pull_world.dart' show claudeScreen;
import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/unsure_answers.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/state_world.dart';

/// Your question "How far is the review?" on s24, as the server types it.
const howFar =
    '<ruddr-watch>\n'
    's24 question q1 · “How far is the review?”\n'
    '</ruddr-watch>';

/// Your questions on a block hc may have typed (S750), as on a slow disk,
/// which can't tell: each reaches its agent once.
void main() {
  withServerpod('A question hc may have typed', (sessionBuilder, _) {
    group(
      'Given a coordinator whose s24 "S24 · Pause one agent" is at v1, its agent at rest with its box empty, which starts at once on what\'s typed into it,',
      () {
        late StateWorld world;
        late Teammate coordinator;
        late String path;
        late List<String> typed;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17, 30),
            settleAfter: const Duration(milliseconds: 200),
          );
          coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            's24',
            title: 'S24 · Pause one agent',
            markdown: 'Review round 3',
          );
          final at = DateTime.now().toUtc();
          path = await world.chats.recordFor(
            coordinator.agent,
            [
              claudeReply('ready', 'Ready.', at, tokens: 20000),
              claudeTurnEnd('ready-end', at),
            ],
            session: 's750-question',
          );
          world.chats.terminals.screens[coordinator.agent.id] = claudeScreen(
            '',
          );
          await world.chats.report(coordinator.agent.id, 'idle');
          world.chats.terminals.answeringSend = (terminal, _) =>
              world.chats.terminals.status(terminal, 'working');
          typed = typedBy(world.chats.terminals);
        });

        test(
          'when you ask "How far is the review?" on s24, which hc types and can\'t tell of, its agent answers and rests, and "Build passed." goes in after, '
          'then the question went in once, ahead of it.',
          () async {
            nextUnsure(world.chats.core, typing, does: true);
            await world.state.ask(
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            await world.typedUpTo(coordinator, 's24', 1);
            final at = DateTime.now().toUtc();
            await appendLines(path, [
              claudePrompt('question', howFar, at),
              claudeReply('answer', 'Round 3.', at, tokens: 21000),
              claudeTurnEnd('answer-end', at),
            ]);
            await world.chats.report(coordinator.agent.id, 'idle');
            await untilHeld(sessionBuilder, coordinator.chatId, []);
            await until(
              () => world.chats.agents.takesTyping(coordinator.chatId),
              what: 'its agent taking what comes next',
            );
            await world.chats.agents.typeFor(
              coordinator.chatId,
              'Build passed.',
            );

            expect(typed, [howFar, 'Build passed.']);
          },
        );

        test(
          'when you ask "How far is the review?" on s24, which hc can\'t tell of and never typed, '
          'then it goes in, once.',
          () async {
            nextUnsure(world.chats.core, typing, does: false);
            await world.state.ask(
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            await until(() => typed.isNotEmpty, what: 'the question typed');

            expect(typed, [howFar]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
