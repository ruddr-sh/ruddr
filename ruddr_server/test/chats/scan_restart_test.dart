import 'dart:io';

import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/kept_scans.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudeBackgroundCall, claudePrompt, claudeTaskStarted, claudeTurnEnd;

/// A live chat's transcript's scan across a restart, as `run` keeps it
/// (S354; startup.md, *It keeps each transcript's scan too*): kept as it
/// moves and as the server stops, and the next start reads the transcript
/// on from there, its tasks as its scan found them, never reading it whole.
void main() {
  withServerpod(
    'A live chat\'s transcript\'s scan across a restart',
    (builder, _) {
      /// The background tasks chat [chatId]'s record holds on its live
      /// terminal in [world].
      Set<String> tasksOf(ChatWorld world, int chatId) =>
          world.agents.recordOf(chatId)?.liveTerminal?.tasks ?? const {};

      group(
        'Given a live Claude chat on a server keeping its transcripts\' scans, whose agent started the background task "Wait five minutes", '
        'and the server stopped,',
        () {
          late ChatWorld before;
          late AgentView agent;
          late String path;
          late DateTime startedAt;

          setUpAll(() async {
            before = await ChatWorld.start(builder, keepsScans: true);
            agent = await before.launch();
            startedAt = DateTime.now().toUtc();
            path = await before.recordFor(agent, [
              claudePrompt('p1', 'Wait for the build.', startedAt),
              claudeBackgroundCall(
                'b1',
                'sleep 300',
                startedAt,
                description: 'Wait five minutes',
              ),
              claudeTaskStarted('b1', startedAt),
              claudeTurnEnd('e1', startedAt),
            ], session: 'kept-scan-task');
            await until(
              () => tasksOf(before, agent.chatId).isNotEmpty,
              what: 'its record to hold its task',
            );
            await before.close();
          });

          group('when the server starts again,', () {
            final logs = <String>[];
            late ChatWorld after;
            late KeptScan? kept;

            setUpAll(() async {
              after = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                keepsScans: true,
                log: logs.add,
              );
              await until(
                () => tasksOf(after, agent.chatId).isNotEmpty,
                what: 'its record to hold its task again',
              );
              kept = await DatabaseScanKeeps(after.withSession).load(path);
            });

            test(
              'then its transcript\'s scan is kept where it stopped, at its end.',
              () {
                expect(kept?.readTo, File(path).lengthSync());
              },
            );

            test(
              'then its record holds the task "Wait five minutes", as its kept scan found it.',
              () {
                expect(tasksOf(after, agent.chatId), {
                  AgentService.taskOf((
                    command: 'Wait five minutes',
                    code: false,
                    since: startedAt,
                  )),
                });
              },
            );

            test('then it reads none of its transcript whole.', () {
              expect(
                logs.where((line) => line.startsWith('reading $path whole')),
                isEmpty,
              );
            });
          });
        },
      );

      group(
        'Given a live Claude chat on a server keeping its transcripts\' scans, whose agent started the background task "Wait five minutes", the description of its Bash call, '
        'and the server stopped, its scan kept as a server before S426 kept it, the task\'s command with no mark,',
        () {
          late ChatWorld before;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            before = await ChatWorld.start(builder, keepsScans: true);
            agent = await before.launch();
            final startedAt = DateTime.now().toUtc();
            path = await before.recordFor(agent, [
              claudePrompt('p1', 'Wait for the build.', startedAt),
              claudeBackgroundCall(
                'b1',
                'sleep 300',
                startedAt,
                description: 'Wait five minutes',
              ),
              claudeTaskStarted('b1', startedAt),
              claudeTurnEnd('e1', startedAt),
            ], session: 'kept-scan-unmarked');
            await until(
              () => tasksOf(before, agent.chatId).isNotEmpty,
              what: 'its record to hold its task',
            );
            await before.close();
            final keeps = DatabaseScanKeeps(before.withSession);
            final kept = (await keeps.load(path))!;
            await keeps.keep([
              kept.copyWith(
                commands: [
                  for (final command in kept.commands)
                    command.copyWith(code: null),
                ],
              ),
            ]);
          });

          group('when the server starts again,', () {
            final logs = <String>[];
            late ChatWorld after;

            setUpAll(() async {
              after = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                keepsScans: true,
                log: logs.add,
              );
              await until(
                () => after.list.rows.any(
                  (row) =>
                      row.chatId == agent.chatId &&
                      row.runningCommand == 'Wait five minutes',
                ),
                what: 'its row to show its task running',
              );
            });

            test(
              'then its row shows "Wait five minutes" running as words, as its call marks it, for its line to read in Geist (S426).',
              () {
                final row = after.list.rows.singleWhere(
                  (row) => row.chatId == agent.chatId,
                );
                expect(
                  (row.runningCommand, row.runningCommandCode),
                  ('Wait five minutes', false),
                );
              },
            );

            test(
              'then it reads its transcript whole, its scan kept before the mark of the command it holds running.',
              () {
                expect(
                  logs,
                  contains(
                    'reading $path whole: kept before the marks of the commands it holds running',
                  ),
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
