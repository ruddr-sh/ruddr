import 'dart:io';

import 'package:ruddr_server/src/codex/codex_sessions.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/outside_homes.dart';

/// A restart while a session waits where it runs to come in takes the
/// wait up again (S100; SPEC §8.5): its chat's row keeps how it's coming,
/// and the session comes in once it can, a restart being everyday here
/// (agents survive every change, AGENTS.md). The transcripts are made up,
/// in scratch homes.
void main() {
  withServerpod('A bring-in across a restart', (sessionBuilder, _) {
    var sessions = 0;

    /// A session id of its own for each scenario: the database is shared.
    String newSession() =>
        '0b0e5d9c-aaaa-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

    /// The chat services reading [homes]; on [core] and its [terminals]
    /// when given, a server started again on the hc a first one left.
    Future<ChatWorld> serverOn(OutsideHomes homes, {ChatWorld? after}) =>
        ChatWorld.start(
          sessionBuilder,
          outside: homes.sessions,
          core: after?.core,
          terminals: after?.terminals,
          sessionPoll: const Duration(milliseconds: 20),
        );

    /// Claude's session [session], busy in a process of its own in a new
    /// folder of [homes], brought in to [world] and waiting for its turn
    /// there. Returns its process and its chat.
    Future<(OutsideProcess, int)> waitingForItsTurn(
      ChatWorld world,
      OutsideHomes homes,
      String session,
    ) async {
      final folder = await homes.folder('restart-$session');
      await homes.claudeSession(session, cwd: folder);
      final process = await OutsideProcess.start();
      await homes.record(
        process.pid,
        sessionId: session,
        procStart: process.procStart,
        status: 'busy',
      );
      final chatId = (await world.agents.beginBringIn(
        LaunchRequest(kind: AgentKind.claude, cwd: folder, session: session),
      )).chatId;
      await until(
        () => world.list.rowOf(chatId)?.comingIn == ComingIn.afterTurn,
      );
      return (process, chatId);
    }

    group(
      'Given Claude\'s session busy in a process of its own, brought in and waiting for its turn there as its server stopped,',
      () {
        late OutsideHomes homes;
        late ChatWorld before;
        late OutsideProcess process;
        late int chatId;

        setUpAll(() async {
          homes = await OutsideHomes.create();
          before = await serverOn(homes);
          (process, chatId) = await waitingForItsTurn(
            before,
            homes,
            newSession(),
          );
          await before.close();
        });

        group('when the server starts again,', () {
          late ChatWorld after;
          late AgentColumns chat;
          late ChatItem? line;

          setUpAll(() async {
            after = await serverOn(homes, after: before);
            await until(() => after.list.rowOf(chatId) != null);
            await until(() => after.agents.bringLine(chatId) != null);
            chat = after.agents.rowOf(chatId)!;
            line = after.agents.bringLine(chatId);
          });

          test(
            'then its chat still waits, not ended, after its turn there.',
            () {
              expect(
                (
                  chat.endedAt,
                  chat.comingIn,
                  after.list.rowOf(chatId)!.comingIn,
                ),
                (null, ComingIn.afterTurn, ComingIn.afterTurn),
              );
            },
          );

          test('then its line says it comes in once its turn there ends.', () {
            expect(
              line?.text,
              'This session runs outside the app: it comes in here once its '
              'turn there ends',
            );
          });

          test('then its process there runs on.', () {
            expect(process.running, isTrue);
          });
        });
      },
    );

    group(
      'Given Claude\'s session busy in a process of its own, brought in and waiting for its turn there as its server stopped, and the server started again,',
      () {
        late OutsideHomes homes;
        late ChatWorld after;
        late OutsideProcess process;
        late String session;
        late int chatId;

        setUpAll(() async {
          homes = await OutsideHomes.create();
          final before = await serverOn(homes);
          session = newSession();
          (process, chatId) = await waitingForItsTurn(before, homes, session);
          await before.close();
          after = await serverOn(homes, after: before);
          await until(() => after.agents.bringLine(chatId) != null);
        });

        group('when its turn there ends,', () {
          late Chat chat;
          late AgentColumns state;

          setUpAll(() async {
            await homes.record(
              process.pid,
              sessionId: session,
              procStart: process.procStart,
            );
            await until(() => after.agents.rowOf(chatId)?.hcAddress != null);
            await until(() => !process.running);
            chat = after.agents.chat(chatId)!;
            state = after.agents.rowOf(chatId)!;
          });

          test('then its process there is ended.', () {
            expect(process.running, isFalse);
          });

          test(
            'then the session comes in to that chat, its row coming no longer.',
            () {
              expect(
                (chat.sessionId, state.hcAddress != null, state.comingIn),
                (session, true, null),
              );
            },
          );
        });
      },
    );

    group(
      'Given Codex\'s session open in another process, brought in and waiting for you to close it there as its server stopped, and the server started again,',
      () {
        late ChatWorld after;
        late OutsideProcess holder;
        late String session;
        late int chatId;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          final before = await serverOn(homes);
          final folder = await homes.folder('closed-after-restart');
          session = newSession();
          await homes.codexRollout(session, cwd: folder);
          holder = await OutsideProcess.start(
            holding: (homes.sessions.storeOf(AgentKind.codex)! as CodexSessions)
                .lockOf(session),
          );
          chatId = (await before.agents.beginBringIn(
            LaunchRequest(kind: AgentKind.codex, cwd: folder, session: session),
          )).chatId;
          await until(
            () => before.list.rowOf(chatId)?.comingIn == ComingIn.onceClosed,
          );
          await before.close();
          after = await serverOn(homes, after: before);
          await until(() => after.agents.bringLine(chatId) != null);
        });

        test(
          'when you close it there, '
          'then the session comes in to that chat, its row coming no longer.',
          () async {
            Process.killPid(holder.pid);
            await until(() => after.agents.rowOf(chatId)?.hcAddress != null);
            final chat = after.agents.chat(chatId)!;
            final state = after.agents.rowOf(chatId)!;

            expect(
              (chat.sessionId, state.hcAddress != null, state.comingIn),
              (session, true, null),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
