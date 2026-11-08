import 'dart:async';
import 'dart:convert';

import 'package:command_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';

void main() {
  withServerpod(
    'A duplicate hook and removal arriving together',
    (builder, _) {
      group('Given a live chat whose transcript the rail follows,', () {
        late ChatWorld world;
        late AgentView keeper;
        late String path;

        setUpAll(() async {
          world = await ChatWorld.start(builder);
          keeper = await world.launch();
          world.terminals.status(keeper.id, 'working');
          path = '${(await scratchFolder()).path}/keeper.jsonl';
          await writeLines(path, []);
          await world.labelSession(keeper.id, sessionId: 'keeper', path: path);
          await appendLines(path, [
            _message(
              'before',
              'Before the duplicate',
              at: '2026-11-08T13:00:00Z',
            ),
          ]);
          await until(
            () => world.list.rows.any(
              (row) =>
                  row.chatId == keeper.chatId &&
                  row.latestMessage == 'Before the duplicate',
            ),
          );
        });

        group(
          'when a duplicate\'s transcript label, exit and removal arrive together and the kept agent writes again,',
          () {
            late String? latest;
            late String? afterReconnect;
            late bool keeperLives;
            late List<String> page;

            setUpAll(() async {
              final firstEvents = <ChatEvent>[];
              final watching = world.streams
                  .watch(keeper.chatId)
                  .listen(firstEvents.add);
              addTearDown(watching.cancel);
              await until(() => firstEvents.isNotEmpty);
              final duplicatePath =
                  '${(await scratchFolder()).path}/duplicate.jsonl';
              await writeLines(duplicatePath, []);
              final answer = world.core.onCall;
              world.core.onCall = (method, params) {
                final address = params['terminal'] as String?;
                if (method == 'terminal.kill') {
                  // The late launch's hook labels its transcript before it
                  // exits. The call reply reaches the server first; its event
                  // channel delivers the labels and exit with the removal.
                  final record = world.terminals.records[address]!;
                  record['labels'] = {
                    ...(record['labels'] as Map).cast<String, String>(),
                    'command.session': 'late-session',
                    'command.transcript': duplicatePath,
                    'command.s.late-session': jsonEncode({
                      'path': duplicatePath,
                      'source': 'resume',
                      'at': 1794142800000,
                    }),
                  };
                  record['state'] = 'finished';
                  record['reason'] = 'killed';
                  record['signal'] = 1;
                  return record;
                }
                if (method == 'terminal.rm') {
                  world.terminals.push(address!, 'labels', {
                    'labels': world.terminals.records[address]!['labels'],
                  });
                  world.terminals.push(address, 'finished', {
                    'exit_code': null,
                    'finished_ms': DateTime.now().millisecondsSinceEpoch,
                    'reason': 'killed',
                    'signal': 1,
                  });
                }
                return answer(method, params);
              };
              final duplicate = await world.agents.gateway.run(
                argv: ['claude'],
                labels: {
                  'app': 'command',
                  'command.agent': 'claude',
                  'command.chat': '${keeper.chatId}',
                },
              );
              await until(
                () => !world.agents.gateway.terminals.containsKey(
                  duplicate.address,
                ),
              );
              await watching.cancel();
              await world.agents.gateway.get(keeper.id);

              // Read through an independent chat stream. Whether the previous
              // stream stayed open or ended is not the behavior under test.
              final events = <ChatEvent>[];
              final reopened = world.streams
                  .watch(keeper.chatId)
                  .listen(events.add);
              addTearDown(reopened.cancel);
              await until(() => events.isNotEmpty);
              await appendLines(path, [
                _message(
                  'after',
                  'After the duplicate',
                  at: '2026-11-08T13:00:01Z',
                ),
              ]);
              await until(
                () => events.any(
                  (event) =>
                      event.items?.any((item) => item.id == 'after') ?? false,
                ),
              );
              try {
                await until(
                  () => world.list.rows.any(
                    (row) =>
                        row.chatId == keeper.chatId &&
                        row.latestMessage == 'After the duplicate',
                  ),
                );
              } on TimeoutException {
                // Capture the rail's value for the assertion, allowing its
                // own asynchronous update rather than relying on the stream.
              }
              latest = world.list.rows
                  .firstWhere((row) => row.chatId == keeper.chatId)
                  .latestMessage;
              keeperLives = world.agents.agents[keeper.id]?.live ?? false;
              page = [
                for (final item in (await world.streams.page(
                  keeper.chatId,
                )).items)
                  item.text!,
              ];
              await world.core.down();
              await until(() => !world.agents.gateway.connected);
              await world.core.listen();
              await until(
                () => world.list.rows.any(
                  (row) =>
                      row.chatId == keeper.chatId &&
                      row.latestMessage == 'After the duplicate',
                ),
              );
              afterReconnect = world.list.rows
                  .firstWhere((row) => row.chatId == keeper.chatId)
                  .latestMessage;
            });

            test(
              'then the rail follows the surviving agent without another hc status change.',
              () {
                expect(latest, 'After the duplicate');
              },
            );

            test(
              'then the surviving agent and its full transcript remain available.',
              () {
                expect(keeperLives, isTrue);
                expect(page, ['Before the duplicate', 'After the duplicate']);
              },
            );

            test('then a later reconnect catches the rail up.', () {
              expect(afterReconnect, 'After the duplicate');
            });
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

String _message(String id, String text, {required String at}) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': at,
  'message': {'content': text},
});
