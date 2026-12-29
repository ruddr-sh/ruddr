import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart' show claudePrompt;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

// A connection lost while a line of Ruddr's is being told (S860). The line
// changes its chat's row, whose change Auto resume hears at once; with that
// chat's try waiting for its agent, it reads the loss there too, and writes the
// line again, as it's still being told. It took the server down, on 27
// December 2026.

void main() {
  withServerpod(
    'A connection lost while its line is told',
    (builder, _) {
      group(
        'Given a Claude agent whose connection was lost at 17:00, and whose try at 17:01 waits, as it works on your "Go on.",',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;
          final told = <(String?, DateTime?)>[];

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            );
            agent = await world.idleAgent('lost-while-told');
            await world.writes(agent.path, [
              claudeApiError(
                'e1',
                'API Error: Connection refused',
                DateTime.utc(2026, 11, 20, 17),
                error: 'server_error',
                apiError: 'connection_failed',
              ),
            ]);
            await world.status(agent.agentId, 'error');
            await until(
              () => world.interruptionOf(agent.chatId) != null,
              what: 'its first loss to be read',
            );
            await world.status(agent.agentId, 'working');
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
            final lines = world.chats.agents.liveLines.listen((live) {
              if (live.line.lostConnection case final lost?) {
                told.add((lost.words, lost.wordsAt));
              }
            });
            addTearDown(lines.cancel);
          });

          group(
            'when it loses its connection again at 17:02, "API Error: Connection reset",',
            () {
              setUpAll(() async {
                world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 2));
                await world.writes(agent.path, [
                  claudePrompt(
                    'p2',
                    'Go on.',
                    DateTime.utc(2026, 11, 20, 17, 1, 30),
                  ),
                  claudeApiError(
                    'e2',
                    'API Error: Connection reset',
                    DateTime.utc(2026, 11, 20, 17, 2),
                    error: 'server_error',
                    apiError: 'connection_failed',
                  ),
                ]);
                await until(
                  () =>
                      world.interruptionOf(agent.chatId)?.lastAt ==
                      DateTime.utc(2026, 11, 20, 17, 2),
                  what: 'its second loss to be read',
                );
              });

              test(
                'then its line is told with those words by both that read the loss, one after the other.',
                () {
                  expect(
                    told.take(2),
                    [
                      (
                        'API Error: Connection reset',
                        DateTime.utc(2026, 11, 20, 17, 2),
                      ),
                      (
                        'API Error: Connection reset',
                        DateTime.utc(2026, 11, 20, 17, 2),
                      ),
                    ],
                  );
                },
              );

              test('then its chat keeps one line, with those words.', () {
                expect(
                  [
                    for (final line in world.chats.agents.lostConnectionLinesOf(
                      agent.chatId,
                    ))
                      line.lostConnection?.words,
                  ],
                  ['API Error: Connection reset'],
                );
              });

              test('then its next try is timed, a minute on.', () {
                expect(
                  world.interruptionOf(agent.chatId)?.nextTryAt,
                  DateTime.utc(2026, 11, 20, 17, 3),
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
