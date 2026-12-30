import 'dart:io';

import 'package:hc_client/testing.dart' show FakeHcError;
import 'package:ruddr_server/src/codex/codex_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/brought_in.dart';
import 'support/outside_homes.dart';

/// A session you bring in is judged as any start is, by what hc tells of its
/// agent, never by how long it takes to load (SPEC §8.5; S677, S693): its
/// chat stands from hc's answer, says it starts till the session is in, and
/// keeps the session whatever becomes of its agent.
void main() {
  withServerpod(
    'A session slow to come in',
    (sessionBuilder, _) {
      var sessions = 0;

      /// A session id of its own for each scenario: the database is shared.
      String newSession() =>
          '5e55e693-0000-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

      /// What was typed into [chatId]'s agents in [world], in order.
      List<Object?> typedInto(ChatWorld world, int chatId) => [
        for (final (method, params) in world.core.calls)
          if (method == 'terminal.send' &&
              (world.terminals.records[params['terminal']]?['labels']
                      as Map?)?['ruddr.chat'] ==
                  '$chatId')
            params['text'],
      ];

      group(
        'Given a Claude session brought in at 9:00, idle to hc and yet to load,',
        () {
          late DateTime now;
          late ChatWorld world;
          late BringInResult brought;
          late int chatId;

          setUp(() async {
            now = DateTime.utc(2026, 12, 24, 9);
            final homes = await OutsideHomes.create();
            final folder = await homes.folder('slow-claude');
            final session = newSession();
            await homes.claudeSession(session, cwd: folder);
            await homes.claudeRuns(session);
            world = await ChatWorld.start(
              sessionBuilder,
              outside: homes.sessions,
              now: () => now,
            );
            world.terminals
              ..nextLoads = false
              ..onRun = (terminal) => world.terminals.status(terminal, 'idle');
            brought = await world.agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
                stop: true,
              ),
            );
            chatId = brought.agent.chatId;
          });

          group('when 90 s pass,', () {
            late ChatListRow row;

            setUp(() {
              now = now.add(const Duration(seconds: 90));
              row = world.list.rowOf(chatId)!;
            });

            test('then its chat starts since 9:00, given 5 minutes.', () {
              expect(
                (row.startingSince, row.startLimitSeconds),
                (DateTime.utc(2026, 12, 24, 9), 300),
              );
            });

            test('then its chat neither rests nor stopped.', () {
              expect((row.status, row.stopped), (null, null));
            });
          });

          test('when 90 s pass and its session loads, '
              'then its chat rests, its start over.', () async {
            now = now.add(const Duration(seconds: 90));
            world.terminals.loadLate(brought.agent.id);
            await until(
              () => world.list.rowOf(chatId)?.startingSince == null,
              what: 'its start over',
            );

            final row = world.list.rowOf(chatId)!;

            expect(
              (row.status?.state, row.startingSince, row.stopped),
              (AgentState.idle, null, null),
            );
          });

          group('when you send it "Go on.",', () {
            setUp(() async {
              await world.agents.sendToChat(chatId, 'Go on.');
            });

            test('then nothing is typed into its agent.', () {
              expect(typedInto(world, chatId), isEmpty);
            });

            test('then it waits in its chat.', () {
              expect(
                [for (final it in world.agents.heldOf(chatId)) it.text],
                ['Go on.'],
              );
            });
          });

          group('when another agent sends it "Go on.",', () {
            setUp(() async {
              await world.agents.sendToChat(chatId, 'Go on.', caller: 'other');
            });

            test('then nothing is typed into its agent.', () {
              expect(typedInto(world, chatId), isEmpty);
            });

            test('then it waits in its chat.', () {
              expect(
                [for (final it in world.agents.heldOf(chatId)) it.text],
                ['Go on.'],
              );
            });
          });

          test('when you send it "Go on." and its session loads, '
              'then its agent gets "Go on.".', () async {
            await world.agents.sendToChat(chatId, 'Go on.');
            world.terminals.loadLate(brought.agent.id);
            await until(
              () => typedInto(world, chatId).isNotEmpty,
              what: 'the message typed',
            );

            expect(typedInto(world, chatId), ['Go on.']);
          });
        },
      );

      group('Given a Claude session brought in, and yet to load,', () {
        late ChatWorld world;
        late String folder;
        late String session;
        late BringInResult brought;
        late int chatId;

        setUp(() async {
          final homes = await OutsideHomes.create();
          folder = await homes.folder('ending-claude');
          session = newSession();
          await homes.claudeSession(session, cwd: folder);
          await homes.claudeRuns(session);
          world = await ChatWorld.start(
            sessionBuilder,
            outside: homes.sessions,
          );
          world.terminals.nextLoads = false;
          brought = await world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
              stop: true,
            ),
          );
          chatId = brought.agent.chatId;
        });

        group(
          'when its agent ends as it loads, saying "No conversation found",',
          () {
            setUp(() async {
              world.terminals
                ..screens[brought.agent.id] = 'No conversation found\n'
                ..exit(brought.agent.id);
              await until(
                () => world.list.rowOf(chatId)?.stopped != null,
                what: 'its stop told',
              );
            });

            test('then its chat stays, stopped as its program exited.', () {
              expect(world.list.rowOf(chatId)?.stopped, AgentStop.exited);
            });

            test('then its agent\'s words stay on its screen.', () async {
              expect(
                (await world.agents.gateway.read(brought.agent.id)).text,
                'No conversation found\n',
              );
            });

            test('then its chat holds the session still.', () async {
              expect(await world.agents.heldAmong([session]), {session});
            });
          },
        );

        test('when you send it "Go on.", '
            'and its agent ends as it loads, '
            'and you resume it, the session loading, '
            'then its agent gets "Go on.".', () async {
          await world.agents.sendToChat(chatId, 'Go on.');
          world.terminals.exit(brought.agent.id);
          await until(
            () => world.list.rowOf(chatId)?.stopped != null,
            what: 'its stop told',
          );
          world.terminals.onRun = (terminal) =>
              world.terminals.status(terminal, 'idle');
          await world.agents.resume(chatId);
          await until(
            () => typedInto(world, chatId).isNotEmpty,
            what: 'the message typed',
          );

          expect(typedInto(world, chatId), ['Go on.']);
        });
      });

      group('Given a Claude session brought in, with "Go on." sent to it, '
          'and its agent ended as it loaded,', () {
        late ChatWorld world;
        late int chatId;

        setUp(() async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('ended-claude');
          final session = newSession();
          await homes.claudeSession(session, cwd: folder);
          await homes.claudeRuns(session);
          world = await ChatWorld.start(
            sessionBuilder,
            outside: homes.sessions,
          );
          world.terminals.nextLoads = false;
          final brought = await world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
              stop: true,
            ),
          );
          chatId = brought.agent.chatId;
          await world.agents.sendToChat(chatId, 'Go on.');
          world.terminals.exit(brought.agent.id);
          await until(
            () => world.list.rowOf(chatId)?.stopped != null,
            what: 'its stop told',
          );
        });

        group(
          'when you resume it, its new agent idle to hc and yet to load,',
          () {
            setUp(() async {
              world.terminals
                ..nextLoads = false
                ..onRun = (terminal) =>
                    world.terminals.status(terminal, 'idle');
              await world.agents.resume(chatId);
            });

            test('then nothing is typed into its agent.', () {
              expect(typedInto(world, chatId), isEmpty);
            });

            test('then "Go on." waits in its chat still.', () {
              expect(
                [for (final it in world.agents.heldOf(chatId)) it.text],
                ['Go on.'],
              );
            });
          },
        );

        test(
          'when you resume it, and its new agent ends as it loads too, '
          'then "Go on." is Not sent, as its agent ended.',
          () async {
            world.terminals.nextLoads = false;
            final again = await world.agents.resume(chatId);
            world.terminals.exit(again.id);
            await until(
              () => world.agents.heldOf(chatId).any((it) => it.notSent != null),
              what: 'its message Not sent',
            );

            expect(
              [
                for (final it in world.agents.heldOf(chatId))
                  (it.text, it.notSent),
              ],
              [('Go on.', 'its agent ended')],
            );
          },
        );
      });

      group('Given a Codex session brought in, and yet to load,', () {
        late ChatWorld world;
        late int chatId;
        late String ran;

        setUp(() async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('asking-codex');
          final session = newSession();
          await homes.codexRollout(session, cwd: folder);
          world = await ChatWorld.start(
            sessionBuilder,
            outside: homes.sessions,
            sessionPoll: const Duration(milliseconds: 20),
          );
          world.terminals.nextLoads = false;
          final agent = await codexComesIn(
            world.agents,
            homes,
            LaunchRequest(
              kind: AgentKind.codex,
              cwd: folder,
              session: session,
            ),
          );
          chatId = agent.chatId;
          ran = agent.id;
        });

        test('when its agent asks whether you trust its folder, '
            'then its chat says it asks, at its own dialog.', () async {
          world.terminals.record(
            ran,
            'startup/trust',
            'blocked',
            kind: 'permission',
          );
          await until(
            () => world.list.rowOf(chatId)?.stopped != null,
            what: 'its question told',
          );

          final row = world.list.rowOf(chatId)!;

          expect(
            (row.stopped, row.status?.state),
            (AgentStop.ownDialog, AgentState.blocked),
          );
        });

        test('when its agent takes the session\'s lock, idle to hc by then, '
            'then its chat rests.', () async {
          world.terminals
            ..status(ran, 'idle')
            ..loadLate(ran);
          await until(
            () => world.list.rowOf(chatId)?.status != null,
            what: 'its agent in',
          );

          expect(world.list.rowOf(chatId)?.status?.state, AgentState.idle);
        });
      });

      group('Given a server that calls a start with no word in 1 s, '
          'and a Claude session brought in,', () {
        late ChatWorld world;
        late String session;
        late int chatId;

        setUp(() async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('hanging-claude');
          session = newSession();
          await homes.claudeSession(session, cwd: folder);
          await homes.claudeRuns(session);
          world = await ChatWorld.start(
            sessionBuilder,
            outside: homes.sessions,
            startLimit: const Duration(seconds: 1),
          );
          world.terminals
            ..nextLoads = false
            ..onRun = (terminal) => world.terminals.status(terminal, 'idle');
          chatId = (await world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
              stop: true,
            ),
          )).agent.chatId;
        });

        group('when its agent never loads it, idle to hc all the while,', () {
          setUp(() async {
            await until(
              () => world.list.rowOf(chatId)?.stopped != null,
              what: 'its start called',
            );
          });

          test('then its chat is called as any start is, with no status.', () {
            expect(world.list.rowOf(chatId)?.stopped, AgentStop.noStatus);
          });

          test('then its agent runs on.', () {
            expect(world.agents.agentOf(chatId)?.live, isTrue);
          });

          test('then its chat holds the session still.', () async {
            expect(await world.agents.heldAmong([session]), {session});
          });
        });
      });

      group('Given a Codex session brought in, idle to hc and yet to load, '
          'and "Go on." sent to it,', () {
        late ChatWorld world;
        late String lock;
        late int chatId;
        late String ran;

        setUp(() async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('taken-codex');
          final session = newSession();
          await homes.codexRollout(session, cwd: folder);
          lock = (homes.sessions.storeOf(AgentKind.codex)! as CodexSessions)
              .lockOf(session);
          world = await ChatWorld.start(
            sessionBuilder,
            outside: homes.sessions,
            sessionPoll: const Duration(milliseconds: 20),
          );
          world.terminals
            ..nextLoads = false
            // A process of its own, which holds nothing.
            ..nextPid = (await OutsideProcess.start()).pid
            ..onRun = (terminal) => world.terminals.status(terminal, 'idle');
          final agent = await codexComesIn(
            world.agents,
            homes,
            LaunchRequest(
              kind: AgentKind.codex,
              cwd: folder,
              session: session,
            ),
          );
          chatId = agent.chatId;
          ran = agent.id;
          await world.agents.sendToChat(chatId, 'Go on.');
        });

        group('when Codex Desktop takes the session first,', () {
          setUp(() async {
            await OutsideProcess.start(holding: lock);
            await until(
              () => world.list.rowOf(chatId)?.stopped != null,
              what: 'its stop told',
            );
            await until(
              () => world.agents.houseLinesOf(chatId).isNotEmpty,
              what: 'its line',
            );
          });

          test('then its agent is ended, and its chat stays, stopped.', () {
            expect(
              (
                world.terminals.records[ran]?['state'],
                world.list.rowOf(chatId)?.stopped,
              ),
              ('finished', AgentStop.exited),
            );
          });

          test('then its chat says the session is open elsewhere.', () {
            expect(
              [for (final it in world.agents.houseLinesOf(chatId)) it.text],
              [
                'The session couldn\'t be brought in. It\'s open elsewhere: close it '
                    'there first.',
              ],
            );
          });

          test('then "Go on." was never typed.', () {
            expect(typedInto(world, chatId), isEmpty);
          });

          test('then "Go on." waits in its chat.', () {
            expect(
              [for (final it in world.agents.heldOf(chatId)) it.text],
              ['Go on.'],
            );
          });
        });

        group(
          'when Codex Desktop takes the session first, and hc ends the agent but answers that it may already have completed,',
          () {
            setUp(() async {
              final answer = world.core.onCall;
              world.core.onCall = (method, params) async {
                final answered = await Future.value(answer(method, params));
                if (method == 'terminal.kill' && params['terminal'] == ran) {
                  // As hc 0.1.18 says it, its registry's write too slow.
                  throw FakeHcError(
                    'unavailable',
                    'registry persistence timed out; the operation may '
                        'already have completed',
                  );
                }
                return answered;
              };
              await OutsideProcess.start(holding: lock);
              await until(
                () => world.list.rowOf(chatId)?.stopped != null,
                what: 'its stop told',
              );
              await until(
                () => world.agents.houseLinesOf(chatId).isNotEmpty,
                what: 'its line',
              );
            });

            test('then its chat stays, stopped.', () {
              expect(world.list.rowOf(chatId)?.stopped, AgentStop.exited);
            });

            test('then its chat says the session is open elsewhere.', () {
              expect(
                [for (final it in world.agents.houseLinesOf(chatId)) it.text],
                [
                  'The session couldn\'t be brought in. It\'s open elsewhere: close it '
                      'there first.',
                ],
              );
            });
          },
        );

        test('when Codex Desktop takes the session first, '
            'and you close it there and resume the chat, '
            'then its agent gets "Go on.".', () async {
          final desktop = await OutsideProcess.start(holding: lock);
          await until(
            () => world.list.rowOf(chatId)?.stopped != null,
            what: 'its stop told',
          );
          Process.killPid(desktop.pid);
          await until(() => !desktop.running, what: 'Codex Desktop closed');
          await world.agents.resume(chatId);
          await until(
            () => typedInto(world, chatId).isNotEmpty,
            what: 'the message typed',
          );

          expect(typedInto(world, chatId), ['Go on.']);
        });
      });

      group('Given a Claude session brought in, idle to hc and yet to load, '
          'and another at rest in a process of its own,', () {
        late ChatWorld world;
        late BringInResult lead;
        late LaunchRequest member;

        setUp(() async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('slow-coordinator');
          final leading = newSession();
          final following = newSession();
          await homes.claudeSession(leading, cwd: folder);
          await homes.claudeRuns(leading);
          await homes.claudeSession(following, cwd: folder);
          await homes.claudeRuns(following);
          world = await ChatWorld.start(
            sessionBuilder,
            outside: homes.sessions,
            sessionPoll: const Duration(milliseconds: 20),
          );
          world.terminals
            ..nextLoads = false
            ..onRun = (terminal) => world.terminals.status(terminal, 'idle');
          lead = await world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: leading,
              stop: true,
            ),
          );
          member = LaunchRequest(
            kind: AgentKind.claude,
            cwd: folder,
            session: following,
            name: 'review',
            coordinatorChatId: lead.agent.chatId,
          );
        });

        test('when you drop the other onto it as its member, '
            'then the member waits for it, no agent run.', () async {
          final memberId = (await world.team.bringInDropped(member)).chatId;
          await until(
            () => world.agents.rowOf(memberId)?.comingIn != null,
            what: 'the member to wait',
          );

          expect(
            (
              world.agents.rowOf(memberId)?.comingIn,
              world.runsOf(memberId).length,
            ),
            (ComingIn.afterCoordinator, 0),
          );
        });

        test('when you drop the other onto it as its member, '
            'and the first loads its session, '
            'then the member comes in under it.', () async {
          final memberId = (await world.team.bringInDropped(member)).chatId;
          await until(
            () => world.agents.rowOf(memberId)?.comingIn != null,
            what: 'the member to wait',
          );
          world.terminals.loadLate(lead.agent.id);
          await until(
            () => world.list.rowOf(memberId)?.status != null,
            what: 'the member in',
          );

          expect(runOf(world.core, memberId)['parent'], lead.agent.id);
        });
      });

      group(
        'Given a Claude session brought in, idle to hc and yet to load, with "Go on." sent to it,',
        () {
          late OutsideHomes homes;
          late ChatWorld before;
          late BringInResult brought;
          late int chatId;

          setUp(() async {
            homes = await OutsideHomes.create();
            final folder = await homes.folder('restarted-claude');
            final session = newSession();
            await homes.claudeSession(session, cwd: folder);
            await homes.claudeRuns(session);
            before = await ChatWorld.start(
              sessionBuilder,
              outside: homes.sessions,
            );
            before.terminals
              ..nextLoads = false
              ..onRun = (terminal) => before.terminals.status(terminal, 'idle');
            brought = await before.agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
                stop: true,
              ),
            );
            chatId = brought.agent.chatId;
            await before.agents.sendToChat(chatId, 'Go on.');
          });

          group('when the server restarts,', () {
            late ChatWorld after;

            setUp(() async {
              await before.close();
              after = await ChatWorld.start(
                sessionBuilder,
                outside: homes.sessions,
                core: before.core,
                terminals: before.terminals,
              );
              await untilDone(after.agents.ready, 'the server to be ready');
            });

            test('then its chat starts still, with no stop.', () {
              final row = after.list.rowOf(chatId)!;

              expect(
                (row.startingSince != null, row.status, row.stopped),
                (true, null, null),
              );
            });

            test('then "Go on." waits in its chat still.', () {
              expect(
                [for (final it in after.agents.heldOf(chatId)) it.text],
                ['Go on.'],
              );
            });
          });

          group('when the server restarts and its session loads,', () {
            late ChatWorld after;

            setUp(() async {
              await before.close();
              after = await ChatWorld.start(
                sessionBuilder,
                outside: homes.sessions,
                core: before.core,
                terminals: before.terminals,
              );
              await untilDone(after.agents.ready, 'the server to be ready');
              after.terminals.loadLate(brought.agent.id);
              await until(
                () => typedInto(after, chatId).isNotEmpty,
                what: 'the message typed',
              );
            });

            test('then its chat rests on the agent it had.', () {
              final row = after.list.rowOf(chatId)!;

              expect(
                (row.agentId, row.status?.state, row.startingSince),
                (brought.agent.id, AgentState.idle, null),
              );
            });

            test('then its agent gets "Go on.".', () {
              expect(typedInto(after, chatId), ['Go on.']);
            });
          });
        },
      );

      group(
        'Given a Codex session brought in, idle to hc and yet to load as the server restarts,',
        () {
          late ChatWorld after;
          late AgentView agent;

          setUp(() async {
            final homes = await OutsideHomes.create();
            final folder = await homes.folder('restarted-codex');
            final session = newSession();
            await homes.codexRollout(session, cwd: folder);
            final before = await ChatWorld.start(
              sessionBuilder,
              outside: homes.sessions,
              sessionPoll: const Duration(milliseconds: 20),
            );
            before.terminals
              ..nextLoads = false
              ..onRun = (terminal) => before.terminals.status(terminal, 'idle');
            agent = await codexComesIn(
              before.agents,
              homes,
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: folder,
                session: session,
              ),
            );
            await before.close();
            after = await ChatWorld.start(
              sessionBuilder,
              outside: homes.sessions,
              core: before.core,
              terminals: before.terminals,
              sessionPoll: const Duration(milliseconds: 20),
            );
            await untilDone(after.agents.ready, 'the server to be ready');
          });

          test('when its agent takes the session\'s lock, '
              'then its chat rests.', () async {
            after.terminals.loadLate(agent.id);
            await until(
              () => after.list.rowOf(agent.chatId)?.status != null,
              what: 'its agent in',
            );

            expect(
              after.list.rowOf(agent.chatId)?.status?.state,
              AgentState.idle,
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
