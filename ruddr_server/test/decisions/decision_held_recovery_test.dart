import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../agents/support/timer_gate.dart';
import '../chats/support/compaction_world.dart' show claudePrompt;
import '../chats/support/pause_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'decision_typed_notes_test.dart' show window;
import 'support/decision_world.dart';

void main() {
  withServerpod(
    'Decisions during held-message recovery',
    (builder, _) {
      group(
        'Given a resumed chat with an earlier decision and your message recorded before a restart, '
        'its send answer lost and over 8 MiB of progress after it,',
        () {
          late DecisionWorld before;
          late AgentView agent;
          late int decisionId;

          setUpAll(() async {
            final openedAt = DateTime.now().toUtc().subtract(
              const Duration(minutes: 1),
            );
            before = await DecisionWorld.start(builder, now: () => openedAt);
            final caller = await before.coordinatorOf('app');
            await before.decisions.open(
              caller.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await before.rowsOf(caller)).single.id!;
            final folder = await scratchFolder();
            final path = '${folder.path}/talk.jsonl';
            await writeLines(path, []);
            await before.chats.labelSession(
              caller.agent.id,
              sessionId: 'review-decision-recovery',
              path: path,
            );
            await before.pause(caller, session: 'review-decision-recovery');
            final answer = before.chats.core.onCall;
            before.chats.core.onCall = (method, params) =>
                method == 'terminal.send'
                ? FakeHcCore.noReply
                : answer(method, params);
            await before.chats.agents.sendToChat(caller.chatId, 'Continue');
            agent = await before.readyBack(caller.chatId);
            await before.chats.labelSession(
              agent.id,
              sessionId: 'review-decision-recovery',
              path: path,
              source: 'resume',
            );
            await until(() => before.typedInto(agent.id).isNotEmpty);
            await untilHeld(builder, agent.chatId, [
              ('Continue', HeldState.going),
            ]);
            await before.decisions.close();
            await before.chats.close();
            before.chats.core.onCall = answer;
            final at = DateTime.now().toUtc();
            await appendLines(path, [
              claudePrompt('review-recorded-message', 'Continue', at),
              for (var i = 0; i < 80; i++)
                jsonEncode({
                  'type': 'progress',
                  'uuid': 'review-progress-$i',
                  'timestamp': at.toIso8601String(),
                  'data': {'text': 'Synthetic progress. ' * 8000},
                }),
            ]);
          });

          group('when the server settles the lost answer at idle,', () {
            late ChatPage newest;
            late List<String> typed;
            late List<(String, HeldState)> held;

            setUpAll(() async {
              final timer = TimerGate(const Duration(hours: 1));
              final clock = DateTime.now();
              late DecisionService decisions;
              final after = await timer.run(
                () => PauseWorld.start(
                  builder,
                  core: before.chats.core,
                  terminals: before.chats.terminals,
                  settleAfter: timer.delay,
                  now: () => clock,
                  recordedLines: (chatId) => decisions.chatLinesOf(chatId),
                ),
              );
              decisions = DecisionService(
                directory: before.directory,
                withSession: <T>(action) => action(builder.build()),
                team: after.team,
              );
              await decisions.start();
              addTearDown(decisions.close);
              newest = await after.transcripts.page(agent.chatId);
              await until(() => timer.pending);
              timer.fire();
              await until(
                () =>
                    after.agents.heldOf(agent.chatId).isEmpty ||
                    before.typedInto(agent.id).length > 1,
              );
              final deadline = DateTime.now().add(const Duration(seconds: 5));
              do {
                held = await heldOnDisk(builder, agent.chatId);
                if (!held.any((m) => m.$2 == HeldState.going)) break;
                if (DateTime.now().isAfter(deadline))
                  throw TimeoutException('settle');
                await Future<void>.delayed(const Duration(milliseconds: 10));
              } while (true);
              typed = before.typedInto(agent.id);
            });

            test(
              'then a page containing only server records does not stop recovery.',
              () {
                expect(newest.items.first.id, 'decision:$decisionId');
                expect(newest.items.map((item) => item.kind), [
                  ChatItemKind.decisionCard,
                  ChatItemKind.paused,
                  ChatItemKind.resumed,
                ]);
                expect(newest.before, isNotNull);
                expect(held, isEmpty);
              },
            );

            test('then your message was typed only once.', () {
              expect(typed, ['Continue']);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
