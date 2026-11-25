import 'dart:convert';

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
        late String path;

        setUpAll(() async {
          homes = await OutsideHomes.create();
          final folder = await homes.folder('recovered-loading-row');
          path = await homes.claudeSession(session, cwd: folder);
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
          'when its outside turn ends and its new agent has yet to load the session,',
          () {
            late ComingIn? during;
            late bool inFleet;
            late ComingIn? loaded;

            setUpAll(() async {
              final after = await ChatWorld.start(
                db,
                outside: homes.sessions,
                core: before.core,
                terminals: before.terminals,
                sessionPoll: const Duration(milliseconds: 20),
              );
              await until(() => after.agents.bringLine(chatId) != null);
              String? ran;
              after.terminals.onRun = (address) => ran = address;
              await homes.record(
                process.pid,
                sessionId: session,
                procStart: process.procStart,
              );
              // hc ran its new agent, which loads the session (S168).
              await until(
                () =>
                    ran != null &&
                    after.list.rowOf(chatId)?.comingIn == ComingIn.loading,
              );
              during = after.list.rowOf(chatId)!.comingIn;
              inFleet = after.agents.agentOf(chatId) != null;
              after.terminals.label(ran!, {
                'ruddr.s.$session': jsonEncode({
                  'path': path,
                  'source': 'resume',
                  'at': DateTime.now().millisecondsSinceEpoch,
                }),
              });
              await until(() => after.agents.agentOf(chatId)?.live ?? false);
              loaded = after.list.rowOf(chatId)!.comingIn;
            });

            test(
              'then its row still says it is coming in until its session loads.',
              () {
                expect(inFleet, isFalse);
                expect(during, isNotNull);
                expect(loaded, isNull);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
