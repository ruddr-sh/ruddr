import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/codex/codex_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/outside_homes.dart';

/// Bringing a found session in, the app's way (S100; agents.md, No form):
/// the call answers once the session's chat stands, with how it's coming,
/// the chat's row tells it until its agent is in, and a session that runs
/// elsewhere waits there rather than being refused. Dropped onto a chat, it
/// comes in as that chat's member. The transcripts are made up, in scratch
/// homes.
void main() {
  withServerpod('A found session brought in', (sessionBuilder, _) {
    var sessions = 0;

    /// A session id of its own for each scenario: the database is shared.
    String newSession() =>
        '5100b000-0000-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

    /// The chat services reading [homes], their projects found with git.
    Future<ChatWorld> worldOn(OutsideHomes homes) => ChatWorld.start(
      sessionBuilder,
      outside: homes.sessions,
      projects: ProjectService(
        withSession: <T>(action) => action(sessionBuilder.build()),
        environment: scratchGit,
      ),
      sessionPoll: const Duration(milliseconds: 20),
    );

    /// Whether chat [chatId]'s agent is in: in the fleet, live.
    bool inNow(ChatWorld world, int chatId) =>
        world.agents.agentOf(chatId)?.live ?? false;

    group(
      'Given Claude\'s session "Check the build", at rest in a process of its own, with hc holding the launch reply,',
      () {
        late ChatWorld world;
        late String folder;
        late String session;
        late Completer<void> reply;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          world = await worldOn(homes);
          folder = await homes.folder('check-the-build');
          session = newSession();
          await homes.claudeSession(session, cwd: folder);
          await homes.claudeRuns(session);
          reply = Completer<void>();
          final usual = world.core.onCall;
          world.core.onCall = (method, args) async {
            final result = await usual(method, args);
            if (method == 'terminal.run') await reply.future;
            return result;
          };
          addTearDown(() {
            if (!reply.isCompleted) reply.complete();
          });
        });

        group(
          'when you bring it in named "Build check" with the face "a1b2",',
          () {
            late BringInStart answer;
            late Chat chat;
            late ChatListRow row;

            setUpAll(() async {
              try {
                answer = await world.agents
                    .beginBringIn(
                      LaunchRequest(
                        kind: AgentKind.claude,
                        cwd: folder,
                        session: session,
                        name: 'Build check',
                        avatarSeed: 'a1b2',
                      ),
                    )
                    .timeout(hangAfter);
              } finally {
                reply.complete();
              }
              await until(
                () =>
                    inNow(world, answer.chatId) &&
                    switch (world.list.rowOf(answer.chatId)) {
                      final row? => row.comingIn == null,
                      null => false,
                    },
                what: 'its row in, its agent here',
              );
              chat = world.agents.chat(answer.chatId)!;
              row = world.list.rowOf(answer.chatId)!;
            });

            test(
              'then it answers before hc does that it comes in, stopping there first.',
              () {
                expect(
                  (answer.outcome, answer.coming),
                  (BringInOutcome.broughtIn, ComingIn.stopping),
                );
              },
            );

            test(
              'then its chat holds the session with the name and face you gave it, coming no longer.',
              () {
                expect(
                  (chat.sessionId, chat.name, chat.avatarSeed, row.comingIn),
                  (session, 'Build check', 'a1b2', null),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Claude\'s session "Check the build" busy in a process of its own,',
      () {
        late ChatWorld world;
        late OutsideHomes homes;
        late OutsideProcess process;
        late String folder;
        late String session;

        setUpAll(() async {
          homes = await OutsideHomes.create();
          world = await worldOn(homes);
          folder = await homes.folder('busy-elsewhere');
          session = newSession();
          await homes.claudeSession(session, cwd: folder);
          process = await OutsideProcess.start();
          await homes.record(
            process.pid,
            sessionId: session,
            procStart: process.procStart,
            status: 'busy',
          );
        });

        group('when you bring it in,', () {
          late BringInStart answer;
          late ChatListRow row;
          late bool stillRuns;

          setUpAll(() async {
            answer = await world.agents.beginBringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            );
            await until(
              () =>
                  world.list.rowOf(answer.chatId)?.comingIn ==
                  ComingIn.afterTurn,
            );
            row = world.list.rowOf(answer.chatId)!;
            stillRuns = process.running;
          });

          test('then it answers that it comes in after its turn there.', () {
            expect(
              (answer.outcome, answer.coming),
              (BringInOutcome.broughtIn, ComingIn.afterTurn),
            );
          });

          test(
            'then its chat\'s row says so, the process running on.',
            () {
              expect((row.comingIn, stillRuns), (ComingIn.afterTurn, true));
            },
          );
        });
      },
    );

    group(
      'Given Claude\'s session "Check the build" busy in a process of its own, brought in and waiting for its turn there,',
      () {
        late ChatWorld world;
        late OutsideHomes homes;
        late OutsideProcess process;
        late String session;
        late int chatId;

        setUpAll(() async {
          homes = await OutsideHomes.create();
          world = await worldOn(homes);
          final folder = await homes.folder('turn-ends');
          session = newSession();
          await homes.claudeSession(session, cwd: folder);
          process = await OutsideProcess.start();
          await homes.record(
            process.pid,
            sessionId: session,
            procStart: process.procStart,
            status: 'busy',
          );
          chatId = (await world.agents.beginBringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            ),
          )).chatId;
          await until(
            () => world.list.rowOf(chatId)?.comingIn == ComingIn.afterTurn,
          );
        });

        group('when its turn there ends,', () {
          late ChatListRow row;

          setUpAll(() async {
            await homes.record(
              process.pid,
              sessionId: session,
              procStart: process.procStart,
            );
            await until(() => inNow(world, chatId));
            await until(() => world.list.rowOf(chatId)?.comingIn == null);
            await until(() => !process.running);
            row = world.list.rowOf(chatId)!;
          });

          test('then its process there is ended.', () {
            expect(process.running, isFalse);
          });

          test('then its chat\'s agent is in, its row coming no longer.', () {
            expect(
              (inNow(world, chatId), row.comingIn),
              (true, null),
            );
          });
        });
      },
    );

    group(
      'Given Codex\'s session "Look around" open in another process, as in Codex Desktop,',
      () {
        late ChatWorld world;
        late String folder;
        late String session;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          world = await worldOn(homes);
          folder = await homes.folder('open-elsewhere');
          session = newSession();
          await homes.codexRollout(session, cwd: folder);
          await OutsideProcess.start(
            holding: (homes.sessions.storeOf(AgentKind.codex)! as CodexSessions)
                .lockOf(session),
          );
        });

        group('when you bring it in,', () {
          late BringInStart answer;
          late ComingIn? coming;
          late String? line;
          late bool inMeanwhile;

          setUpAll(() async {
            answer = await world.agents.beginBringIn(
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: folder,
                session: session,
              ),
            );
            await until(() => world.list.rowOf(answer.chatId) != null);
            // Its wait's line, or its agent in while it's open there.
            await until(
              () =>
                  world.agents.bringLine(answer.chatId) != null ||
                  world.agents.rowOf(answer.chatId)?.hcAddress != null,
            );
            coming = world.list.rowOf(answer.chatId)!.comingIn;
            line = world.agents.bringLine(answer.chatId)?.text;
            inMeanwhile = world.agents.rowOf(answer.chatId)?.hcAddress != null;
          });

          test(
            'then it answers that it comes in once you close it there, its chat\'s row saying so.',
            () {
              expect(
                (answer.coming, coming),
                (ComingIn.onceClosed, ComingIn.onceClosed),
              );
            },
          );

          test('then its chat\'s line says so, nothing launched here.', () {
            expect(
              (line, inMeanwhile),
              (
                'This session is open elsewhere: it comes in here once you '
                    'close it there',
                false,
              ),
            );
          });
        });
      },
    );

    group(
      'Given Codex\'s session "Look around" open in another process, brought in and waiting for you to close it there,',
      () {
        late ChatWorld world;
        late OutsideProcess holder;
        late int chatId;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          world = await worldOn(homes);
          final folder = await homes.folder('closed-there');
          final session = newSession();
          await homes.codexRollout(session, cwd: folder);
          holder = await OutsideProcess.start(
            holding: (homes.sessions.storeOf(AgentKind.codex)! as CodexSessions)
                .lockOf(session),
          );
          chatId = (await world.agents.beginBringIn(
            LaunchRequest(kind: AgentKind.codex, cwd: folder, session: session),
          )).chatId;
          await until(
            () => world.list.rowOf(chatId)?.comingIn == ComingIn.onceClosed,
          );
        });

        test(
          'when you close it there, '
          'then its chat\'s agent comes in, its row coming no longer.',
          () async {
            Process.killPid(holder.pid);
            await until(() => inNow(world, chatId));
            await until(() => world.list.rowOf(chatId)?.comingIn == null);

            expect(world.list.rowOf(chatId)!.comingIn, isNull);
          },
        );
      },
    );

    group(
      'Given a chat in the repository app, and Claude\'s session "Review the pages" in app\'s worktree "review", at rest in a process of its own,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late String worktree;
        late String session;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          world = await worldOn(homes);
          final app = await gitRepository(name: 'app');
          coordinator = await coordinatorIn(world, cwd: app);
          worktree = await Worktrees(
            environment: scratchGit,
          ).add(app, 'review');
          session = newSession();
          await homes.claudeSession(
            session,
            cwd: worktree,
            firstMessage: 'Review the pages',
          );
          await homes.claudeRuns(session);
        });

        group('when you drop it onto that chat,', () {
          late BringInStart answer;
          late Chat member;
          late Map<String, Object?> run;

          setUpAll(() async {
            answer = await world.team.bringInDropped(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: worktree,
                session: session,
                name: 'Review the pages',
                coordinatorChatId: coordinator.chatId,
              ),
            );
            await until(() => inNow(world, answer.chatId));
            member = world.agents.chat(answer.chatId)!;
            run = world.core.calls
                .where(
                  (call) =>
                      call.$1 == 'terminal.run' &&
                      (call.$2['labels'] as Map?)?['ruddr.chat'] ==
                          '${answer.chatId}',
                )
                .single
                .$2;
          });

          test(
            'then it comes in as that chat\'s member, named after its name, in that chat\'s project.',
            () {
              expect(
                (member.coordinatorChatId, member.memberName, member.projectId),
                (
                  coordinator.chatId,
                  'review-the-pages',
                  world.agents.chat(coordinator.chatId)!.projectId,
                ),
              );
            },
          );

          test('then its agent runs as a child of that chat\'s agent.', () {
            expect(run['parent'], coordinator.agent.id);
          });
        });
      },
    );

    group(
      'Given a chat in the repository app, and Claude\'s session "Look at it" in another repository, running nowhere,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late String other;
        late String session;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          world = await worldOn(homes);
          coordinator = await coordinatorIn(
            world,
            cwd: await gitRepository(name: 'app'),
          );
          other = await gitRepository(name: 'other');
          session = newSession();
          await homes.claudeSession(session, cwd: other);
        });

        test(
          'when you drop it onto that chat, '
          'then it is refused, a member coming from its coordinator\'s project only.',
          () async {
            final refused = world.team.bringInDropped(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: other,
                session: session,
                name: 'Look at it',
                coordinatorChatId: coordinator.chatId,
              ),
            );

            await expectLater(
              refused,
              throwsA(
                agentError(
                  AgentErrorKind.invalid,
                  '$other is another project\'s than chat '
                  '${coordinator.chatId}\'s: a member comes from its '
                  'coordinator\'s project only. Bring it in alone',
                ),
              ),
            );
          },
        );
      },
    );

    /// Claude's session [name], [lead], busy in a process of its own in
    /// [folder] of [homes], brought in to [world] and waiting for its turn
    /// there. Returns its process and its chat.
    Future<(OutsideProcess, int)> waitingForItsTurn(
      ChatWorld world,
      OutsideHomes homes,
      String folder,
      String lead, {
      required String name,
    }) async {
      await homes.claudeSession(lead, cwd: folder, firstMessage: name);
      final process = await OutsideProcess.start();
      await homes.record(
        process.pid,
        sessionId: lead,
        procStart: process.procStart,
        status: 'busy',
      );
      final chatId = (await world.agents.beginBringIn(
        LaunchRequest(kind: AgentKind.claude, cwd: folder, session: lead),
      )).chatId;
      await until(
        () => world.list.rowOf(chatId)?.comingIn == ComingIn.afterTurn,
      );
      return (process, chatId);
    }

    group(
      'Given Claude\'s session "Lead it" busy in a process of its own, brought in and waiting for its turn there, and Claude\'s "Follow it" at rest in a process of its own, in its folder,',
      () {
        late ChatWorld world;
        late String folder;
        late String follow;
        late int leadChat;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          world = await worldOn(homes);
          folder = await homes.folder('lead-then-drop');
          (_, leadChat) = await waitingForItsTurn(
            world,
            homes,
            folder,
            newSession(),
            name: 'Lead it',
          );
          follow = newSession();
          await homes.claudeSession(
            follow,
            cwd: folder,
            firstMessage: 'Follow it',
          );
          await homes.claudeRuns(follow);
        });

        test(
          'when you drop "Follow it" onto the first one\'s chat, '
          'then it answers that it comes in after its coordinator, its row saying so.',
          () async {
            final dropped = await world.team.bringInDropped(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: follow,
                name: 'Follow it',
                coordinatorChatId: leadChat,
              ),
            );
            await until(() => world.list.rowOf(dropped.chatId) != null);

            expect(
              (dropped.coming, world.list.rowOf(dropped.chatId)!.comingIn),
              (ComingIn.afterCoordinator, ComingIn.afterCoordinator),
            );
          },
        );
      },
    );

    group(
      'Given Claude\'s session "Lead it" busy in a process of its own, brought in and waiting for its turn there, and Claude\'s "Follow it", at rest in a process of its own, dropped onto its chat,',
      () {
        late ChatWorld world;
        late OutsideHomes homes;
        late OutsideProcess process;
        late String lead;
        late int leadChat;
        late int followChat;

        setUpAll(() async {
          homes = await OutsideHomes.create();
          world = await worldOn(homes);
          final folder = await homes.folder('lead-and-follow');
          lead = newSession();
          (process, leadChat) = await waitingForItsTurn(
            world,
            homes,
            folder,
            lead,
            name: 'Lead it',
          );
          final follow = newSession();
          await homes.claudeSession(
            follow,
            cwd: folder,
            firstMessage: 'Follow it',
          );
          await homes.claudeRuns(follow);
          followChat = (await world.team.bringInDropped(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: follow,
              name: 'Follow it',
              coordinatorChatId: leadChat,
            ),
          )).chatId;
          await until(
            () =>
                world.list.rowOf(followChat)?.comingIn ==
                ComingIn.afterCoordinator,
          );
        });

        group('when the first one\'s turn there ends,', () {
          late Chat follower;
          late Map<String, Object?> run;
          late String leadAgent;

          setUpAll(() async {
            await homes.record(
              process.pid,
              sessionId: lead,
              procStart: process.procStart,
            );
            await until(() => inNow(world, followChat));
            follower = world.agents.chat(followChat)!;
            leadAgent = world.agents.agentOf(leadChat)!.id;
            run = world.core.calls
                .where(
                  (call) =>
                      call.$1 == 'terminal.run' &&
                      (call.$2['labels'] as Map?)?['ruddr.chat'] ==
                          '$followChat',
                )
                .single
                .$2;
          });

          test(
            'then "Follow it" comes in as its member, a child of its agent.',
            () {
              expect(
                (
                  follower.coordinatorChatId,
                  follower.memberName,
                  run['parent'],
                ),
                (leadChat, 'follow-it', leadAgent),
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
