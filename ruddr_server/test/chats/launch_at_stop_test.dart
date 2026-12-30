import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// A server that's stopping runs no launch (S662): a move whose launch
/// falls as it stops stays open, as a server that dies there leaves it,
/// and the next start's recovery runs it, once, never refused as hc
/// refuses one. Its other window, hc holding the run as the server stops,
/// is handover_restart_test's.
void main() {
  withServerpod(
    'A move whose launch falls as the server stops',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      group(
        'Given Claude\'s chat paused to resume session "s662-paused", your message "Look again." sent to it, and the server stopped before its resume ran,',
        () {
          late PauseWorld before;
          late AgentView paused;
          late List<List<String>> ranBefore;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (paused, _) = await before.pausedChat('s662-paused');
            final sent = before.runsOf(paused.chatId).length;
            await before.stopBeforeLaunch(
              paused.chatId,
              () => before.agents.sendToChat(paused.chatId, 'Look again.'),
            );
            ranBefore = before.runsOf(paused.chatId).sublist(sent);
          });

          group('when the server starts again,', () {
            late List<List<String>> ranAfter;
            late List<String> typed;
            late List<ChatItemKind> lines;

            setUpAll(() async {
              final started = before.runsOf(paused.chatId).length;
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              final resumed = await after.readyResumed(paused);
              await until(
                () => after.typedInto(resumed.id).isNotEmpty,
                what: 'your message',
              );
              ranAfter = after.runsOf(paused.chatId).sublist(started);
              typed = after.typedInto(resumed.id);
              lines = [
                for (final line in after.agents.pauseLinesOf(paused.chatId))
                  line.kind,
              ];
            });

            test(
              'then the stopping server ran nothing, and the next one resumed "s662-paused" once.',
              () {
                expect(
                  [ranBefore, ranAfter],
                  [
                    isEmpty,
                    [
                      containsAllInOrder(['--resume', 's662-paused']),
                    ],
                  ],
                );
              },
            );

            test('then your message is typed into it once.', () {
              expect(typed, ['Look again.']);
            });

            test(
              'then its thread tells of its pause and its resume, once each.',
              () {
                expect(lines, [ChatItemKind.paused, ChatItemKind.resumed]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s662-fresh", started fresh, and the server stopped after Claude ended, before its fresh session ran,',
        () {
          late PauseWorld before;
          late AgentView claude;
          late List<List<String>> ranBefore;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            claude = await claudeIn(
              before,
              session: 's662-fresh',
              state: 'idle',
            );
            final asked = before.runsOf(claude.chatId).length;
            await before.stopBeforeLaunch(claude.chatId, () async {
              // Its caller waits for the new agent, which comes only with
              // the next start.
              unawaited(
                before.agents
                    .startFresh(claude.chatId)
                    .then<void>((_) {}, onError: (Object _) {}),
              );
            });
            ranBefore = before.runsOf(claude.chatId).sublist(asked);
          });

          group('when the server starts again,', () {
            late List<List<String>> ranAfter;

            setUpAll(() async {
              final started = before.runsOf(claude.chatId).length;
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(
                () =>
                    after.agentOf(claude.chatId) != null &&
                    after.agentOf(claude.chatId)!.id != claude.id,
                what: 'its fresh agent',
              );
              ranAfter = after.runsOf(claude.chatId).sublist(started);
            });

            test(
              'then the stopping server ran nothing, and the next one started Claude once, on no earlier session.',
              () {
                expect(
                  [ranBefore, ranAfter],
                  [
                    isEmpty,
                    [
                      allOf(contains('claude'), isNot(contains('--resume'))),
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s662-relaunch", relaunched for your "Go on." as its launch is behind, and the server stopped after Claude ended, before its relaunch ran,',
        () {
          late PauseWorld before;
          late AgentView claude;
          late List<List<String>> ranBefore;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            claude = await claudeIn(
              before,
              session: 's662-relaunch',
              state: 'idle',
            );
            final asked = before.runsOf(claude.chatId).length;
            await before.stopBeforeLaunch(
              claude.chatId,
              () async {
                await before.agents.owe(claude.chatId, m.OwedLaunch.behind);
                await before.agents.sendToChat(claude.chatId, 'Go on.');
              },
            );
            ranBefore = before.runsOf(claude.chatId).sublist(asked);
          });

          group('when the server starts again,', () {
            late List<List<String>> ranAfter;

            setUpAll(() async {
              final started = before.runsOf(claude.chatId).length;
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(
                () =>
                    after.agentOf(claude.chatId) != null &&
                    after.agentOf(claude.chatId)!.id != claude.id,
                what: 'its relaunched agent',
              );
              ranAfter = after.runsOf(claude.chatId).sublist(started);
            });

            test(
              'then the stopping server ran nothing, and the next one resumed "s662-relaunch" once.',
              () {
                expect(
                  [ranBefore, ranAfter],
                  [
                    isEmpty,
                    [
                      containsAllInOrder(['--resume', 's662-relaunch']),
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s662-move", with Codex picked to take it over, your message "Look again." sent, and the server stopped after Claude ended, before Codex ran,',
        () {
          late PauseWorld before;
          late AgentView claude;
          late List<List<String>> ranBefore;

          setUpAll(() async {
            final models = await listing(handoverModels);
            before = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: models,
            );
            claude = await claudeIn(
              before,
              session: 's662-move',
              state: 'idle',
            );
            await before.agents.pickAgent(
              claude.chatId,
              NextAgent(agentKind: AgentKind.codex),
            );
            final sent = before.runsOf(claude.chatId).length;
            await before.stopBeforeLaunch(
              claude.chatId,
              () => before.agents.sendToChat(claude.chatId, 'Look again.'),
            );
            ranBefore = before.runsOf(claude.chatId).sublist(sent);
          });

          group('when the server starts again, and Codex comes in,', () {
            late List<List<String>> ranAfter;
            late (AgentKind, int) stands;
            late List<String> typed;

            setUpAll(() async {
              final started = before.runsOf(claude.chatId).length;
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                roles: await teamRoles(),
                models: await listing(handoverModels),
              );
              final codex = await movedAgentIn(
                after,
                claude.chatId,
                left: claude,
                session: 's662-move-codex',
                path: await newTranscript('s662-move-codex'),
              );
              await until(
                () => after.typedInto(codex.id).isNotEmpty,
                what: 'Codex\'s first message',
              );
              ranAfter = after.runsOf(claude.chatId).sublist(started);
              stands = (
                after.chatOf(claude.chatId).agentKind,
                after.agents.handoverLinesOf(claude.chatId).length,
              );
              typed = after.typedInto(codex.id);
            });

            test(
              'then the stopping server ran nothing, and the next one ran Codex once.',
              () {
                expect(
                  [ranBefore, ranAfter],
                  [
                    isEmpty,
                    [contains('codex')],
                  ],
                );
              },
            );

            test(
              'then the chat stands on Codex, with one line of the move.',
              () {
                expect(stands, (AgentKind.codex, 1));
              },
            );

            test(
              'then Codex is typed your message once, at the end of the note of the move.',
              () {
                expect(typed, [
                  allOf(
                    startsWith('You take this chat over from Claude'),
                    endsWith('\n\nLook again.'),
                  ),
                ]);
              },
            );
          });
        },
      );
    },
  );
}
