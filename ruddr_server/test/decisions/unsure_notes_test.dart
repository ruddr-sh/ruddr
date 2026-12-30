import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../agents/support/pull_world.dart' show claudeScreen;
import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/fake_core.dart';
import '../hc/support/unsure_answers.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/killed_server.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/decision_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// Your note "Too small" on shell/p1's A, as the server types it in.
const tooSmall =
    '<ruddr-watch>\n'
    'shell/p1 note n1 on A · “Too small”\n'
    '</ruddr-watch>';

/// Your notes and answers hc may have typed (S750), as on a slow disk, which
/// can't tell or hasn't answered as the server stops, or is killed (S853): each
/// reaches its agent once.
void main() {
  withServerpod('A note hc may have typed', (sessionBuilder, _) {
    /// Opens shell/p1 [window] for [caller], waited for, and returns its
    /// row's id.
    Future<int> openWindow(DecisionWorld world, Teammate caller) async {
      await world.decisions.open(
        caller.token,
        topic: 'shell',
        kind: DecisionKind.one,
        waits: true,
        markdown: window,
      );
      return (await world.rowsOf(caller)).single.id!;
    }

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, at rest with its box empty, which starts at once on what\'s typed into it,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;
        late String path;
        late List<String> typed;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            settleAfter: const Duration(milliseconds: 200),
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          world.chats.terminals.screens[agent.agent.id] = claudeScreen('');
          path = await world.resting(agent, session: 's750-note');
          world.chats.terminals.answeringSend = (terminal, _) =>
              world.chats.terminals.status(terminal, 'working');
          typed = typedBy(world.chats.terminals);
        });

        test(
          'when you note "Too small" on A, which hc types and can\'t tell of, its agent answers and rests, and "Build passed." goes in after, '
          'then the note went in once, ahead of it.',
          () async {
            nextUnsure(world.chats.core, typing, does: true);
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await until(() => typed.isNotEmpty, what: 'the note typed');
            await world.working(agent, path, tooSmall);
            await world.turnEnds(agent, path);
            await untilHeld(sessionBuilder, agent.chatId, []);
            await until(
              () => world.chats.agents.takesTyping(agent.chatId),
              what: 'its agent taking what comes next',
            );
            await world.chats.agents.typeFor(agent.chatId, 'Build passed.');

            expect(typed, [tooSmall, 'Build passed.']);
          },
        );

        test(
          'when you note "Too small" on A, which hc can\'t tell of and never typed, '
          'then it goes in, once.',
          () async {
            nextUnsure(world.chats.core, typing, does: false);
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await until(() => typed.isNotEmpty, what: 'the note typed');

            expect(typed, [tooSmall]);
          },
        );

        test(
          'when you note "Too small" on A, which hc types but hasn\'t answered as the server stops, its agent answers it meanwhile, the server starts again, and "Build passed." goes in after, '
          'then the note went in once, ahead of it.',
          () async {
            final answer = world.chats.core.onCall;
            world.chats.core.onCall = (method, params) {
              final answered = answer(method, params);
              return typing(method, params) ? FakeHcCore.noReply : answered;
            };
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await until(() => typed.isNotEmpty, what: 'the note typed');
            // As the server's stop, which ends them side by side.
            await Future.wait([world.decisions.close(), world.chats.close()]);
            world.chats.core.onCall = answer;
            final at = DateTime.now().toUtc();
            await appendLines(path, [
              claudePrompt('note', tooSmall, at),
              claudeReply('noted', 'Made wider.', at, tokens: 21000),
              claudeTurnEnd('note-end', at),
            ]);
            world.chats.terminals.status(agent.agent.id, 'idle');
            final again = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
              settleAfter: const Duration(milliseconds: 200),
              core: world.chats.core,
              terminals: world.chats.terminals,
              directory: world.directory,
            );
            await untilHeld(sessionBuilder, agent.chatId, []);
            await until(
              () => again.chats.agents.takesTyping(agent.chatId),
              what: 'its agent taking what comes next',
            );
            await again.chats.agents.typeFor(agent.chatId, 'Build passed.');

            expect(typed, [tooSmall, 'Build passed.']);
          },
        );

        /// The server, killed as [killed] says, once it starts again.
        Future<DecisionWorld> startsAgain(KilledServer killed) async {
          await untilDone(killed.killed, 'the server to be killed');
          await Future.wait([world.decisions.close(), world.chats.close()]);
          await killed.restore();
          return DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            settleAfter: const Duration(milliseconds: 200),
            core: world.chats.core,
            terminals: world.chats.terminals,
            directory: world.directory,
          );
        }

        /// Your answer A, then your note "Too small" on A once the server that
        /// was killed as it typed the answer started again.
        Future<void> answersThenNotes(KilledServer killed) async {
          await world.decisions.answer(decisionId, version: 1, options: ['A']);
          final again = await startsAgain(killed);
          await until(() => typed.isNotEmpty, what: 'the answer typed');
          final at = DateTime.now().toUtc();
          await appendLines(path, [
            claudePrompt('answer', typed.first, at),
            claudeReply('answered', 'Docked.', at, tokens: 21000),
            claudeTurnEnd('answer-end', at),
          ]);
          world.chats.terminals.status(agent.agent.id, 'idle');
          await again.decisions.note(
            decisionId,
            version: 1,
            pin: 'A',
            text: 'Too small',
          );
          await until(() => typed.length > 1, what: 'the note typed');
        }

        test(
          'when you answer it with A, the server is killed right after hc typed that, before it marked it given, and it starts again and types your note on A, '
          'then your answer went in once, and the note by itself (S853).',
          () async {
            await answersThenNotes(
              KilledServer.atNextTyping(
                world.chats.core,
                sessionBuilder.build,
                typed: true,
              ),
            );

            expect(typed, [
              contains('answer n1'),
              allOf(contains('note n2'), isNot(contains('answer n1'))),
            ]);
          },
        );

        test(
          'when you answer it with A, the server is killed right before hc typed that, and it starts again and types your note on A, '
          'then your answer goes in once, and the note by itself (S853).',
          () async {
            await answersThenNotes(
              KilledServer.atNextTyping(
                world.chats.core,
                sessionBuilder.build,
                typed: false,
              ),
            );

            expect(typed, [
              contains('answer n1'),
              allOf(contains('note n2'), isNot(contains('answer n1'))),
            ]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
