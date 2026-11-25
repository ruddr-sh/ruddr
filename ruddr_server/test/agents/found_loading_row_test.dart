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
        late String folder;
        late int chatId;

        setUpAll(() async {
          homes = await OutsideHomes.create();
          folder = await homes.folder('recovered-loading-row');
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
          'when its turn ends outside and the new agent exits without loading its session,',
          () {
            late List<String> listed;
            late bool inFleet;
            late AgentStop? stopped;

            setUpAll(() async {
              final after = await ChatWorld.start(
                db,
                outside: homes.sessions,
                core: before.core,
                terminals: before.terminals,
                sessionPoll: const Duration(milliseconds: 20),
              );
              await until(() => after.agents.bringLine(chatId) != null);
              after.terminals.onRun = (address) {
                after.terminals.screens[address] = 'Sign in to use Claude';
                after.terminals.exit(address);
              };
              await homes.record(
                process.pid,
                sessionId: session,
                procStart: process.procStart,
              );
              await until(() => after.agents.rowOf(chatId)?.endedAt != null);
              listed = [
                for (final found in await after.agents.sessions(
                  AgentKind.claude,
                  folder,
                ))
                  found.id,
              ];
              inFleet = after.agents.agentOf(chatId) != null;
              stopped = after.list.rowOf(chatId)!.stopped;
            });

            test(
              'then the rail says the import stopped, with no agent in its fleet.',
              () {
                expect(inFleet, isFalse);
                expect(stopped, AgentStop.noStatus);
              },
            );

            test(
              'then the session can be found to bring in again.',
              () {
                expect(listed, [session]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
