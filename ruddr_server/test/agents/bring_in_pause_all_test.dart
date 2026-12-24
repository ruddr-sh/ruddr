import 'dart:io';

import 'package:ruddr_server/src/codex/codex_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_chats.dart' show holdNoChat;
import '../chats/support/pause_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/outside_homes.dart';

/// A session you bring in while it runs elsewhere, met by Pause all where
/// it waits (S696; SPEC §8.5, §21): it's held there, whatever becomes of
/// the process that has it, a restart of the server included, and comes in
/// once, after Resume all.
void main() {
  withServerpod(
    'A session coming in under Pause all',
    (builder, _) {
      group(
        'Given Codex\'s session open in another process, brought in and waiting for you to close it there, and Pause all pulled,',
        () {
          late OutsideHomes homes;
          late PauseWorld world;
          late OutsideProcess holder;
          late String session;
          late int chatId;
          var sessions = 0;

          setUp(() async {
            await holdNoChat(builder);
            homes = await OutsideHomes.create();
            world = await PauseWorld.start(builder, outside: homes.sessions);
            world.terminals.outside = homes.sessions;
            final folder = await homes.folder('paused-while-coming');
            session = '5e55e540-0697-4a1a-8a1a-00000000000${++sessions}';
            await homes.codexRollout(session, cwd: folder);
            holder = await OutsideProcess.start(
              holding:
                  (homes.sessions.storeOf(AgentKind.codex)! as CodexSessions)
                      .lockOf(session),
            );
            chatId = (await world.agents.beginBringIn(
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: folder,
                session: session,
              ),
            )).chatId;
            await until(
              () => world.list.rowOf(chatId)?.comingIn == ComingIn.onceClosed,
              what: 'its session waiting to be closed',
            );
            await world.pauses.pauseAll();
          });

          test(
            'when nothing more comes, '
            'then its row says it\'s paused by Pause all, coming in no more.',
            () {
              final row = world.list.rowOf(chatId)!;

              expect(
                (row.inPauseAll, row.pausedAt != null, row.comingIn),
                (true, true, null),
              );
            },
          );

          test(
            'when you pull Resume all, then close it there, '
            'then it comes in, launched once.',
            () async {
              await world.pauses.resumeAll();
              Process.killPid(holder.pid);
              await until(
                () => world.agents.rowOf(chatId)?.hcAddress != null,
                what: 'its terminal',
              );

              expect(world.runsOf(chatId), hasLength(1));
            },
          );

          test(
            'when the server stops, you close it there, the server starts again, and you pull Resume all, '
            'then it ran nothing till then, and comes in, launched once.',
            () async {
              await world.close();
              Process.killPid(holder.pid);
              await until(() => !holder.running, what: 'it closed there');
              final again = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
                outside: homes.sessions,
              );
              await again.agents.ready;
              final before = again.runsOf(chatId).length;
              await again.pauses.resumeAll();
              await until(
                () => again.agents.rowOf(chatId)?.hcAddress != null,
                what: 'its terminal',
              );

              expect([before, again.runsOf(chatId).length], [0, 1]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
