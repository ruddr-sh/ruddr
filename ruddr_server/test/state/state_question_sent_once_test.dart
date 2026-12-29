import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/state_world.dart';

/// Your question on a block, sent with the app's id for it, is taken once
/// (S497), as a note is (S491): a send of an id taken before, as the app
/// sends one whose answer it lost, writes nothing and is answered with the
/// entry that one took, which carries its id, though the server started
/// again or the block was dropped since. A question with no id is taken
/// each time, as before.
void main() {
  withServerpod('Your question sent once', (sessionBuilder, endpoints) {
    /// Each entry of [view]'s thread, as its id, its kind, its text and
    /// its send id.
    List<String> entriesOf(StateBlockView view) => [
      for (final entry in view.thread)
        '${entry.id} ${entry.kind.name} "${entry.text}" ${entry.sendId}',
    ];

    /// Types [text] into [caller]'s agent after what the server had begun
    /// to type into it: once a write of the state's on its [block], at v1,
    /// went after the state's writes before it, in the agent's lane, after
    /// what went in before.
    Future<void> typedAfterAll(
      StateWorld world,
      Teammate caller,
      String block,
      String text,
    ) async {
      await world.state.read(caller.chatId, block, 1);
      await world.chats.agents.typeFor(caller.chatId, text);
    }

    group(
      'Given a coordinator whose s24 "S24 · Pause one agent" is at v1,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17, 30),
          );
          RuddrServices.state = world.state;
          addTearDown(() => RuddrServices.state = null);
          coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            's24',
            title: 'S24 · Pause one agent',
            markdown: 'Review round 3',
          );
        });

        group(
          'when you ask "How far is the review?" on s24 with the send id "a1", '
          'and send it again with that id,',
          () {
            late StateEntry first;
            late StateEntry again;
            late StateBlockView whole;

            setUp(() async {
              first = await endpoints.state.ask(
                asOwner(sessionBuilder),
                coordinator.chatId,
                's24',
                'How far is the review?',
                sendId: 'a1',
              );
              again = await endpoints.state.ask(
                asOwner(sessionBuilder),
                coordinator.chatId,
                's24',
                'How far is the review?',
                sendId: 'a1',
              );
              whole = await world.wholeOf(coordinator, 's24');
            });

            test('then the second is answered with the first\'s entry.', () {
              expect(jsonEncode(again.toJson()), jsonEncode(first.toJson()));
            });

            test('then the first\'s entry carries its send id.', () {
              expect(first.sendId, 'a1');
            });

            test('then s24\'s thread holds one question.', () {
              expect(entriesOf(whole), [
                'q1 question "How far is the review?" a1',
              ]);
            });
          },
        );

        test(
          'when you ask "How far is the review?" on s24 with the send id "a1", '
          'and "And the gate?" with "a2", '
          'then s24\'s thread holds both questions.',
          () async {
            await endpoints.state.ask(
              asOwner(sessionBuilder),
              coordinator.chatId,
              's24',
              'How far is the review?',
              sendId: 'a1',
            );
            await endpoints.state.ask(
              asOwner(sessionBuilder),
              coordinator.chatId,
              's24',
              'And the gate?',
              sendId: 'a2',
            );
            final whole = await world.wholeOf(coordinator, 's24');

            expect(entriesOf(whole), [
              'q1 question "How far is the review?" a1',
              'q2 question "And the gate?" a2',
            ]);
          },
        );

        test(
          'when you ask "How far is the review?" on s24 twice with no send id, '
          'then s24\'s thread holds two questions, as before send ids.',
          () async {
            await endpoints.state.ask(
              asOwner(sessionBuilder),
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            await endpoints.state.ask(
              asOwner(sessionBuilder),
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            final whole = await world.wholeOf(coordinator, 's24');

            expect(entriesOf(whole), [
              'q1 question "How far is the review?" null',
              'q2 question "How far is the review?" null',
            ]);
          },
        );

        group(
          'when you ask "How far is the review?" on s24 with the send id "a1", '
          'and the server starts again, '
          'and you send it again with that id,',
          () {
            late StateEntry first;
            late StateEntry again;
            late StateBlockView whole;

            setUp(() async {
              first = await endpoints.state.ask(
                asOwner(sessionBuilder),
                coordinator.chatId,
                's24',
                'How far is the review?',
                sendId: 'a1',
              );
              await world.restart();
              RuddrServices.state = world.state;
              again = await endpoints.state.ask(
                asOwner(sessionBuilder),
                coordinator.chatId,
                's24',
                'How far is the review?',
                sendId: 'a1',
              );
              whole = await world.wholeOf(coordinator, 's24');
            });

            test('then the second is answered with the first\'s entry.', () {
              expect(jsonEncode(again.toJson()), jsonEncode(first.toJson()));
            });

            test('then s24\'s thread holds one question.', () {
              expect(entriesOf(whole), [
                'q1 question "How far is the review?" a1',
              ]);
            });
          },
        );

        group(
          'when you ask "How far is the review?" on s24 with the send id "a1", '
          'and its agent drops s24, '
          'and you send it again with that id,',
          () {
            late StateEntry first;
            late StateEntry again;

            setUp(() async {
              first = await endpoints.state.ask(
                asOwner(sessionBuilder),
                coordinator.chatId,
                's24',
                'How far is the review?',
                sendId: 'a1',
              );
              await world.state.drop(coordinator.token, 's24', 'Landed');
              again = await endpoints.state.ask(
                asOwner(sessionBuilder),
                coordinator.chatId,
                's24',
                'How far is the review?',
                sendId: 'a1',
              );
            });

            test(
              'then the second is answered with the first\'s entry, '
              'and not refused as dropped.',
              () {
                expect(
                  jsonEncode(again.toJson()),
                  jsonEncode(first.toJson()),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose build is at v1 and whose agent is working, '
      'and an hc that drops its connection, unanswered, on the next text typed into it,',
      () {
        late StateWorld world;
        late Teammate coordinator;
        late String path;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime.utc(2026, 12, 16, 10),
          );
          RuddrServices.state = world.state;
          addTearDown(() => RuddrServices.state = null);
          coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            'build',
            title: 'Build',
            markdown: 'Running checks',
          );
          path = await world.chats.recordFor(
            coordinator.agent,
            const [],
            session: 's307-sent-once',
          );
          await world.chats.report(coordinator.agent.id, 'working');
          var dropped = false;
          world.chats.terminals.answeringSend = (_, _) {
            if (dropped) return;
            dropped = true;
            world.chats.core.subscribers.single.drop();
          };
        });

        group(
          'when you ask "Which checks?" on build with the send id "a1", '
          'and once hc is back, send it again with that id, '
          'and its agent answers it and rests, "Build passed." going in after,',
          () {
            late List<String> typed;

            setUp(() async {
              await endpoints.state.ask(
                asOwner(sessionBuilder),
                coordinator.chatId,
                'build',
                'Which checks?',
                sendId: 'a1',
              );
              await untilHeld(sessionBuilder, coordinator.chatId, [
                (
                  '<ruddr-watch>\nbuild question q1 · “Which checks?”\n</ruddr-watch>',
                  HeldState.going,
                ),
              ]);
              await until(
                () =>
                    world.chats.core.connections >= 2 &&
                    world.chats.agents.gateway.connected,
                what: 'hc connected again',
              );
              await endpoints.state.ask(
                asOwner(sessionBuilder),
                coordinator.chatId,
                'build',
                'Which checks?',
                sendId: 'a1',
              );
              final at = DateTime.now().toUtc();
              await appendLines(path, [
                claudePrompt(
                  'question',
                  '<ruddr-watch>\nbuild question q1 · “Which checks?”\n</ruddr-watch>',
                  at,
                ),
                claudeReply('answer', 'Unit tests.', at, tokens: 21000),
                claudeTurnEnd('answer-end', at),
              ]);
              await world.chats.report(coordinator.agent.id, 'idle');
              await untilHeld(sessionBuilder, coordinator.chatId, []);
              await until(
                () => world.chats.agents.takesTyping(coordinator.chatId),
                what: 'its agent taking what comes next',
              );
              await typedAfterAll(world, coordinator, 'build', 'Build passed.');
              typed = world.typedInto(coordinator.agent.id);
            });

            test(
              'then its agent was typed q1 once, ahead of "Build passed.".',
              () {
                expect(typed, [
                  '<ruddr-watch>\nbuild question q1 · “Which checks?”\n</ruddr-watch>',
                  'Build passed.',
                ]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
