import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart' show claudePrompt;

/// A second agent's session isn't the chat's (S29; SPEC §8.5, Never two
/// agents): a second terminal on a chat, which the server stops, records
/// nothing, so the chat's pages and transcripts stay its own agent's.
void main() {
  withServerpod('A second agent\'s sessions', (sessionBuilder, _) {
    group(
      'Given a live chat whose own agent\'s session "keeper" holds "Before the second",',
      () {
        late ChatWorld world;
        late AgentView keeper;
        late String keeperPath;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          keeper = await world.launch();
          world.terminals.status(keeper.id, 'working');
          final folder = await scratchFolder();
          keeperPath = '${folder.path}/keeper.jsonl';
          await writeLines(keeperPath, [
            claudePrompt(
              'before',
              'Before the second',
              DateTime.utc(2026, 11, 10, 9),
            ),
          ]);
          await world.labelSession(
            keeper.id,
            sessionId: 'keeper',
            path: keeperPath,
          );
        });

        group(
          'when a second terminal for that chat labels a session of its own, "second", holding "From the second", and is stopped,',
          () {
            late List<String?> page;
            late List<String> sessions;
            late List<String> persistedSessions;

            setUpAll(() async {
              final secondPath = '${(await scratchFolder()).path}/second.jsonl';
              await writeLines(secondPath, [
                claudePrompt(
                  'second',
                  'From the second',
                  DateTime.utc(2026, 11, 10, 9, 1),
                ),
              ]);
              await _secondLabelling(
                world,
                keeper,
                sessionId: 'second',
                path: secondPath,
              );
              page = [
                for (final item in (await world.streams.page(
                  keeper.chatId,
                )).items)
                  item.text,
              ];
              sessions = [
                for (final row in await world.transcripts.transcriptsOf(
                  keeper.chatId,
                ))
                  row.sessionId,
              ];
              persistedSessions = [
                for (final row in await world.persistedTranscriptsOf(
                  keeper.chatId,
                ))
                  row.sessionId,
              ];
            });

            test(
              'then the chat\'s page shows its own agent\'s line alone.',
              () {
                expect(page, ['Before the second']);
              },
            );

            test(
              'then its transcripts are its own agent\'s session alone.',
              () {
                expect(sessions, ['keeper']);
              },
            );

            test(
              'then a fresh read of the database finds its own agent\'s session alone.',
              () {
                expect(persistedSessions, ['keeper']);
              },
            );
          },
        );
      },
    );

    group(
      'Given a live chat whose own agent\'s session "keeper" holds "Before the second",',
      () {
        late ChatWorld world;
        late AgentView keeper;
        late String keeperPath;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          keeper = await world.launch();
          world.terminals.status(keeper.id, 'working');
          final folder = await scratchFolder();
          keeperPath = '${folder.path}/keeper.jsonl';
          await writeLines(keeperPath, [
            claudePrompt(
              'before',
              'Before the second',
              DateTime.utc(2026, 11, 10, 9),
            ),
          ]);
          await world.labelSession(
            keeper.id,
            sessionId: 'keeper',
            path: keeperPath,
          );
        });

        group(
          'when a second terminal for that chat labels the session "keeper" at another path, holding "From the second", and is stopped,',
          () {
            late List<String?> page;
            late List<(String, String)> rows;
            late List<(String, String)> persistedRows;

            setUpAll(() async {
              final secondPath = '${(await scratchFolder()).path}/second.jsonl';
              await writeLines(secondPath, [
                claudePrompt(
                  'second',
                  'From the second',
                  DateTime.utc(2026, 11, 10, 9, 1),
                ),
              ]);
              await _secondLabelling(
                world,
                keeper,
                sessionId: 'keeper',
                path: secondPath,
              );
              page = [
                for (final item in (await world.streams.page(
                  keeper.chatId,
                )).items)
                  item.text,
              ];
              rows = [
                for (final row in await world.transcripts.transcriptsOf(
                  keeper.chatId,
                ))
                  (row.sessionId, row.path),
              ];
              persistedRows = [
                for (final row in await world.persistedTranscriptsOf(
                  keeper.chatId,
                ))
                  (row.sessionId, row.path),
              ];
            });

            test(
              'then the chat\'s page shows its own agent\'s line alone.',
              () {
                expect(page, ['Before the second']);
              },
            );

            test('then its session keeps its own agent\'s path.', () {
              expect(rows, [('keeper', keeperPath)]);
            });

            test(
              'then a fresh read of the database finds its session at its own agent\'s path.',
              () {
                expect(persistedRows, [('keeper', keeperPath)]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// Runs a second terminal for [keeper]'s chat, as a first launch running
/// late does, which labels [sessionId] at [path] as its SessionStart hook
/// would before the server's stop reaches it; then lets the stop go, and
/// waits for the server to remove it (§8.5).
Future<void> _secondLabelling(
  ChatWorld world,
  AgentView keeper, {
  required String sessionId,
  required String path,
}) async {
  final stopHeld = Completer<void>();
  final normal = world.core.onCall;
  world.core.onCall = (method, params) {
    if (method == 'terminal.kill' && params['terminal'] != keeper.id) {
      return stopHeld.future.then((_) => normal(method, params));
    }
    return normal(method, params);
  };
  addTearDown(() {
    if (!stopHeld.isCompleted) stopHeld.complete();
    world.core.onCall = normal;
  });
  final second = await world.agents.gateway.run(
    argv: ['claude'],
    labels: {
      'app': 'ruddr',
      'ruddr.agent': 'claude',
      'ruddr.chat': '${keeper.chatId}',
    },
  );
  await world.labelSession(
    second.address,
    sessionId: sessionId,
    path: path,
    at: 1794034760000,
  );
  stopHeld.complete();
  await until(
    () => !world.agents.gateway.terminals.containsKey(second.address),
  );
}
