import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/outside_homes.dart';

/// Bringing a found session in again, the app's way, as the app does when
/// its answer is lost on the way (A338, L697): while the session comes in,
/// the answer is the chat it comes in as, and nothing else is done. The
/// transcripts are made up, in scratch homes.
void main() {
  withServerpod(
    'A found session brought in again',
    (sessionBuilder, _) {
      var sessions = 0;

      /// A session id of its own for each scenario: the database is shared.
      String newSession() =>
          '5697b000-0000-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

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

      /// How many of [world]'s chats hold [session].
      int chatsOf(ChatWorld world, String session) => world.agents.chats.values
          .where((chat) => chat.sessionId == session)
          .length;

      group(
        'Given Claude\'s session "Check the build" busy in a process of its own,',
        () {
          late ChatWorld world;
          late LaunchRequest request;

          setUp(() async {
            final homes = await OutsideHomes.create();
            world = await worldOn(homes);
            final folder = await homes.folder('asked-again');
            final session = newSession();
            await homes.claudeSession(session, cwd: folder);
            final process = await OutsideProcess.start();
            await homes.record(
              process.pid,
              sessionId: session,
              procStart: process.procStart,
              status: 'busy',
            );
            request = LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            );
          });

          test(
            'when you bring it in, and again as it waits for its turn there, '
            'then the second answer is the chat of the first, in after its turn, the session\'s one chat.',
            () async {
              final first = await world.agents.beginBringIn(request);
              await until(
                () =>
                    world.list.rowOf(first.chatId)?.comingIn ==
                    ComingIn.afterTurn,
                what: 'its chat to wait for its turn there',
              );
              final again = await world.agents.beginBringIn(request);

              expect(
                (
                  again.outcome,
                  again.chatId,
                  again.coming,
                  chatsOf(world, request.session!),
                ),
                (
                  BringInOutcome.alreadyIn,
                  first.chatId,
                  ComingIn.afterTurn,
                  1,
                ),
              );
            },
          );

          test(
            'when you bring it in, and again before its chat stands, '
            'then both answers are one chat, the session\'s only one.',
            () async {
              final both = await Future.wait([
                world.agents.beginBringIn(request),
                world.agents.beginBringIn(request),
              ]);

              expect(
                (
                  both.map((start) => start.chatId).toSet().length,
                  chatsOf(world, request.session!),
                ),
                (1, 1),
              );
            },
          );
        },
      );

      test(
        'Given Claude\'s session "Check the build", at rest in a process of its own, with hc holding the launch reply, '
        'when you bring it in, and again as hc runs its agent, '
        'then the second answer is the chat of the first, loading, the session\'s one chat.',
        () async {
          final homes = await OutsideHomes.create();
          final world = await worldOn(homes);
          final folder = await homes.folder('loading-again');
          final session = newSession();
          await homes.claudeSession(session, cwd: folder);
          await homes.claudeRuns(session);
          final asked = Completer<void>();
          final reply = Completer<void>();
          final usual = world.core.onCall;
          world.core.onCall = (method, args) async {
            final result = await usual(method, args);
            if (method == 'terminal.run') {
              asked.complete();
              await reply.future.timeout(hangAfter);
            }
            return result;
          };
          addTearDown(reply.complete);
          final request = LaunchRequest(
            kind: AgentKind.claude,
            cwd: folder,
            session: session,
          );

          final first = await world.agents.beginBringIn(request);
          await asked.future.timeout(hangAfter);
          final again = await world.agents.beginBringIn(request);

          expect(
            (again.chatId, again.coming, chatsOf(world, session)),
            (first.chatId, ComingIn.loading, 1),
          );
        },
      );

      test(
        'Given Claude\'s session "Check the build", running nowhere, '
        'when you bring it in, and again, '
        'then the second answer is the chat of the first, in already, the session\'s one chat.',
        () async {
          final homes = await OutsideHomes.create();
          final world = await worldOn(homes);
          final folder = await homes.folder('at-rest-again');
          final session = newSession();
          await homes.claudeSession(session, cwd: folder);
          final request = LaunchRequest(
            kind: AgentKind.claude,
            cwd: folder,
            session: session,
          );

          final first = await world.agents.beginBringIn(request);
          final again = await world.agents.beginBringIn(request);

          expect(
            (
              again.outcome,
              again.chatId,
              again.coming,
              chatsOf(world, session),
            ),
            (BringInOutcome.alreadyIn, first.chatId, null, 1),
          );
        },
      );

      test(
        'Given Claude\'s session "Lead it" busy in a process of its own, brought in and waiting for its turn there, and Claude\'s "Follow it" at rest in a process of its own, in its folder, '
        'when you drop "Follow it" onto the first one\'s chat, twice, '
        'then the second answer is the member of the first, in after its coordinator, the session\'s one chat.',
        () async {
          final homes = await OutsideHomes.create();
          final world = await worldOn(homes);
          final folder = await homes.folder('dropped-again');
          final (lead, follow) = (newSession(), newSession());
          await homes.claudeSession(lead, cwd: folder, firstMessage: 'Lead it');
          await homes.claudeSession(
            follow,
            cwd: folder,
            firstMessage: 'Follow it',
          );
          await homes.claudeRuns(follow);
          final process = await OutsideProcess.start();
          await homes.record(
            process.pid,
            sessionId: lead,
            procStart: process.procStart,
            status: 'busy',
          );
          final leading = await world.agents.beginBringIn(
            LaunchRequest(kind: AgentKind.claude, cwd: folder, session: lead),
          );
          final request = LaunchRequest(
            kind: AgentKind.claude,
            cwd: folder,
            session: follow,
            name: 'Follow it',
            coordinatorChatId: leading.chatId,
          );

          final first = await world.team.bringInDropped(request);
          final again = await world.team.bringInDropped(request);

          expect(
            (again.chatId, again.coming, chatsOf(world, follow)),
            (first.chatId, ComingIn.afterCoordinator, 1),
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
