import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/outside_homes.dart';

void main() {
  withServerpod('S100 recovered loading row', (db, _) {
    group(
      'Given an outside Claude session waiting to come in across a server restart,',
      () {
        const session = '5100c000-0000-4a1a-8a1a-000000000007';
        late OutsideHomes homes;
        late OutsideProcess process;
        late ChatWorld before;
        late int chatId;

        setUpAll(() async {
          homes = await OutsideHomes.create();
          final folder = await homes.folder('recovered-loading-row');
          await homes.claudeSession(session, cwd: folder);
          process = await OutsideProcess.start();
          await homes.record(
            process.pid,
            sessionId: session,
            procStart: process.procStart,
            status: 'busy',
          );
          before = await ChatWorld.start(
            db,
            outside: homes.sessions,
            sessionPoll: const Duration(milliseconds: 20),
          );
          chatId = (await before.agents.beginBringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            ),
          )).chatId;
          await until(() => before.agents.bringLine(chatId) != null);
          await before.close();
          before.terminals.nextLoads = false;
        });

        group(
          'when its outside turn ends, and hc runs its new agent, which has yet to load the session,',
          () {
            late ChatWorld after;

            setUpAll(() async {
              after = await ChatWorld.start(
                db,
                outside: homes.sessions,
                core: before.core,
                terminals: before.terminals,
                sessionPoll: const Duration(milliseconds: 20),
              );
              await until(() => after.agents.bringLine(chatId) != null);
              after.terminals.onRun = (address) =>
                  after.terminals.status(address, 'idle');
              await homes.record(
                process.pid,
                sessionId: session,
                procStart: process.procStart,
              );
              await until(
                () => after.list.rowOf(chatId)?.startingSince != null,
                what: 'its new agent run',
              );
            });

            test('then its row says it waits no more, and starts.', () {
              final row = after.list.rowOf(chatId)!;

              expect(
                (row.comingIn, row.startingSince != null, row.status),
                (null, true, null),
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
