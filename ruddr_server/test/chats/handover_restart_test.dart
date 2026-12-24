import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// A chat's move to another agent stands across a restart (S650): the
/// pick is kept with the chat's record, and a move under way when the
/// server stopped goes on as it starts again, its next agent run once,
/// its note typed once, ahead of the message that moved it.
void main() {
  withServerpod(
    'A move to another agent across a restart',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      group(
        'Given Claude idle after a turn on session "s650-r1", with Codex picked to take it over on terra · high, and the server started again,',
        () {
          late PauseWorld after;
          late AgentView claude;

          setUpAll(() async {
            final models = await listing(handoverModels);
            final before = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: models,
            );
            claude = await claudeIn(before, session: 's650-r1', state: 'idle');
            await before.agents.pickAgent(
              claude.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
              ),
            );
            await before.close();
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              roles: await teamRoles(),
              models: models,
            );
            await until(
              () => after.list.rowOf(claude.chatId) != null,
              what: 'its row',
            );
          });

          test('then its row still names Codex on terra · high, on Main.', () {
            expect(
              after.list.rowOf(claude.chatId)!.nextAgent?.toJson(),
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(
                  model: 'terra',
                  effort: 'high',
                  id: 'gpt-6.1-terra',
                ),
                subscription: 'Main',
              ).toJson(),
            );
          });

          group('when your message "Look again." goes,', () {
            late AgentView codex;

            setUpAll(() async {
              await after.agents.sendToChat(claude.chatId, 'Look again.');
              codex = await movedAgentIn(
                after,
                claude.chatId,
                left: claude,
                session: 's650-r1-codex',
                path: await newTranscript('s650-r1-codex'),
              );
              await until(
                () => after.typedInto(codex.id).isNotEmpty,
                what: 'Codex\'s first message',
              );
            });

            test(
              'then Claude is stopped, and Codex, on gpt-6.1-terra at high, is typed your message at the end of the note of the move.',
              () {
                expect(
                  [
                    after.callsTo(claude.id),
                    after.runsOf(claude.chatId).last,
                    after.typedInto(codex.id),
                  ],
                  [
                    contains('terminal.kill'),
                    containsAllInOrder(['codex', '-m', 'gpt-6.1-terra']),
                    [
                      allOf(
                        startsWith('You take this chat over from Claude'),
                        endsWith('\n\nLook again.'),
                      ),
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s650-r2", with Codex picked to take it over, your message "Look again." gone, Claude stopped, and the server stopped while hc held Codex\'s run unanswered,',
        () {
          late PauseWorld before;
          late AgentView claude;

          setUpAll(() async {
            final models = await listing(handoverModels);
            before = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: models,
            );
            claude = await claudeIn(before, session: 's650-r2', state: 'idle');
            await before.agents.pickAgent(
              claude.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
              ),
            );
            final answer = before.core.onCall;
            final held = Completer<Object?>();
            before.core.onCall = (method, params) =>
                method == 'terminal.run' &&
                    (params['argv'] as List?)?.contains('codex') == true
                ? held.future
                : answer(method, params);
            await before.agents.sendToChat(claude.chatId, 'Look again.');
            // Its own chat's run alone: the scenarios before left their
            // chats in the database, which this server takes up too.
            await until(
              () => before
                  .runsOf(claude.chatId)
                  .any((argv) => argv.contains('codex')),
              what: 'Codex\'s run asked of hc',
            );
            await before.close();
            before.core.onCall = answer;
          });

          group('when the server starts again, and Codex comes in,', () {
            late PauseWorld after;
            late AgentView codex;

            setUpAll(() async {
              after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                roles: await teamRoles(),
                models: await listing(handoverModels),
              );
              codex = await movedAgentIn(
                after,
                claude.chatId,
                left: claude,
                session: 's650-r2-codex',
                path: await newTranscript('s650-r2-codex'),
              );
              await until(
                () => after.typedInto(codex.id).isNotEmpty,
                what: 'Codex\'s first message',
              );
            });

            test(
              'then its chat is Codex\'s, and Codex is typed your message once, at the end of the note of the move.',
              () {
                expect(
                  [
                    after.chatOf(claude.chatId).agentKind,
                    after.typedInto(codex.id),
                  ],
                  [
                    AgentKind.codex,
                    [
                      allOf(
                        startsWith('You take this chat over from Claude'),
                        endsWith('\n\nLook again.'),
                      ),
                    ],
                  ],
                );
              },
            );
          });
        },
      );
    },
  );
}
