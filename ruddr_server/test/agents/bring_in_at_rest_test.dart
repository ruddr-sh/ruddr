import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/brought_in.dart';
import 'support/outside_homes.dart';

/// A session that runs nowhere comes in at rest (S944; agents.md, *Bring in*):
/// its chat is there at once, as it ran, its history with it, and no agent is
/// started till something comes for it, as for any agent at rest (S783). The
/// machine's own cases are agent_machine_brought_in_at_rest_test's.
void main() {
  withServerpod(
    'A session brought in at rest',
    (sessionBuilder, _) {
      var sessions = 0;

      /// A session id of its own for each scenario: the database is shared.
      String newSession() =>
          '5e55e944-0000-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

      /// The chat services on [homes], each agent they run idle at once.
      Future<ChatWorld> worldOn(OutsideHomes homes) async {
        final world = await ChatWorld.start(
          sessionBuilder,
          outside: sessionsOf(homes),
          roles: await teamRoles(),
          sessionPoll: const Duration(milliseconds: 20),
        );
        world.terminals.onRun = (terminal) =>
            world.terminals.status(terminal, 'idle');
        return world;
      }

      /// Waits until chat [chatId]'s agent was typed something, and gives all
      /// it was (mechanics only).
      Future<List<String>> typedOnce(ChatWorld world, int chatId) async {
        List<String> typed() => switch (world.agents.agentOf(chatId)) {
          final agent? => world.typedInto(agent.id),
          null => const [],
        };
        await until(() => typed().isNotEmpty, what: 'the message typed');
        return typed();
      }

      group(
        'Given Claude\'s session "Check the build" on claude-opus-5-5 at xhigh, running nowhere,',
        () {
          late ChatWorld world;
          late LaunchRequest request;

          setUp(() async {
            final homes = await OutsideHomes.create();
            final folder = await homes.folder('at-rest-claude');
            final session = newSession();
            await homes.claudeSession(
              session,
              cwd: folder,
              firstMessage: 'Check the build',
              model: 'claude-opus-5-5',
              requestedModel: 'claude-opus-5-5',
              effort: 'xhigh',
            );
            world = await worldOn(homes);
            request = LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            );
          });

          group('when you bring it in,', () {
            late BringInStart start;
            late ChatListRow row;

            setUp(() async {
              start = await world.agents.beginBringIn(request);
              await until(
                () => world.list.rowOf(start.chatId)?.latestMessage != null,
                what: 'its row read',
              );
              row = world.list.rowOf(start.chatId)!;
            });

            test('then it\'s in, with nothing to wait for.', () {
              expect(
                (start.outcome, start.coming),
                (BringInOutcome.broughtIn, null),
              );
            });

            test('then its chat is at rest, no agent started for it.', () {
              expect(
                (row.asleep, row.comingIn, world.runsOf(start.chatId).length),
                (true, null, 0),
              );
            });

            test('then its row has its name, its model and its effort.', () {
              expect(
                (row.name, row.runsOn?.id, row.runsOn?.effort),
                ('Check the build', 'claude-opus-5-5', 'xhigh'),
              );
            });

            test('then its chat shows its history.', () async {
              expect(
                await saidIn(world, start.chatId),
                ['Check the build'],
              );
            });
          });

          test('when you bring it in and send it "Go on.", '
              'then its agent gets "Go on." in that session.', () async {
            final start = await world.agents.beginBringIn(request);
            await world.agents.sendToChat(start.chatId, 'Go on.');
            final typed = await typedOnce(world, start.chatId);

            expect(
              [
                world
                    .runsOf(start.chatId)
                    .single
                    .skipWhile((arg) => arg != '--resume')
                    .elementAt(1),
                typed,
              ],
              [
                request.session,
                ['Go on.'],
              ],
            );
          });

          test('when you bring it in and another agent sends it "Go on.", '
              'then its agent gets "Go on.".', () async {
            final start = await world.agents.beginBringIn(request);
            await world.agents.sendToChat(
              start.chatId,
              'Go on.',
              caller: 'other',
            );
            final typed = await typedOnce(world, start.chatId);

            expect(typed.single, contains('Go on.'));
          });
        },
      );

      test(
        'Given Codex\'s session "Look around", running nowhere, '
        'when you bring it in and send it "Go on.", '
        'then nothing ran till you sent it, and its agent gets "Go on.".',
        () async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('at-rest-codex');
          final session = newSession();
          await homes.codexRollout(
            session,
            cwd: folder,
            firstMessage: 'Look around',
          );
          final world = await worldOn(homes);

          final start = await world.agents.beginBringIn(
            LaunchRequest(kind: AgentKind.codex, cwd: folder, session: session),
          );
          final before = world.runsOf(start.chatId).length;
          await world.agents.sendToChat(start.chatId, 'Go on.');
          final typed = await typedOnce(world, start.chatId);

          expect(
            [before, typed.last],
            [0, contains('Go on.')],
          );
        },
      );

      test(
        'Given Grok\'s session "Count the files", running nowhere, '
        'when you bring it in and send it "Go on.", '
        'then nothing ran till you sent it, and its agent gets "Go on.".',
        () async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('at-rest-grok');
          final session = newSession();
          await homes.grokSession(
            session,
            cwd: folder,
            title: 'Count the files',
          );
          final world = await worldOn(homes);

          final start = await world.agents.beginBringIn(
            LaunchRequest(kind: AgentKind.grok, cwd: folder, session: session),
          );
          final before = world.runsOf(start.chatId).length;
          await world.agents.sendToChat(start.chatId, 'Go on.');
          final typed = await typedOnce(world, start.chatId);

          expect(
            [before, typed.last],
            [0, contains('Go on.')],
          );
        },
      );

      test(
        'Given Antigravity\'s conversation "Tidy the notes", running nowhere, '
        'when you bring it in and send it "Go on.", '
        'then nothing ran till you sent it, and its agent gets "Go on.".',
        () async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('at-rest-antigravity');
          final session = newSession();
          await homes.antigravityConversation(
            session,
            cwd: folder,
            firstMessage: 'Tidy the notes',
          );
          final world = await worldOn(homes);

          final start = await world.agents.beginBringIn(
            LaunchRequest(
              kind: AgentKind.antigravity,
              cwd: folder,
              session: session,
            ),
          );
          final before = world.runsOf(start.chatId).length;
          await world.agents.sendToChat(start.chatId, 'Go on.');
          final typed = await typedOnce(world, start.chatId);

          expect(
            [before, typed.last],
            [0, contains('Go on.')],
          );
        },
      );

      group(
        'Given Claude\'s session "Check the build" brought in at rest,',
        () {
          late OutsideHomes homes;
          late ChatWorld world;
          late String session;
          late int chatId;

          setUp(() async {
            homes = await OutsideHomes.create();
            final folder = await homes.folder('came-at-rest');
            session = newSession();
            await homes.claudeSession(
              session,
              cwd: folder,
              firstMessage: 'Check the build',
            );
            world = await worldOn(homes);
            chatId = (await world.agents.beginBringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            )).chatId;
          });

          test('when the server starts again, '
              'then it\'s at rest still, nothing started for it.', () async {
            await world.close();
            final after = await ChatWorld.start(
              sessionBuilder,
              outside: sessionsOf(homes),
              core: world.core,
              terminals: world.terminals,
            );
            await untilDone(after.list.ready, 'the rows to be ready');

            expect(
              (after.list.rowOf(chatId)?.asleep, after.runsOf(chatId).length),
              (true, 0),
            );
          });

          group(
            'when you open it in a terminal again and send its chat "Go on.",',
            () {
              late OutsideProcess there;
              late ChatItem message;

              setUp(() async {
                there = await homes.claudeRuns(session);
                await world.agents.sendToChat(chatId, 'Go on.');
                await until(
                  () => world.agents
                      .heldOf(chatId)
                      .any((item) => item.notSent != null),
                  what: 'the message Not sent',
                );
                message = world.agents.heldOf(chatId).single;
              });

              test(
                'then "Go on." is Not sent, saying where the session is.',
                () {
                  expect(
                    (message.text, message.notSent),
                    ('Go on.', 'it\'s open elsewhere: close it there first'),
                  );
                },
              );

              test(
                'then the terminal\'s runs on, and no other was started.',
                () {
                  expect(
                    (there.running, world.runsOf(chatId).length),
                    (true, 0),
                  );
                },
              );
            },
          );

          group(
            'when you send it "Go on." and its agent can\'t load the session any more,',
            () {
              setUp(() async {
                world.terminals
                  ..nextLoads = false
                  ..onRun = world.terminals.exit;
                await world.agents.sendToChat(chatId, 'Go on.');
                await until(
                  () => world.agents
                      .heldOf(chatId)
                      .any((item) => item.notSent != null),
                  what: 'the message Not sent',
                );
              });

              test('then its chat says its program exited.', () {
                expect(world.list.rowOf(chatId)?.stopped, AgentStop.exited);
              });

              test('then its chat shows its history still.', () async {
                expect(
                  await saidIn(world, chatId),
                  contains('Check the build'),
                );
              });
            },
          );

          test(
            'when you drop another onto it, one at rest in a process of its own, '
            'then that one comes in as its member, and it stays at rest.',
            () async {
              final other = newSession();
              final folder = world.agents.chat(chatId)!.cwd;
              await homes.claudeSession(other, cwd: folder);
              await homes.claudeRuns(other);

              final member = (await world.team.bringInDropped(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: other,
                  name: 'review',
                  coordinatorChatId: chatId,
                ),
              )).chatId;
              await until(
                () => world.agents.agentOf(member)?.live ?? false,
                what: 'the member\'s agent',
              );

              expect(
                (
                  world.agents.chat(member)?.coordinatorChatId,
                  world.agents.asleep(chatId),
                ),
                (chatId, true),
              );
            },
          );
        },
      );

      test(
        'Given Claude\'s session "Lead it" busy in a process of its own, brought in, and Claude\'s "Follow it" running nowhere, '
        'when you drop "Follow it" onto the first one\'s chat, '
        'then it\'s its member at once, at rest.',
        () async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('member-at-rest');
          final (lead, follow) = (newSession(), newSession());
          await homes.claudeSession(lead, cwd: folder, firstMessage: 'Lead it');
          await homes.claudeSession(
            follow,
            cwd: folder,
            firstMessage: 'Follow it',
          );
          final process = await OutsideProcess.start();
          await homes.record(
            process.pid,
            sessionId: lead,
            procStart: process.procStart,
            status: 'busy',
          );
          final world = await worldOn(homes);
          final leading = await world.agents.beginBringIn(
            LaunchRequest(kind: AgentKind.claude, cwd: folder, session: lead),
          );

          final dropped = await world.team.bringInDropped(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: follow,
              name: 'Follow it',
              coordinatorChatId: leading.chatId,
            ),
          );

          expect(
            (
              dropped.coming,
              world.agents.chat(dropped.chatId)?.coordinatorChatId,
              world.agents.asleep(dropped.chatId),
            ),
            (null, leading.chatId, true),
          );
        },
      );

      test(
        'Given Claude\'s session "Check the build" busy in a process of its own, '
        'when you bring it in, '
        'then its chat shows its history as it waits for its turn there.',
        () async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('busy-history');
          final session = newSession();
          await homes.claudeSession(
            session,
            cwd: folder,
            firstMessage: 'Check the build',
          );
          final process = await OutsideProcess.start();
          await homes.record(
            process.pid,
            sessionId: session,
            procStart: process.procStart,
            status: 'busy',
          );
          final world = await worldOn(homes);

          final start = await world.agents.beginBringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            ),
          );
          final said = await saidIn(world, start.chatId);

          expect(
            [start.coming, said],
            [
              ComingIn.afterTurn,
              ['Check the build'],
            ],
          );
        },
      );

      test(
        'Given Codex\'s session "Look around" open in another process, '
        'when you bring it in, close it there, and its agent is in, '
        'then its chat has that history once.',
        () async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('codex-history');
          final session = newSession();
          final path = await homes.codexRollout(
            session,
            cwd: folder,
            firstMessage: 'Look around',
          );
          final world = await worldOn(homes);

          final agent = await codexComesIn(
            world.agents,
            homes,
            LaunchRequest(kind: AgentKind.codex, cwd: folder, session: session),
          );
          await world.labelSession(
            agent.id,
            sessionId: session,
            path: path,
            source: 'resume',
          );
          await world.holdsTranscript(agent.chatId, path);

          expect(await saidIn(world, agent.chatId), ['Look around']);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
