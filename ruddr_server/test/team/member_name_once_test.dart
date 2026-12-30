import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' show Archive;
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/outside_homes.dart';
import '../chats/support/chat_world.dart';
import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../chats/support/pause_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/team_support.dart';

/// A member's name belongs to one chat in its team (S256): a start or a
/// bring-in under an ended member's name takes that member's chat out of
/// the team, to Archived, with its history and session, once the new one
/// is in, so the team's strip, its units and its sends know the name as
/// the new member's alone. A team from before that holds a name twice is
/// left so once, as the server starts.
void main() {
  withServerpod(
    'A member\'s name in its team',
    (sessionBuilder, _) {
      var sessions = 0;

      /// A session id of its own for each scenario: the database is shared.
      String newSession() =>
          '5e55e540-0256-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

      /// A team world reading [homes] for the sessions from outside.
      Future<ChatWorld> worldOn(OutsideHomes homes) => teamWorld(
        sessionBuilder,
        outside: OutsideSessions(
          homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
        ),
      );

      /// The members on chat [coordinatorChatId]'s row in [list], as its
      /// team's strip draws them: each one's chat and name.
      List<(int, String)> membersOn(ChatList list, int coordinatorChatId) => [
        for (final member
            in list.rowOf(coordinatorChatId)?.members ?? const <TeamMember>[])
          (member.chatId, member.name),
      ];

      /// Whether chat [chatId]'s agent is in: in the fleet, live.
      bool inNow(ChatWorld world, int chatId) =>
          world.agents.agentOf(chatId)?.live ?? false;

      /// Waits until chat [chatId]'s row in [list] is out of its team: the
      /// last of what its leaving does, after its archive.
      Future<void> untilOutOfTeam(ChatList list, int chatId) => until(
        () => switch (list.rowOf(chatId)) {
          final row? => row.coordinatorChatId == null,
          null => false,
        },
        what: 'chat $chatId out of its team',
      );

      /// Starts [name], a member of [coordinator]'s team in the implementer
      /// role, on [session], whose turn [task] its agent answers [reply],
      /// idle since; returns its chat.
      Future<int> idleMemberIn(
        PauseWorld world,
        AgentView coordinator, {
        required String name,
        required String session,
        required String task,
        required String reply,
      }) async {
        final started = (await world.team.startMember(
          tokenOf(world.core, coordinator.chatId),
          role: 'implementer',
          name: name,
          task: task,
        )).chatId;
        await until(() => world.agentOf(started) != null);
        final agent = world.agentOf(started)!;
        await world.status(agent.id, 'idle');
        await until(() => world.agents.waitingCount(started) == 0);
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await writeLines(path, []);
        await world.labelSession(agent.id, sessionId: session, path: path);
        final ended = DateTime.now().toUtc();
        await appendLines(path, [
          claudePrompt('task-$session', task, ended),
          claudeReply('reply-$session', reply, ended, tokens: 40000),
          claudeTurnEnd('end-$session', ended),
        ]);
        await rowRead(
          world.list,
          started,
          (row) => row.lastTurnEndedAt == ended,
        );
        return started;
      }

      /// [idleMemberIn]'s member, its agent then ended, as hc tells a
      /// terminal gone; returns its chat.
      Future<int> endedMemberIn(
        PauseWorld world,
        AgentView coordinator, {
        required String name,
        required String session,
        required String task,
        required String reply,
      }) async {
        final chatId = await idleMemberIn(
          world,
          coordinator,
          name: name,
          session: session,
          task: task,
          reply: reply,
        );
        await world.agents.gateway.kill(world.agentOf(chatId)!.id);
        await until(() => world.stateOf(chatId).endedAt != null);
        return chatId;
      }

      /// [coordinator]'s team as a server before S256 left it: its member
      /// [name] ended, and a later one running under [name] too, started
      /// apart and named so after, as that server let a start take an
      /// ended member's name. Returns the two.
      Future<({Teammate ended, Teammate running})> heldTwiceIn(
        ChatWorld world,
        Teammate coordinator, {
        required String name,
      }) async {
        final ended = await startIn(
          world,
          coordinator,
          'implementer',
          name: name,
        );
        await endIn(world, ended);
        final running = await startIn(
          world,
          coordinator,
          'implementer',
          name: '$name-next',
        );
        await world.withSession(
          (db) => Chat.db.updateRow(
            db,
            world.agents.chat(running.chatId)!.copyWith(memberName: name),
            columns: (t) => [t.memberName],
          ),
        );
        return (ended: ended, running: running);
      }

      group(
        'Given a coordinator whose member "parser" has ended, its turn "Fix the parser" answered "Fixed.",',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late int ended;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              roles: await teamRoles(),
            );
            coordinator = await world.launch();
            ended = await endedMemberIn(
              world,
              coordinator,
              name: 'parser',
              session: newSession(),
              task: 'Fix the parser',
              reply: 'Fixed.',
            );
          });

          group('when it starts another member named "parser",', () {
            late int started;
            late Chat endedChat;
            late ChatListRow? endedRow;
            late List<(ChatItemKind, String?)> history;
            late List<(int, String)> members;

            setUpAll(() async {
              started = (await world.team.startMember(
                tokenOf(world.core, coordinator.chatId),
                role: 'implementer',
                task: 'Fix the parser again',
                name: 'parser',
              )).chatId;
              await untilOutOfTeam(world.list, ended);
              endedChat = world.agents.chat(ended)!;
              endedRow = world.list.rowOf(ended);
              history = [
                for (final item in (await world.streams.page(ended)).items)
                  if (item.kind == ChatItemKind.userText ||
                      item.kind == ChatItemKind.assistantText)
                    (item.kind, item.text),
              ];
              members = membersOn(world.list, coordinator.chatId);
            });

            test('then the ended chat leaves the team for Archived.', () {
              expect(
                (
                  endedChat.coordinatorChatId,
                  endedChat.memberName,
                  endedRow?.archivedAt != null,
                ),
                (null, null, true),
              );
            });

            test('then its history still reads its turn.', () {
              expect(history, [
                (ChatItemKind.userText, 'Fix the parser'),
                (ChatItemKind.assistantText, 'Fixed.'),
              ]);
            });

            test(
              'then the coordinator\'s row lists parser once, as the new member: the strip\'s row, with its units, is that one\'s alone.',
              () {
                expect(members, [(started, 'parser')]);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose member "parser" ended on a session of its own, and left the team for Archived as another "parser" started,',
        () {
          late PauseWorld world;
          late int ended;
          late String session;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              roles: await teamRoles(),
            );
            final coordinator = await world.launch();
            session = newSession();
            ended = await endedMemberIn(
              world,
              coordinator,
              name: 'parser',
              session: session,
              task: 'Fix the parser',
              reply: 'Fixed.',
            );
            await world.team.startMember(
              tokenOf(world.core, coordinator.chatId),
              role: 'implementer',
              task: 'Fix the parser again',
              name: 'parser',
            );
            await untilOutOfTeam(world.list, ended);
          });

          group('when you reopen the ended chat from Archived,', () {
            late List<String> run;
            late Chat chat;
            late ChatListRow? row;

            setUpAll(() async {
              await world.pauses.reopen(ended);
              run = world.runsOf(ended).last;
              chat = world.agents.chat(ended)!;
              row = world.list.rowOf(ended);
            });

            test('then it resumes its own session.', () {
              expect(run, containsAllInOrder(['--resume', session]));
            });

            test(
              'then it comes back as a chat of its own, archived and paused no more.',
              () {
                expect(
                  (
                    chat.coordinatorChatId,
                    chat.memberName,
                    row?.archivedAt,
                    row?.pausedAt,
                  ),
                  (null, null, null, null),
                );
              },
            );
          });
        },
      );

      group('Given a coordinator whose member "parser" runs,', () {
        late ChatWorld world;
        late Teammate coordinator;
        late Teammate running;

        setUpAll(() async {
          world = await teamWorld(sessionBuilder);
          coordinator = await coordinatorIn(world);
          running = await startIn(
            world,
            coordinator,
            'implementer',
            name: 'parser',
          );
        });

        group('when it starts another member named "parser",', () {
          late Object? refusal;
          late List<(int, String)> members;

          setUpAll(() async {
            refusal = await failureOf(
              () => world.team.start(
                coordinator.token,
                role: 'implementer',
                task: 'Fix the parser again',
                name: 'parser',
              ),
            );
            members = membersOn(world.list, coordinator.chatId);
          });

          test('then it is refused, as a name taken in its team.', () {
            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                'parser is taken in your team: name another',
              ),
            );
          });

          test('then the one that runs stays in its team, the name\'s.', () {
            expect(members, [(running.chatId, 'parser')]);
          });
        });
      });

      group(
        'Given a coordinator whose member "server-implementer" has ended, and a Claude session of the folder "server-work" that runs nowhere,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late Teammate ended;
          late String session;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            world = await worldOn(homes);
            coordinator = await coordinatorIn(world);
            ended = await startIn(
              world,
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await endIn(world, ended);
            session = newSession();
            await homes.claudeSession(
              session,
              cwd: await homes.folder('server-work'),
              firstMessage: 'Build the server',
            );
          });

          group(
            'when it brings the session in as "server-implementer", in the role "implementer",',
            () {
              late int brought;
              late Chat endedChat;
              late ChatListRow? endedRow;
              late List<(int, String)> members;

              setUpAll(() async {
                brought = (await world.team.bringInMember(
                  coordinator.token,
                  role: 'implementer',
                  name: 'server-implementer',
                  session: session,
                  kind: AgentKind.claude,
                )).chatId;
                await untilOutOfTeam(world.list, ended.chatId);
                endedChat = world.agents.chat(ended.chatId)!;
                endedRow = world.list.rowOf(ended.chatId);
                members = membersOn(world.list, coordinator.chatId);
              });

              test('then the ended chat leaves the team for Archived.', () {
                expect(
                  (
                    endedChat.coordinatorChatId,
                    endedChat.memberName,
                    endedRow?.archivedAt != null,
                  ),
                  (null, null, true),
                );
              });

              test(
                'then the coordinator\'s row lists server-implementer once, as the session brought in.',
                () {
                  expect(members, [(brought, 'server-implementer')]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose member "server-implementer" has ended, and a Claude session of the folder "server-work" that runs nowhere, named "server-implementer",',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late Teammate ended;
          late String folder;
          late String session;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            world = await worldOn(homes);
            coordinator = await coordinatorIn(world);
            ended = await startIn(
              world,
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await endIn(world, ended);
            folder = await homes.folder('server-work');
            session = newSession();
            await homes.claudeSession(
              session,
              cwd: folder,
              firstMessage: 'Build the server',
            );
          });

          group(
            'when you drop the session onto the coordinator, and it comes in,',
            () {
              late int brought;
              late Chat broughtChat;
              late bool broughtIn;
              late Chat endedChat;
              late ChatListRow? endedRow;
              late List<(int, String)> members;

              setUpAll(() async {
                brought = (await world.team.bringInDropped(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: folder,
                    session: session,
                    name: 'server-implementer',
                    coordinatorChatId: coordinator.chatId,
                  ),
                )).chatId;
                await until(
                  () => inNow(world, brought),
                  what: 'the session in',
                );
                await untilOutOfTeam(world.list, ended.chatId);
                broughtChat = world.agents.chat(brought)!;
                broughtIn = inNow(world, brought);
                endedChat = world.agents.chat(ended.chatId)!;
                endedRow = world.list.rowOf(ended.chatId);
                members = membersOn(world.list, coordinator.chatId);
              });

              test(
                'then the session is in, as the coordinator\'s member server-implementer.',
                () {
                  expect(
                    (
                      broughtIn,
                      broughtChat.coordinatorChatId,
                      broughtChat.memberName,
                    ),
                    (true, coordinator.chatId, 'server-implementer'),
                  );
                },
              );

              test('then the ended chat leaves the team for Archived.', () {
                expect(
                  (
                    endedChat.coordinatorChatId,
                    endedChat.memberName,
                    endedRow?.archivedAt != null,
                  ),
                  (null, null, true),
                );
              });

              test(
                'then the coordinator\'s row lists server-implementer once, as the session brought in.',
                () {
                  expect(members, [(brought, 'server-implementer')]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose member "server-implementer" has ended, a Claude session of the folder "server-work" that runs nowhere, named "server-implementer", and an hc that refuses its launch once the drop has answered,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late Teammate ended;
          late String folder;
          late String session;
          late Completer<void> answered;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            world = await worldOn(homes);
            coordinator = await coordinatorIn(world);
            ended = await startIn(
              world,
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await endIn(world, ended);
            folder = await homes.folder('server-work');
            session = newSession();
            await homes.claudeSession(
              session,
              cwd: folder,
              firstMessage: 'Build the server',
            );
            answered = Completer<void>();
            final normal = world.core.onCall;
            world.core.onCall = (method, params) async {
              if (method != 'terminal.run') return normal(method, params);
              await answered.future;
              throw FakeHcError('spawn_failed', 'could not start Claude');
            };
          });

          group('when you drop the session onto the coordinator,', () {
            late Chat endedChat;
            late ChatListRow? endedRow;
            late List<(int, String)> members;

            setUpAll(() async {
              final BringInStart started;
              try {
                started = await world.team.bringInDropped(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: folder,
                    session: session,
                    name: 'server-implementer',
                    coordinatorChatId: coordinator.chatId,
                  ),
                );
              } finally {
                answered.complete();
              }
              await until(
                () => world.agents.chat(started.chatId) == null,
                what: 'the chat that never came in gone',
              );
              endedChat = world.agents.chat(ended.chatId)!;
              endedRow = world.list.rowOf(ended.chatId);
              members = membersOn(world.list, coordinator.chatId);
            });

            test(
              'then the ended member stays in its team, not archived.',
              () {
                expect(
                  (
                    endedChat.coordinatorChatId,
                    endedChat.memberName,
                    endedRow?.archivedAt,
                  ),
                  (coordinator.chatId, 'server-implementer', null),
                );
              },
            );

            test(
              'then the coordinator\'s row lists server-implementer once, as the ended member.',
              () {
                expect(members, [(ended.chatId, 'server-implementer')]);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose member "parser" has ended, a Claude session of the folder "parser-work" that runs nowhere, named "parser", and an hc that loses the answer to its launch,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late Teammate ended;
          late String folder;
          late String session;
          late Completer<Map<String, Object?>> asked;
          late Object? Function(String, Map<String, Object?>) normal;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            world = await teamWorld(
              sessionBuilder,
              outside: homes.sessions,
              runTimeout: const Duration(milliseconds: 500),
            );
            coordinator = await coordinatorIn(world);
            ended = await startIn(
              world,
              coordinator,
              'implementer',
              name: 'parser',
            );
            await endIn(world, ended);
            folder = await homes.folder('parser-work');
            session = newSession();
            await homes.claudeSession(session, cwd: folder);
            asked = Completer<Map<String, Object?>>();
            normal = world.core.onCall;
            world.core.onCall = (method, params) {
              if (method != 'terminal.run') return normal(method, params);
              asked.complete(Map.of(params));
              return FakeHcCore.noReply;
            };
          });

          group(
            'when you drop the session onto the coordinator, and hc later tells its terminal up,',
            () {
              late int brought;
              late Chat endedChat;
              late ChatListRow? endedRow;
              late List<(int, String)> members;

              setUpAll(() async {
                brought = (await world.team.bringInDropped(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: folder,
                    session: session,
                    name: 'parser',
                    coordinatorChatId: coordinator.chatId,
                  ),
                )).chatId;
                final params = await untilDone(
                  asked.future,
                  'hc asked to run it',
                );
                await until(
                  () => world.agents.rowOf(brought)?.launchUnanswered ?? false,
                  what: 'its launch unanswered',
                );
                world.core.onCall = normal;
                // hc runs it after all, and tells its terminal.
                await Future<Object?>.value(normal('terminal.run', params));
                await untilOutOfTeam(world.list, ended.chatId);
                endedChat = world.agents.chat(ended.chatId)!;
                endedRow = world.list.rowOf(ended.chatId);
                members = membersOn(world.list, coordinator.chatId);
              });

              test('then the ended chat leaves the team for Archived.', () {
                expect(
                  (
                    endedChat.coordinatorChatId,
                    endedChat.memberName,
                    endedRow?.archivedAt != null,
                  ),
                  (null, null, true),
                );
              });

              test(
                'then the coordinator\'s row lists parser once, as the session brought in.',
                () {
                  expect(members, [(brought, 'parser')]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose member "parser" has ended, and a Claude session of the folder "parser-work", named "parser", dropped onto it while it runs elsewhere in a turn, so it waits for that turn,',
        () {
          late ChatWorld before;
          late OutsideHomes homes;
          late Teammate coordinator;
          late Teammate ended;
          late int waiting;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            before = await teamWorld(sessionBuilder, outside: homes.sessions);
            coordinator = await coordinatorIn(before);
            ended = await startIn(
              before,
              coordinator,
              'implementer',
              name: 'parser',
            );
            await endIn(before, ended);
            final session = newSession();
            final folder = await homes.folder('parser-work');
            await homes.claudeSession(session, cwd: folder);
            final process = await OutsideProcess.start();
            await homes.record(
              process.pid,
              sessionId: session,
              procStart: process.procStart,
              status: 'busy',
            );
            waiting = (await before.team.bringInDropped(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
                name: 'parser',
                coordinatorChatId: coordinator.chatId,
              ),
            )).chatId;
            await until(
              () => before.list.rowOf(waiting)?.comingIn == ComingIn.afterTurn,
              what: 'the drop waiting for the turn',
            );
            await before.close();
          });

          group('when the server starts again during that turn,', () {
            late ComingIn? comingIn;
            late Chat endedChat;
            late ChatListRow? endedRow;

            setUpAll(() async {
              final after = await ChatWorld.start(
                sessionBuilder,
                core: before.core,
                terminals: before.terminals,
                outside: homes.sessions,
                roles: await teamRoles(),
                sessionPoll: const Duration(milliseconds: 20),
              );
              await after.namesSettled;
              await until(
                () =>
                    after.list.rowOf(waiting)?.comingIn == ComingIn.afterTurn &&
                    after.agents.bringLine(waiting) != null,
                what: 'the drop taken up, waiting for the turn',
              );
              comingIn = after.list.rowOf(waiting)?.comingIn;
              endedChat = after.agents.chat(ended.chatId)!;
              endedRow = after.list.rowOf(ended.chatId);
            });

            test(
              'then the ended parser stays in its team, not archived, while the drop waits.',
              () {
                expect(
                  (
                    comingIn,
                    endedChat.coordinatorChatId,
                    endedChat.memberName,
                    endedRow?.archivedAt,
                  ),
                  (
                    ComingIn.afterTurn,
                    coordinator.chatId,
                    'parser',
                    null,
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose member "server-implementer" has ended, a Claude session of the folder "server-work" that runs nowhere, named "server-implementer", and an agent that finds no conversation for it on its next resume, and exits,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late Teammate ended;
          late String folder;
          late String session;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            world = await worldOn(homes);
            coordinator = await coordinatorIn(world);
            ended = await startIn(
              world,
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await endIn(world, ended);
            folder = await homes.folder('server-work');
            session = newSession();
            await homes.claudeSession(
              session,
              cwd: folder,
              firstMessage: 'Build the server',
            );
            world.terminals
              ..nextLoads = false
              ..onRun = (terminal) {
                world.terminals.screens[terminal] =
                    'No conversation found with session ID: $session\n\n';
                world.terminals.exit(terminal);
              };
          });

          group(
            'when you drop the session onto the coordinator, and hc runs its agent, which loads nothing,',
            () {
              late Chat endedChat;
              late ChatListRow? endedRow;

              setUpAll(() async {
                final brought = (await world.team.bringInDropped(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: folder,
                    session: session,
                    name: 'server-implementer',
                    coordinatorChatId: coordinator.chatId,
                  ),
                )).chatId;
                await until(
                  () => world.list.rowOf(brought)?.stopped != null,
                  what: 'the chat whose session never loaded stopped',
                );
                await untilOutOfTeam(world.list, ended.chatId);
                endedChat = world.agents.chat(ended.chatId)!;
                endedRow = world.list.rowOf(ended.chatId);
              });

              test(
                'then the ended member gives its name up, archived, as to any that starts under it.',
                () {
                  expect(
                    (
                      endedChat.coordinatorChatId,
                      endedChat.memberName,
                      endedRow?.archivedAt != null,
                    ),
                    (null, null, true),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose member "parser" has ended, and a Claude session of the folder "parser-work", named "parser", dropped onto it while it ran elsewhere in a turn, whose launch hc refused once that turn ended, so it ended without joining,',
        () {
          late ChatWorld before;
          late OutsideHomes homes;
          late Teammate coordinator;
          late Teammate ended;
          late int failed;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            before = await teamWorld(sessionBuilder, outside: homes.sessions);
            coordinator = await coordinatorIn(before);
            ended = await startIn(
              before,
              coordinator,
              'implementer',
              name: 'parser',
            );
            await endIn(before, ended);
            final session = newSession();
            final folder = await homes.folder('parser-work');
            await homes.claudeSession(session, cwd: folder);
            final process = await OutsideProcess.start();
            await homes.record(
              process.pid,
              sessionId: session,
              procStart: process.procStart,
              status: 'busy',
            );
            before.terminals.refuseRun = 'spawn_failed';
            failed = (await before.team.bringInDropped(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
                name: 'parser',
                coordinatorChatId: coordinator.chatId,
              ),
            )).chatId;
            await until(
              () => before.list.rowOf(failed)?.comingIn == ComingIn.afterTurn,
              what: 'the drop waiting for the turn',
            );
            await homes.record(
              process.pid,
              sessionId: session,
              procStart: process.procStart,
            );
            await until(
              () =>
                  before.agents.rowOf(failed)?.endedAt != null &&
                  before.agents.bringLine(failed) != null,
              what: 'the drop ended, refused',
            );
            before.terminals.refuseRun = null;
            await before.close();
          });

          group('when the server starts again,', () {
            late bool failedRan;
            late Chat endedChat;
            late ChatListRow? endedRow;

            setUpAll(() async {
              final after = await ChatWorld.start(
                sessionBuilder,
                core: before.core,
                terminals: before.terminals,
                outside: homes.sessions,
                roles: await teamRoles(),
                sessionPoll: const Duration(milliseconds: 20),
              );
              await after.namesSettled;
              await after.list.ready;
              failedRan = after.agents.recordOf(failed)?.latestTerminal != null;
              endedChat = after.agents.chat(ended.chatId)!;
              endedRow = after.list.rowOf(ended.chatId);
            });

            test('then the failed drop still has no terminal of its own.', () {
              expect(failedRan, isFalse);
            });

            test(
              'then the ended parser stays in its team, not archived.',
              () {
                expect(
                  (
                    endedChat.coordinatorChatId,
                    endedChat.memberName,
                    endedRow?.archivedAt,
                  ),
                  (coordinator.chatId, 'parser', null),
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose member "parser" ended, and whose later member under "parser" too is paused, its terminal gone from hc, as a server before S256 left them,',
        () {
          late PauseWorld before;
          late AgentView coordinator;
          late int ended;
          late int paused;

          setUpAll(() async {
            before = await PauseWorld.start(
              sessionBuilder,
              roles: await teamRoles(),
            );
            coordinator = await before.launch();
            ended = await endedMemberIn(
              before,
              coordinator,
              name: 'parser',
              session: newSession(),
              task: 'Fix the parser',
              reply: 'Fixed.',
            );
            // Started apart, then named as the one that ended, as a server
            // before S256 let a start take an ended member's name.
            paused = await idleMemberIn(
              before,
              coordinator,
              name: 'parser-next',
              session: newSession(),
              task: 'Fix the parser again',
              reply: 'Fixed again.',
            );
            await Chat.db.updateRow(
              sessionBuilder.build(),
              before.agents.chat(paused)!.copyWith(memberName: 'parser'),
              columns: (t) => [t.memberName],
            );
            await before.pauses.begin(paused);
            await until(
              () => before.stateOf(paused).pausedAt != null,
              what: 'the later parser paused',
            );
            await before.close();
          });

          group('when the server starts again,', () {
            late String? pausedAddress;
            late Chat endedChat;
            late ChatListRow? endedRow;
            late List<(int, String)> members;

            setUpAll(() async {
              final after = await ChatWorld.start(
                sessionBuilder,
                core: before.core,
                terminals: before.terminals,
                roles: await teamRoles(),
              );
              await after.namesSettled;
              await until(() => after.list.rowOf(coordinator.chatId) != null);
              pausedAddress = after.agents.rowOf(paused)?.hcAddress;
              endedChat = after.agents.chat(ended)!;
              endedRow = after.list.rowOf(ended);
              members = membersOn(after.list, coordinator.chatId);
            });

            test(
              'then the ended parser leaves its team for Archived, the paused one having no terminal in hc.',
              () {
                expect(
                  (
                    pausedAddress,
                    endedChat.coordinatorChatId,
                    endedChat.memberName,
                    endedRow?.archivedAt != null,
                  ),
                  (null, null, null, true),
                );
              },
            );

            test(
              'then the coordinator\'s row lists parser once, as the paused one.',
              () {
                expect(members, [(paused, 'parser')]);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose member "parser" ended and whose later member runs as "parser" too, as a server before S256 left them, and a second coordinator whose member "lint" ended, the one of its name,',
        () {
          late ChatWorld before;
          late Teammate coordinator;
          late Teammate ended;
          late Teammate running;
          late Teammate second;
          late Teammate lint;

          setUpAll(() async {
            before = await teamWorld(sessionBuilder);
            coordinator = await coordinatorIn(before);
            (:ended, :running) = await heldTwiceIn(
              before,
              coordinator,
              name: 'parser',
            );
            second = await coordinatorIn(before);
            lint = await startIn(before, second, 'implementer', name: 'lint');
            await endIn(before, lint);
            await before.close();
          });

          group('when the server starts again,', () {
            late Chat endedChat;
            late ChatListRow? endedRow;
            late List<(int, String)> members;
            late Chat lintChat;
            late ChatListRow? lintRow;

            setUpAll(() async {
              final after = await ChatWorld.start(
                sessionBuilder,
                core: before.core,
                terminals: before.terminals,
                roles: await teamRoles(),
              );
              await after.namesSettled;
              await until(() => after.list.rowOf(coordinator.chatId) != null);
              endedChat = after.agents.chat(ended.chatId)!;
              endedRow = after.list.rowOf(ended.chatId);
              members = membersOn(after.list, coordinator.chatId);
              lintChat = after.agents.chat(lint.chatId)!;
              lintRow = after.list.rowOf(lint.chatId);
            });

            test('then the ended parser leaves its team for Archived.', () {
              expect(
                (
                  endedChat.coordinatorChatId,
                  endedChat.memberName,
                  endedRow?.archivedAt != null,
                ),
                (null, null, true),
              );
            });

            test(
              'then the coordinator\'s row lists parser once, as the one that runs.',
              () {
                expect(members, [(running.chatId, 'parser')]);
              },
            );

            test(
              'then the second coordinator\'s ended lint stays in its team, not archived.',
              () {
                expect(
                  (
                    lintChat.coordinatorChatId,
                    lintChat.memberName,
                    lintRow?.archivedAt,
                  ),
                  (second.chatId, 'lint', null),
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose member "parser" ended and whose later member runs as "parser" too, as a server before S256 left them, and hc down,',
        () {
          late ChatWorld before;
          late Teammate coordinator;
          late Teammate ended;
          late Teammate running;

          setUpAll(() async {
            before = await teamWorld(sessionBuilder);
            coordinator = await coordinatorIn(before);
            (:ended, :running) = await heldTwiceIn(
              before,
              coordinator,
              name: 'parser',
            );
            await before.close();
            await before.core.down();
          });

          group(
            'when the server starts again, and hc comes back after its first try failed,',
            () {
              late bool firstTry;
              late Chat endedChat;
              late ChatListRow? endedRow;
              late List<(int, String)> members;

              setUpAll(() async {
                final after = await ChatWorld.start(
                  sessionBuilder,
                  core: before.core,
                  terminals: before.terminals,
                  roles: await teamRoles(),
                  waitsForHc: false,
                );
                firstTry = await after.agents.gateway.firstTry;
                await before.core.listen();
                await after.namesSettled;
                await until(
                  () => after.list.rowOf(coordinator.chatId) != null,
                );
                endedChat = after.agents.chat(ended.chatId)!;
                endedRow = after.list.rowOf(ended.chatId);
                members = membersOn(after.list, coordinator.chatId);
              });

              test(
                'then the ended parser leaves its team for Archived, its first try having failed.',
                () {
                  expect(
                    (
                      firstTry,
                      endedChat.coordinatorChatId,
                      endedChat.memberName,
                      endedRow?.archivedAt != null,
                    ),
                    (false, null, null, true),
                  );
                },
              );

              test(
                'then the coordinator\'s row lists parser once, as the one that runs.',
                () {
                  expect(members, [(running.chatId, 'parser')]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose member "parser" ended and whose later member runs as "parser" too, the ended one archived but still in the team, as a stop between its archive and its leaving left it,',
        () {
          late ChatWorld before;
          late Teammate coordinator;
          late Teammate ended;
          late Teammate running;

          setUpAll(() async {
            before = await teamWorld(sessionBuilder);
            coordinator = await coordinatorIn(before);
            (:ended, :running) = await heldTwiceIn(
              before,
              coordinator,
              name: 'parser',
            );
            await before.agents.ask(ended.chatId, const Archive());
            await before.close();
          });

          group('when the server starts again,', () {
            late Chat endedChat;
            late ChatListRow? endedRow;
            late List<(int, String)> members;

            setUpAll(() async {
              final after = await ChatWorld.start(
                sessionBuilder,
                core: before.core,
                terminals: before.terminals,
                roles: await teamRoles(),
              );
              await after.namesSettled;
              await until(() => after.list.rowOf(coordinator.chatId) != null);
              endedChat = after.agents.chat(ended.chatId)!;
              endedRow = after.list.rowOf(ended.chatId);
              members = membersOn(after.list, coordinator.chatId);
            });

            test(
              'then the ended parser leaves its team, archived still.',
              () {
                expect(
                  (
                    endedChat.coordinatorChatId,
                    endedChat.memberName,
                    endedRow?.archivedAt != null,
                  ),
                  (null, null, true),
                );
              },
            );

            test(
              'then the coordinator\'s row lists parser once, as the one that runs.',
              () {
                expect(members, [(running.chatId, 'parser')]);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
